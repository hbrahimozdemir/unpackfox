import XCTest
@testable import UnpackFox

/// Denetimde bulunan açıkların geri gelmemesi için.
final class SecurityTests: XCTestCase {
    var root: URL!
    let noProgress: ProgressHandler = { _, _ in }
    let fm = FileManager.default

    override func setUpWithError() throws {
        setlocale(LC_CTYPE, "UTF-8")
        root = fm.temporaryDirectory.appendingPathComponent("unpackfox-sec-\(UUID().uuidString)")
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        // chmod 000 yapılmış klasörlerin silinebilmesi için izinleri geri ver
        if let en = fm.enumerator(atPath: root.path) {
            for case let p as String in en { chmod(root.appendingPathComponent(p).path, 0o755) }
        }
        try? fm.removeItem(at: root)
    }

    private func bsdtar(_ args: [String], in dir: URL) throws {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/bsdtar")
        p.arguments = args
        p.currentDirectoryURL = dir
        try p.run()
        p.waitUntilExit()
        XCTAssertEqual(p.terminationStatus, 0)
    }

    /// Hard link, seçili alt klasörün dışındaki (çıkartılmamış) bir dosyayı gösteriyorsa atlanmalı:
    /// aksi halde hedefin dışındaki bir dosyaya bağlanıp üzerine yazılabilir.
    func testHardlinkOutsideSelectionIsSkipped() throws {
        let src = root.appendingPathComponent("src")
        try fm.createDirectory(at: src.appendingPathComponent("victim"), withIntermediateDirectories: true)
        try fm.createDirectory(at: src.appendingPathComponent("top/sub"), withIntermediateDirectories: true)
        try "gizli".write(to: src.appendingPathComponent("victim/secret.txt"), atomically: true, encoding: .utf8)
        XCTAssertEqual(link(src.appendingPathComponent("victim/secret.txt").path,
                            src.appendingPathComponent("top/sub/link").path), 0)
        let tar = root.appendingPathComponent("evil.tar")
        try bsdtar(["-cf", tar.path, "victim/secret.txt", "top/sub/link"], in: src)

        // libarchive göreli bağlantıları çalışma klasörüne göre çözer: kurbanın yanına geç.
        let oldCwd = fm.currentDirectoryPath
        fm.changeCurrentDirectoryPath(src.path)
        defer { fm.changeCurrentDirectoryPath(oldCwd) }

        let dest = root.appendingPathComponent("out")
        let r = try ArchiveEngine.extract(tar, to: dest, only: ["top/sub"], stripPrefix: "top/sub", password: nil,
                                          overwrite: .overwrite, progress: noProgress, cancel: CancelToken())
        XCTAssertFalse(fm.fileExists(atPath: dest.appendingPathComponent("link").path))
        XCTAssertFalse(r.warnings.isEmpty)
        var st = stat()
        XCTAssertEqual(stat(src.appendingPathComponent("victim/secret.txt").path, &st), 0)
        XCTAssertEqual(st.st_nlink, 2, "kurban dosyaya yeni bağlantı oluşmamalı")
    }

    /// Arşivin tamamı çıkartılınca hard link normal çalışmaya devam etmeli.
    func testHardlinkInsideArchiveStillWorks() throws {
        let src = root.appendingPathComponent("src")
        try fm.createDirectory(at: src, withIntermediateDirectories: true)
        try "veri".write(to: src.appendingPathComponent("a.txt"), atomically: true, encoding: .utf8)
        XCTAssertEqual(link(src.appendingPathComponent("a.txt").path, src.appendingPathComponent("b.txt").path), 0)
        let tar = root.appendingPathComponent("links.tar")
        try bsdtar(["-cf", tar.path, "a.txt", "b.txt"], in: src)
        let dest = root.appendingPathComponent("out")
        try ArchiveEngine.extract(tar, to: dest, only: nil, stripPrefix: "", password: nil,
                                  overwrite: .overwrite, progress: noProgress, cancel: CancelToken())
        XCTAssertEqual(try String(contentsOf: dest.appendingPathComponent("b.txt"), encoding: .utf8), "veri")

        // Bağlantının hedefini arşivden silmek, bağlı dosyanın verisini kaybettireceği için engellenir.
        XCTAssertThrowsError(try ArchiveEngine.write(to: tar, format: .tar, level: .store, password: nil, existing: tar,
                                                     existingPassword: nil, remove: ["a.txt"], add: [],
                                                     progress: noProgress, cancel: CancelToken()))
        XCTAssertEqual(try ArchiveEngine.list(tar, password: nil).entries.count, 2, "arşiv bozulmamalı")
    }

