import XCTest
@testable import UnpackFox

/// RAR oluşturma aracı (rar) lisanslı olduğundan, testler için küçük "stored"
/// (sıkıştırmasız) RAR4 ve RAR5 arşivlerini biçim belgesine göre elle üretiyoruz.
enum RarFixture {
    struct File { let name: String; let data: Data; let isDir: Bool }

    static let crcTable: [UInt32] = (0..<256).map { i -> UInt32 in
        var c = UInt32(i)
        for _ in 0..<8 { c = (c & 1) != 0 ? 0xEDB88320 ^ (c >> 1) : c >> 1 }
        return c
    }

    static func crc32(_ d: Data) -> UInt32 {
        var c: UInt32 = 0xFFFFFFFF
        for b in d { c = crcTable[Int((c ^ UInt32(b)) & 0xFF)] ^ (c >> 8) }
        return c ^ 0xFFFFFFFF
    }

    static func le16(_ v: Int) -> Data { Data([UInt8(v & 0xFF), UInt8((v >> 8) & 0xFF)]) }
    static func le32(_ v: UInt32) -> Data { Data((0..<4).map { UInt8((v >> (8 * $0)) & 0xFF) }) }
    static func vint(_ v: Int) -> Data {
        var v = UInt64(v); var out = Data()
        repeat {
            var b = UInt8(v & 0x7F); v >>= 7
            if v != 0 { b |= 0x80 }
            out.append(b)
        } while v != 0
        return out
    }

    static let dosTime: UInt32 = {
        // 2024-05-01 12:00:00 (DOS biçimi)
        let date = UInt32(((2024 - 1980) << 9) | (5 << 5) | 1)
        let time = UInt32((12 << 11) | (0 << 5) | 0)
        return (date << 16) | time
    }()

    // MARK: RAR 4.x
    static func rar4(_ files: [File]) -> Data {
        var out = Data([0x52, 0x61, 0x72, 0x21, 0x1A, 0x07, 0x00])
        func block(_ body: Data) -> Data {   // body: HEAD_TYPE'dan itibaren
            let crc = UInt16(crc32(body) & 0xFFFF)
            return le16(Int(crc)) + body
        }
        // Ana arşiv başlığı
        out += block(Data([0x73]) + le16(0) + le16(13) + le16(0) + le32(0))
        for f in files {
            let name = Data(f.name.utf8)
            var flags = 0x8000 | 0x0200        // LONG_BLOCK | UNICODE (UTF-8 ad)
            if f.isDir { flags |= 0x00E0 }
            let headSize = 32 + name.count
            var body = Data([0x74]) + le16(flags) + le16(headSize)
            body += le32(UInt32(f.data.count)) + le32(UInt32(f.data.count))
            body += Data([3])                                     // HOST_OS: Unix
            body += le32(f.isDir ? 0 : crc32(f.data)) + le32(dosTime)
            body += Data([29, 0x30])                              // UNP_VER, METHOD: stored
            body += le16(name.count)
            body += le32(f.isDir ? 0o040755 : 0o100644)
            body += name
            out += block(body) + f.data
        }
        out += block(Data([0x7B]) + le16(0x4000) + le16(7))
        return out
    }

    // MARK: RAR 5.0
    static func rar5(_ files: [File]) -> Data {
        var out = Data([0x52, 0x61, 0x72, 0x21, 0x1A, 0x07, 0x01, 0x00])
        func block(_ header: Data) -> Data {  // header: HeaderType'dan itibaren
            let sized = vint(header.count) + header
            return le32(crc32(sized)) + sized
        }
        out += block(vint(1) + vint(0) + vint(0))                 // ana başlık
        for f in files {
            let name = Data(f.name.utf8)
            var h = vint(2) + vint(0x0002) + vint(f.data.count)    // dosya başlığı, veri alanı var
            var fileFlags = 0x0002                                 // mtime var
            if f.isDir { fileFlags |= 0x0001 } else { fileFlags |= 0x0004 } // dizin / CRC var
            h += vint(fileFlags) + vint(f.data.count) + vint(f.isDir ? 0o040755 : 0o100644)
            h += le32(1_714_564_800)                               // mtime (Unix)
            if !f.isDir { h += le32(crc32(f.data)) }
            h += vint(0) + vint(1) + vint(name.count) + name       // stored, Unix, ad
            out += block(h) + f.data
        }
        out += block(vint(5) + vint(0) + vint(0))                  // arşiv sonu
        return out
    }
}

