import XCTest
@testable import UnpackFox

final class EngineTests: XCTestCase {
    var root: URL!
    let noProgress: ProgressHandler = { _, _ in }

    override func setUpWithError() throws {
        setlocale(LC_CTYPE, "UTF-8")
        root = FileManager.default.temporaryDirectory.appendingPathComponent("unpackfox-test-\(UUID().uuidString)")
        let src = root.appendingPathComponent("Kaynak Klasör")
        try FileManager.default.createDirectory(at: src.appendingPathComponent("alt/derin"), withIntermediateDirectories: true)
        try "merhaba dünya".write(to: src.appendingPathComponent("şeker ığdır.txt"), atomically: true, encoding: .utf8)
        try Data(repeating: 65, count: 300_000).write(to: src.appendingPathComponent("alt/büyük.bin"))
        try "derin".write(to: src.appendingPathComponent("alt/derin/not.md"), atomically: true, encoding: .utf8)
        try "x".write(to: src.appendingPathComponent(".DS_Store"), atomically: true, encoding: .utf8)
    }

    override func tearDownWithError() throws { try? FileManager.default.removeItem(at: root) }

    func make(_ format: ArchiveFormat, password: String? = nil) throws -> URL {
        let dest = root.appendingPathComponent("test.\(format.fileExtension)")
        let items = try ArchiveEngine.collect([root.appendingPathComponent("Kaynak Klasör")], into: "", excludeMacJunk: true)
        try ArchiveEngine.write(to: dest, format: format, level: .normal, password: password, existing: nil,
                                existingPassword: nil, remove: [], add: items, progress: noProgress, cancel: CancelToken())
        return dest
    }

    func testRoundTripAllFormats() throws {
        for format in ArchiveFormat.allCases {
            let a = try make(format)
            let listing = try ArchiveEngine.list(a, password: nil)
            let paths = Set(listing.entries.map(\.path))
            XCTAssertTrue(paths.contains("Kaynak Klasör/şeker ığdır.txt"), "\(format): \(paths)")
            XCTAssertTrue(paths.contains("Kaynak Klasör/alt/büyük.bin"), "\(format)")
            XCTAssertFalse(paths.contains("Kaynak Klasör/.DS_Store"), "\(format)")

            let out = root.appendingPathComponent("out-\(format.rawValue)")
            try ArchiveEngine.extract(a, to: out, only: nil, stripPrefix: "", password: nil, overwrite: .overwrite, progress: noProgress, cancel: CancelToken())
            let text = try String(contentsOf: out.appendingPathComponent("Kaynak Klasör/şeker ığdır.txt"), encoding: .utf8)
            XCTAssertEqual(text, "merhaba dünya", "\(format)")
            let big = try Data(contentsOf: out.appendingPathComponent("Kaynak Klasör/alt/büyük.bin"))
            XCTAssertEqual(big.count, 300_000)

            let report = try ArchiveEngine.test(a, password: nil, progress: noProgress, cancel: CancelToken())
            XCTAssertTrue(report.errors.isEmpty, "\(format): \(report.errors)")
        }
    }

    func testExtractSubfolderSelectionStripsPrefix() throws {
        let a = try make(.zip)
        let out = root.appendingPathComponent("sel")
        try ArchiveEngine.extract(a, to: out, only: ["Kaynak Klasör/alt/derin"], stripPrefix: "Kaynak Klasör/alt",
                                  password: nil, overwrite: .overwrite, progress: noProgress, cancel: CancelToken())
        XCTAssertTrue(FileManager.default.fileExists(atPath: out.appendingPathComponent("derin/not.md").path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: out.appendingPathComponent("büyük.bin").path))
    }

    func testDeleteAndAddIntoExisting() throws {
        for format in [ArchiveFormat.zip, .sevenZip, .tarGz] {
            let a = try make(format)
            try ArchiveEngine.write(to: a, format: format, level: .normal, password: nil, existing: a, existingPassword: nil,
                                    remove: ["Kaynak Klasör/alt"], add: [], progress: noProgress, cancel: CancelToken())
            var paths = Set(try ArchiveEngine.list(a, password: nil).entries.map(\.path))
            XCTAssertFalse(paths.contains("Kaynak Klasör/alt/büyük.bin"), "\(format)")
            XCTAssertTrue(paths.contains("Kaynak Klasör/şeker ığdır.txt"), "\(format)")

            let extra = root.appendingPathComponent("ek.txt")
            try "ek".write(to: extra, atomically: true, encoding: .utf8)
            let items = try ArchiveEngine.collect([extra], into: "Kaynak Klasör", excludeMacJunk: true)
            try ArchiveEngine.write(to: a, format: format, level: .normal, password: nil, existing: a, existingPassword: nil,
                                    remove: [], add: items, progress: noProgress, cancel: CancelToken())
            paths = Set(try ArchiveEngine.list(a, password: nil).entries.map(\.path))
            XCTAssertTrue(paths.contains("Kaynak Klasör/ek.txt"), "\(format): \(paths)")
            XCTAssertTrue(paths.contains("Kaynak Klasör/şeker ığdır.txt"), "\(format)")
        }
    }

    func testPasswordZip() throws {
        let a = try make(.zip, password: "gizli123")
        let listing = try ArchiveEngine.list(a, password: nil)
        XCTAssertTrue(listing.hasEncrypted)
        let out = root.appendingPathComponent("pw")
        XCTAssertThrowsError(try ArchiveEngine.extract(a, to: out, only: nil, stripPrefix: "", password: nil, overwrite: .overwrite, progress: noProgress, cancel: CancelToken())) { err in
            guard case ArchiveError.passwordRequired = err else { return XCTFail("beklenmeyen: \(err)") }
        }
        XCTAssertThrowsError(try ArchiveEngine.extract(a, to: out, only: nil, stripPrefix: "", password: "yanlis", overwrite: .overwrite, progress: noProgress, cancel: CancelToken())) { err in
            guard case ArchiveError.wrongPassword = err else { return XCTFail("beklenmeyen: \(err)") }
        }
        try ArchiveEngine.extract(a, to: out, only: nil, stripPrefix: "", password: "gizli123", overwrite: .overwrite, progress: noProgress, cancel: CancelToken())
        let text = try String(contentsOf: out.appendingPathComponent("Kaynak Klasör/şeker ığdır.txt"), encoding: .utf8)
        XCTAssertEqual(text, "merhaba dünya")
    }

    func testRejectsPathTraversal() throws {
        // ../ içeren bir tar oluştur (bsdtar ile)
        let evil = root.appendingPathComponent("evil.tar")
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/bsdtar")
        p.currentDirectoryURL = root.appendingPathComponent("Kaynak Klasör")
        p.arguments = ["-cf", evil.path, "-s", ",^,../../,", "şeker ığdır.txt"]
        try p.run(); p.waitUntilExit()
        let out = root.appendingPathComponent("evil-out/a")
        try ArchiveEngine.extract(evil, to: out, only: nil, stripPrefix: "", password: nil, overwrite: .overwrite, progress: noProgress, cancel: CancelToken())
        XCTAssertFalse(FileManager.default.fileExists(atPath: root.appendingPathComponent("şeker ığdır.txt").path))
    }
}
