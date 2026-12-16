import Foundation
import XCTest
@testable import UnpackFox

final class SplitTests: XCTestCase {
    private var dir: URL!

    override func setUpWithError() throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("unpackfox-split-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: dir)
    }

    /// Sıkışmayan (rastgele) içerikli dosyalar, böylece arşiv birden çok parçaya bölünür.
    private func makeSources() throws -> (URL, [String: Data]) {
        let src = dir.appendingPathComponent("src")
        try FileManager.default.createDirectory(at: src.appendingPathComponent("alt"), withIntermediateDirectories: true)
        var files: [String: Data] = [:]
        for (name, size) in [("a.bin", 700_000), ("alt/b.bin", 450_000), ("c.txt", 1_234)] {
            var d = Data(count: size)
            d.withUnsafeMutableBytes { (p: UnsafeMutableRawBufferPointer) -> Void in
                for i in 0..<size { p[i] = UInt8.random(in: 0...255) }
            }
            try d.write(to: src.appendingPathComponent(name))
            files[name] = d
        }
        return (src, files)
    }

    private func roundTrip(_ format: ArchiveFormat) throws {
        let (src, files) = try makeSources()
        let archive = dir.appendingPathComponent("yedek." + format.fileExtension)
        let items = try ArchiveEngine.collect(try FileManager.default.contentsOfDirectory(at: src, includingPropertiesForKeys: nil),
                                              into: "", excludeMacJunk: true)
        try ArchiveEngine.write(to: archive, format: format, level: .fast, password: nil, existing: nil, existingPassword: nil,
                                remove: [], add: items, progress: { _, _ in }, cancel: CancelToken())

        let parts = try ArchiveEngine.split(archive, partSize: 300_000, cancel: CancelToken())
        XCTAssertGreaterThanOrEqual(parts.count, 4)
        XCTAssertEqual(parts.first?.lastPathComponent, "yedek.\(format.fileExtension).001")
        XCTAssertFalse(FileManager.default.fileExists(atPath: archive.path), "asıl dosya silinmeli")
        XCTAssertTrue(ArchiveFormat.isArchive(parts[1]))
        XCTAssertEqual(ArchiveEngine.volumes(for: parts[2]), parts, "hangi parçaya tıklanırsa tıklansın tüm dizi")
        XCTAssertEqual(ArchiveFormat.folderName(for: parts[0]), "yedek")
        XCTAssertNil(ArchiveFormat.detect(parts[0]), "bölünmüş arşiv salt okunur")

        // Parçalar sınırda tam birleşmeli
        let joined = parts.reduce(Data()) { $0 + (try! Data(contentsOf: $1)) }
        XCTAssertEqual(parts.dropLast().map { ArchiveEngine.fileSize($0) }, Array(repeating: 300_000, count: parts.count - 1))

        // Ortadaki parçadan açılabilmeli
        let listing = try ArchiveEngine.list(parts[1], password: nil)
        XCTAssertEqual(Set(listing.entries.filter { !$0.isDirectory }.map(\.path)), Set(files.keys))

        let out = dir.appendingPathComponent("out")
        let r = try ArchiveEngine.extract(parts[0], to: out, only: nil, stripPrefix: "", password: nil, overwrite: .overwrite,
                                          progress: { _, _ in }, cancel: CancelToken())
        XCTAssertTrue(r.warnings.isEmpty, "\(r.warnings)")
        for (name, data) in files {
            XCTAssertEqual(try Data(contentsOf: out.appendingPathComponent(name)), data, name)
        }
        XCTAssertGreaterThan(joined.count, 900_000)
    }

    func testSplit7zRoundTrip() throws { try roundTrip(.sevenZip) }
    func testSplitZipRoundTrip() throws { try roundTrip(.zip) }
    func testSplitTarGzRoundTrip() throws { try roundTrip(.tarGz) }

    func testSmallArchiveIsNotSplit() throws {
        let f = dir.appendingPathComponent("kucuk.7z")
        try Data(count: 1000).write(to: f)
        XCTAssertEqual(try ArchiveEngine.split(f, partSize: 5000, cancel: CancelToken()), [f])
        XCTAssertTrue(FileManager.default.fileExists(atPath: f.path))
    }

    func testExactMultipleHasNoEmptyTrailingPart() throws {
        let f = dir.appendingPathComponent("tam.zip")
        try Data(count: 3000).write(to: f)
        let parts = try ArchiveEngine.split(f, partSize: 1000, cancel: CancelToken())
        XCTAssertEqual(parts.map(\.lastPathComponent), ["tam.zip.001", "tam.zip.002", "tam.zip.003"])
    }

    func testSequenceStopsAtGap() throws {
        for n in ["x.7z.001", "x.7z.002", "x.7z.004"] { try Data([1]).write(to: dir.appendingPathComponent(n)) }
        XCTAssertEqual(ArchiveEngine.volumes(for: dir.appendingPathComponent("x.7z.002")).map(\.lastPathComponent),
                       ["x.7z.001", "x.7z.002"])
        XCTAssertNil(ArchiveFormat.splitBaseName("film.001"), "uzantısız .001 arşiv sayılmaz")
    }