final class RarTests: XCTestCase {
    let noProgress: ProgressHandler = { _, _ in }

    let files: [RarFixture.File] = [
        .init(name: "Belgeler", data: Data(), isDir: true),
        .init(name: "Belgeler/çalışma planı.txt", data: Data("Toplantı: Perşembe 14:00".utf8), isDir: false),
        .init(name: "Belgeler/şema.bin", data: Data((0..<5000).map { UInt8($0 % 251) }), isDir: false),
        .init(name: "oku beni.txt", data: Data("UnpackFox RAR testi ığüşöç İ".utf8), isDir: false),
    ]

    override func setUp() { setlocale(LC_CTYPE, "UTF-8") }

    func check(_ data: Data, ext: String) throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("unpackfox-rar-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let rar = root.appendingPathComponent("test.\(ext)")
        try data.write(to: rar)

        let listing = try ArchiveEngine.list(rar, password: nil)
        XCTAssertTrue(listing.formatName.uppercased().contains("RAR"), listing.formatName)
        XCTAssertEqual(Set(listing.entries.map(\.path)),
                       ["Belgeler", "Belgeler/çalışma planı.txt", "Belgeler/şema.bin", "oku beni.txt"])

        let report = try ArchiveEngine.test(rar, password: nil, progress: noProgress, cancel: CancelToken())
        XCTAssertTrue(report.errors.isEmpty, "\(report.errors)")

        let out = root.appendingPathComponent("çıktı")
        try ArchiveEngine.extract(rar, to: out, only: nil, stripPrefix: "", password: nil, overwrite: .overwrite, progress: noProgress, cancel: CancelToken())
        for f in files where !f.isDir {
            XCTAssertEqual(try Data(contentsOf: out.appendingPathComponent(f.name)), f.data, f.name)
        }

        // Yalnızca alt klasörden seçili dosya
        let sel = root.appendingPathComponent("seçili")
        try ArchiveEngine.extract(rar, to: sel, only: ["Belgeler/şema.bin"], stripPrefix: "Belgeler", password: nil,
                                  overwrite: .overwrite, progress: noProgress, cancel: CancelToken())
        XCTAssertTrue(FileManager.default.fileExists(atPath: sel.appendingPathComponent("şema.bin").path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: sel.appendingPathComponent("oku beni.txt").path))

        // RAR salt okunur olmalı
        XCTAssertNil(ArchiveFormat.detect(rar))
    }

    func testRar4() throws { try check(RarFixture.rar4(files), ext: "rar") }
    func testRar5() throws { try check(RarFixture.rar5(files), ext: "rar") }

    private func testReport(_ data: Data) -> TestReport? {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("bozuk-\(UUID().uuidString).rar")
        try? data.write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        return try? ArchiveEngine.test(url, password: nil, progress: noProgress, cancel: CancelToken())
    }

    /// Yarım inmiş (kesik) RAR5 hata vermeli.
    func testTruncatedRar5IsReported() throws {
        let data = RarFixture.rar5(files)
        let cut = data.prefix(data.count - 20)   // son dosyanın verisinin ortasından kes
        let report = testReport(Data(cut))
        XCTAssertTrue(report == nil || !report!.errors.isEmpty, "kesik RAR5 fark edilmedi")
    }
}

extension RarFixture {
    /// İki parçalı (multi-volume) RAR5: tek dosya iki parçaya bölünür.
    static func rar5Volumes(name: String, data: Data) -> (Data, Data) {
        let half = data.count / 2
        let p1 = data.prefix(half), p2 = data.suffix(from: half)
        func block(_ header: Data) -> Data {
            let sized = vint(header.count) + header
            return le32(crc32(sized)) + sized
        }
        func fileHeader(_ part: Data, splitFlags: Int) -> Data {
            let n = Data(name.utf8)
            var h = vint(2) + vint(0x0002 | splitFlags) + vint(part.count)
            h += vint(0x0002 | 0x0004) + vint(data.count) + vint(0o100644)
            h += le32(1_714_564_800) + le32(crc32(data))
            h += vint(0) + vint(1) + vint(n.count) + n
            return block(h) + part
        }
        let sig = Data([0x52, 0x61, 0x72, 0x21, 0x1A, 0x07, 0x01, 0x00])
        // 1. parça: arşiv "volume", dosya bir sonraki parçada devam ediyor
        var v1 = sig + block(vint(1) + vint(0) + vint(0x0001))
        v1 += fileHeader(p1, splitFlags: 0x0010)
        v1 += block(vint(5) + vint(0) + vint(0x0001))          // son parça değil
        // 2. parça: parça numarası 1, dosya öncekinden devam ediyor
        var v2 = sig + block(vint(1) + vint(0) + vint(0x0001 | 0x0002) + vint(1))
        v2 += fileHeader(Data(p2), splitFlags: 0x0008)
        v2 += block(vint(5) + vint(0) + vint(0))
        return (v1, v2)
    }
}