    /// İndirilen arşivin karantina işareti çıkan dosyalara aktarılmalı (Gatekeeper denetimi için).
    func testQuarantineIsPropagated() throws {
        let src = root.appendingPathComponent("src")
        try fm.createDirectory(at: src, withIntermediateDirectories: true)
        try "#!/bin/sh\necho hi".write(to: src.appendingPathComponent("run.command"), atomically: true, encoding: .utf8)
        let items = try ArchiveEngine.collect([src.appendingPathComponent("run.command")], into: "", excludeMacJunk: true)
        let zip = root.appendingPathComponent("indirilen.zip")
        try ArchiveEngine.write(to: zip, format: .zip, level: .normal, password: nil, existing: nil,
                                existingPassword: nil, remove: [], add: items, progress: noProgress, cancel: CancelToken())
        let value = Data("0083;00000000;Safari;".utf8)
        ArchiveEngine.setQuarantine(value, on: zip.path)
        XCTAssertNotNil(ArchiveEngine.quarantineAttribute(of: zip))

        let dest = root.appendingPathComponent("out")
        try ArchiveEngine.extract(zip, to: dest, only: nil, stripPrefix: "", password: nil,
                                  overwrite: .overwrite, progress: noProgress, cancel: CancelToken())
        XCTAssertEqual(ArchiveEngine.quarantineAttribute(of: dest.appendingPathComponent("run.command")), value)
        XCTAssertTrue(BrowserModel.isExecutable(dest.appendingPathComponent("run.command")))
    }

    /// Okunamayan klasör varsa arşiv oluşturulmamalı (kaynaklar eksik arşivlenip çöpe gitmesin).
    func testUnreadableSourceFails() throws {
        let src = root.appendingPathComponent("proje")
        try fm.createDirectory(at: src.appendingPathComponent("kilitli"), withIntermediateDirectories: true)
        try "x".write(to: src.appendingPathComponent("kilitli/a.txt"), atomically: true, encoding: .utf8)
        chmod(src.appendingPathComponent("kilitli").path, 0)
        XCTAssertThrowsError(try ArchiveEngine.collect([src], into: "", excludeMacJunk: true))
    }

    /// Akıllı çıkartma: "arsiv/proje/..." → "proje/..." (iç içe klasör yok).
    func testSmartExtractFlattensSingleFolder() throws {
        let folder = root.appendingPathComponent("proje")
        try fm.createDirectory(at: folder.appendingPathComponent("proje/alt"), withIntermediateDirectories: true)
        try "x".write(to: folder.appendingPathComponent("proje/alt/a.txt"), atomically: true, encoding: .utf8)
        let result = BrowserModel.flattenSingleItem(folder)
        XCTAssertEqual(result.lastPathComponent, "proje")
        XCTAssertTrue(fm.fileExists(atPath: root.appendingPathComponent("proje/alt/a.txt").path))
        XCTAssertFalse(fm.fileExists(atPath: root.appendingPathComponent("proje/proje").path))

        // Birden çok öğe varsa dokunulmaz.
        let multi = root.appendingPathComponent("coklu")
        try fm.createDirectory(at: multi, withIntermediateDirectories: true)
        try "1".write(to: multi.appendingPathComponent("a"), atomically: true, encoding: .utf8)
        try "2".write(to: multi.appendingPathComponent("b"), atomically: true, encoding: .utf8)
        XCTAssertEqual(BrowserModel.flattenSingleItem(multi), multi)
    }