    func testPasswordStoreRoundTrip() throws {
        let archive = dir.appendingPathComponent("gizli-\(UUID().uuidString).zip")
        try Data([1]).write(to: archive)
        defer { PasswordStore.remove(for: archive) }
        XCTAssertNil(PasswordStore.password(for: archive))
        guard PasswordStore.save("şifre-1", for: archive) else { throw XCTSkip("Anahtar Zinciri bu ortamda kullanılamıyor") }
        XCTAssertEqual(PasswordStore.password(for: archive), "şifre-1")
        XCTAssertTrue(PasswordStore.save("şifre-2", for: archive))
        XCTAssertEqual(PasswordStore.password(for: archive), "şifre-2", "güncellenmeli, kopya oluşmamalı")
        PasswordStore.remove(for: archive)
        XCTAssertNil(PasswordStore.password(for: archive))
    }

    @MainActor
    func testDragExtractsFileAndFolder() throws {
        let (src, files) = try makeSources()
        let archive = dir.appendingPathComponent("surukle.zip")
        let items = try ArchiveEngine.collect([src], into: "", excludeMacJunk: true)
        try ArchiveEngine.write(to: archive, format: .zip, level: .fast, password: nil, existing: nil, existingPassword: nil,
                                remove: [], add: items, progress: { _, _ in }, cancel: CancelToken())
        // Arşivde "src" klasörünün içindeyken "alt" klasörü ve "c.txt" sürükleniyor
        let folder = try BrowserModel.extractForDrag(archive: archive, id: "src/alt", name: "alt", inner: "src", password: nil)
        XCTAssertEqual(folder.lastPathComponent, "alt")
        XCTAssertEqual(try Data(contentsOf: folder.appendingPathComponent("b.bin")), files["alt/b.bin"])
        let file = try BrowserModel.extractForDrag(archive: archive, id: "src/c.txt", name: "c.txt", inner: "src", password: nil)
        XCTAssertEqual(try Data(contentsOf: file), files["c.txt"])
        XCTAssertTrue(file.path.hasPrefix(BrowserModel.viewFolder.path), "yalnızca UnpackFox'nun geçici klasörüne")
        try? FileManager.default.removeItem(at: folder.deletingLastPathComponent())
        try? FileManager.default.removeItem(at: file.deletingLastPathComponent())
    }

    // Denetim 3: bulgu 1 — ".." adlı öğe sürüklenince geçici klasörün dışı verilmemeli
    func testDragRejectsDotDotItems() throws {
        let fx = Bundle.module.url(forResource: "Fixtures", withExtension: nil)!
        for (file, id, name, inner) in [("dots.tar", "a/..", "..", "a"), ("rootdotdot.tar", "..", "..", "")] {
            XCTAssertThrowsError(try BrowserModel.extractForDrag(archive: fx.appendingPathComponent(file), id: id,
                                                                 name: name, inner: inner, password: nil), file)
        }
        XCTAssertFalse(BrowserModel.isCleanPath("a/../b"))
        XCTAssertFalse(BrowserModel.isCleanPath("./x"))
        XCTAssertTrue(BrowserModel.isCleanPath("a/b.txt"))
    }

    // Denetim 3: bulgu 2 — bölme, var olan parçaların üzerine yazmamalı ve onları silmemeli
    func testSplitNeverTouchesExistingParts() throws {
        let src = dir.appendingPathComponent("x.bin")
        try Data(repeating: 7, count: 3_000_000).write(to: src)
        let mine = URL(fileURLWithPath: src.path + ".002")
        try Data("kullanicinin dosyasi".utf8).write(to: mine)
        XCTAssertEqual(ArchiveEngine.existingNumberedParts(of: src).map(\.lastPathComponent), ["x.bin.002"])
        XCTAssertThrowsError(try ArchiveEngine.split(src, partSize: 1_000_000, cancel: CancelToken()))
        XCTAssertEqual(try String(contentsOf: mine, encoding: .utf8), "kullanicinin dosyasi")
        XCTAssertTrue(FileManager.default.fileExists(atPath: src.path), "asıl dosya kalmalı")
        XCTAssertFalse(FileManager.default.fileExists(atPath: src.path + ".001"), "yarım kalan parça silinmeli")
    }

    // Denetim 3: bulgu 3 — sahte dev boyutlar taşma ile çökertmemeli
    func testHugeFakeSizesDoNotOverflow() throws {
        let fx = Bundle.module.url(forResource: "Fixtures", withExtension: nil)!
        let l = try ArchiveEngine.list(fx.appendingPathComponent("bigsize.zip"), password: nil)
        XCTAssertFalse(l.entries.isEmpty)
        XCTAssertTrue(l.entries.allSatisfy { $0.size <= 1 << 40 })
        XCTAssertEqual(satAdd(.max, 1), .max)
    }
}