final class MultiVolumeTests: XCTestCase {
    var dir: URL!
    override func setUpWithError() throws {
        setlocale(LC_CTYPE, "UTF-8")
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("unpackfox-vol-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    }
    override func tearDownWithError() throws { try? FileManager.default.removeItem(at: dir) }

    func testVolumeDetection() throws {
        let filmParts = (1...10).map { "Film.part\($0).rar" }
        for n in filmParts + ["Başka.part1.rar", "eski.rar", "eski.r00", "eski.r01", "tek.rar"] {
            try Data().write(to: dir.appendingPathComponent(n))
        }
        // Sayısal sıra: part10, part2'den sonra gelir
        let film = ArchiveEngine.volumes(for: dir.appendingPathComponent("Film.part2.rar")).map(\.lastPathComponent)
        XCTAssertEqual(film, filmParts)
        XCTAssertEqual(ArchiveEngine.firstVolume(dir.appendingPathComponent("Film.part10.rar")).lastPathComponent, "Film.part1.rar")
        XCTAssertEqual(ArchiveEngine.volumes(for: dir.appendingPathComponent("eski.r01")).map(\.lastPathComponent),
                       ["eski.rar", "eski.r00", "eski.r01"])
        XCTAssertEqual(ArchiveEngine.volumes(for: dir.appendingPathComponent("tek.rar")).count, 1)
        XCTAssertEqual(ArchiveFormat.folderName(for: dir.appendingPathComponent("Film.part1.rar")), "Film")
        XCTAssertEqual(ArchiveFormat.folderName(for: dir.appendingPathComponent("yedek.tar.gz")), "yedek")
        XCTAssertEqual(BrowserModel.uniqueVolumes([dir.appendingPathComponent("Film.part1.rar"),
                                                   dir.appendingPathComponent("Film.part2.rar")]).count, 1)
    }

    func testExtractTwoPartRar5() throws {
        let payload = Data((0..<6000).map { UInt8(($0 * 7) % 256) })
        let (v1, v2) = RarFixture.rar5Volumes(name: "büyük dosya.bin", data: payload)
        try v1.write(to: dir.appendingPathComponent("Arşiv.part1.rar"))
        try v2.write(to: dir.appendingPathComponent("Arşiv.part2.rar"))
        // İkinci parçadan açılsa bile tüm parçalar kullanılmalı
        let out = dir.appendingPathComponent("çıktı")
        try ArchiveEngine.extract(dir.appendingPathComponent("Arşiv.part2.rar"), to: out, only: nil, stripPrefix: "",
                                  password: nil, overwrite: .overwrite, progress: { _, _ in }, cancel: CancelToken())
        XCTAssertEqual(try Data(contentsOf: out.appendingPathComponent("büyük dosya.bin")), payload)
    }
}

final class EarlyStopTests: XCTestCase {
    func testSelectedFileStopsEarlyAndExtractsOnlyIt() throws {
        setlocale(LC_CTYPE, "UTF-8")
        let files = RarTests().files
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("unpackfox-early-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let rar = dir.appendingPathComponent("a.rar")
        try RarFixture.rar5(files).write(to: rar)
        let out = dir.appendingPathComponent("o")
        let r = try ArchiveEngine.extract(rar, to: out, only: ["Belgeler/çalışma planı.txt"], stripPrefix: "", password: nil,
                                          overwrite: .overwrite, progress: { _, _ in }, cancel: CancelToken())
        XCTAssertEqual(r.count, 1)
        XCTAssertTrue(FileManager.default.fileExists(atPath: out.appendingPathComponent("Belgeler/çalışma planı.txt").path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: out.appendingPathComponent("oku beni.txt").path))
    }
}