    /// Eski (UTF-8 olmayan) ZIP adları seçilen kodlamayla çözülür.
    func testLegacyEncodingSetting() throws {
        let key = LegacyEncoding.defaultsKey
        let old = UserDefaults.standard.string(forKey: key)
        defer { UserDefaults.standard.set(old, forKey: key) }
        UserDefaults.standard.set(LegacyEncoding.cp866.rawValue, forKey: key)
        let bytes = Data([0x8F, 0xE0, 0xA8, 0xA2, 0xA5, 0xE2])   // "Привет" CP866
        XCTAssertEqual(String(data: bytes, encoding: LegacyEncoding.current.stringEncoding), "Привет")
    }
}

/// İkinci denetimde bulunanlar.
final class SecurityTests2: XCTestCase {
    var root: URL!
    let noProgress: ProgressHandler = { _, _ in }
    let fm = FileManager.default
    let q = Data("0083;00000000;Safari;".utf8)

    override func setUpWithError() throws {
        setlocale(LC_CTYPE, "UTF-8")
        root = fm.temporaryDirectory.appendingPathComponent("unpackfox-sec2-\(UUID().uuidString)")
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        if let en = fm.enumerator(atPath: root.path) {
            for case let p as String in en { chmod(root.appendingPathComponent(p).path, 0o755) }
        }
        try? fm.removeItem(at: root)
    }

    private func tar(_ args: [String], in dir: URL) throws {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/bsdtar")
        p.arguments = args
        p.currentDirectoryURL = dir
        try p.run(); p.waitUntilExit()
        XCTAssertEqual(p.terminationStatus, 0)
    }

    /// Salt okunur dosyalar ve örtük oluşan klasörler (ör. Evil.app/Contents/MacOS) de karantinaya alınır;
    /// herkesin yazabildiği izinler kaldırılır.
    func testQuarantineReadOnlyAndImplicitDirs() throws {
        let src = root.appendingPathComponent("src")
        try fm.createDirectory(at: src.appendingPathComponent("Evil.app/Contents/MacOS"), withIntermediateDirectories: true)
        try "#!/bin/sh".write(to: src.appendingPathComponent("Evil.app/Contents/MacOS/Evil"), atomically: true, encoding: .utf8)
        try "#!/bin/sh".write(to: src.appendingPathComponent("run.command"), atomically: true, encoding: .utf8)
        try "w".write(to: src.appendingPathComponent("open.txt"), atomically: true, encoding: .utf8)
        chmod(src.appendingPathComponent("run.command").path, 0o555)
        chmod(src.appendingPathComponent("Evil.app/Contents/MacOS/Evil").path, 0o555)
        chmod(src.appendingPathComponent("open.txt").path, 0o777)
        let archive = root.appendingPathComponent("a.tar")
        // Klasör girdisi olmadan: yalnızca dosyalar
        try tar(["-cf", archive.path, "-n", "Evil.app/Contents/MacOS/Evil", "run.command", "open.txt"], in: src)
        ArchiveEngine.setQuarantine(q, on: archive.path)

        let dest = root.appendingPathComponent("out")
        try ArchiveEngine.extract(archive, to: dest, only: nil, stripPrefix: "", password: nil,
                                  overwrite: .overwrite, progress: noProgress, cancel: CancelToken())
        for p in ["", "run.command", "Evil.app", "Evil.app/Contents", "Evil.app/Contents/MacOS", "Evil.app/Contents/MacOS/Evil", "open.txt"] {
            XCTAssertEqual(ArchiveEngine.quarantineAttribute(of: dest.appendingPathComponent(p)), q, "karantinasız: \(p)")
        }
        var st = stat()
        stat(dest.appendingPathComponent("run.command").path, &st)
        XCTAssertEqual(st.st_mode & 0o777, 0o555, "izin korunmalı")
        stat(dest.appendingPathComponent("open.txt").path, &st)
        XCTAssertEqual(st.st_mode & 0o022, 0, "herkes yazabilir olmamalı")
    }

    /// Arşivi düzenlemek karantina işaretini ve girdi adlarını korur.
    func testRewriteKeepsQuarantineAndNames() throws {
        let src = root.appendingPathComponent("src")
        try fm.createDirectory(at: src, withIntermediateDirectories: true)
        for n in ["a.txt", "b.txt"] { try n.write(to: src.appendingPathComponent(n), atomically: true, encoding: .utf8) }
        let zip = root.appendingPathComponent("x.zip")
        let items = try ArchiveEngine.collect([src.appendingPathComponent("a.txt"), src.appendingPathComponent("b.txt")],
                                              into: "", excludeMacJunk: true)
        try ArchiveEngine.write(to: zip, format: .zip, level: .normal, password: nil, existing: nil, existingPassword: nil,
                                remove: [], add: items, progress: noProgress, cancel: CancelToken())
        ArchiveEngine.setQuarantine(q, on: zip.path)
        try ArchiveEngine.write(to: zip, format: .zip, level: .normal, password: nil, existing: zip, existingPassword: nil,
                                remove: ["a.txt"], add: [], progress: noProgress, cancel: CancelToken())
        XCTAssertEqual(ArchiveEngine.quarantineAttribute(of: zip), q)
        XCTAssertEqual(try ArchiveEngine.list(zip, password: nil).entries.map(\.path), ["b.txt"])
    }

    /// Çok parçalı arşivde boşluktan sonraki eski parçalar dahil edilmez.
    func testVolumesStopAtGap() throws {
        for n in ["film.part1.rar", "film.part2.rar", "film.part9.rar"] {
            try Data().write(to: root.appendingPathComponent(n))
        }
        let v = ArchiveEngine.volumes(for: root.appendingPathComponent("film.part2.rar")).map(\.lastPathComponent)
        XCTAssertEqual(v, ["film.part1.rar", "film.part2.rar"])
    }

    /// Akıllı çıkartma sembolik bağlantıyı dışarı taşımaz; view() bağlantıları açmaz.
    func testSmartExtractKeepsSymlinkInside() throws {
        let folder = root.appendingPathComponent("arsiv")
        try fm.createDirectory(at: folder, withIntermediateDirectories: true)
        try fm.createSymbolicLink(atPath: folder.appendingPathComponent("etc").path, withDestinationPath: "/etc")
        XCTAssertEqual(BrowserModel.flattenSingleItem(folder), folder)
        XCTAssertTrue(BrowserModel.isExecutable(URL(fileURLWithPath: "/tmp/link.webloc")))
    }
}

final class BombTests: XCTestCase {
    func testZipBombIsStopped() throws {
        setlocale(LC_CTYPE, "UTF-8")
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("unpackfox-bomb-\(UUID().uuidString)")
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: root) }
        // 20 MB sıfır → birkaç KB'lık ZIP (oran > 1000)
        try Data(count: 20 << 20).write(to: root.appendingPathComponent("zeros.bin"))
        let zip = root.appendingPathComponent("bomb.zip")
        let items = try ArchiveEngine.collect([root.appendingPathComponent("zeros.bin")], into: "", excludeMacJunk: true)
        try ArchiveEngine.write(to: zip, format: .zip, level: .best, password: nil, existing: nil, existingPassword: nil,
                                remove: [], add: items, progress: { _, _ in }, cancel: CancelToken())
        let old = ArchiveEngine.bombMinBytes
        ArchiveEngine.bombMinBytes = 4 << 20
        defer { ArchiveEngine.bombMinBytes = old }
        XCTAssertThrowsError(try ArchiveEngine.extract(zip, to: root.appendingPathComponent("out"), only: nil, stripPrefix: "",
                                                       password: nil, overwrite: .overwrite, progress: { _, _ in },
                                                       cancel: CancelToken())) { error in
            guard case ArchiveError.limit = error else { return XCTFail("\(error)") }
        }
        // Normal sınırla aynı arşiv sorunsuz açılır (20 MB < 1 GB)
        ArchiveEngine.bombMinBytes = old
        XCTAssertNoThrow(try ArchiveEngine.extract(zip, to: root.appendingPathComponent("out2"), only: nil, stripPrefix: "",
                                                   password: nil, overwrite: .overwrite, progress: { _, _ in },
                                                   cancel: CancelToken()))
    }
}
