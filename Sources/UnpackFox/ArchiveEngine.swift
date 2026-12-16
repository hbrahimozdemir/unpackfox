import Foundation
import CArchive

// MARK: - Veri tipleri

/// Arşivin bildirdiği boyut sahte olabilir (ör. Zip64 ile Int64.max): toplamlar taşmasın diye sınırlanır.
func clampSize(_ s: Int64) -> Int64 { min(max(s, 0), 1 << 40) }

/// Taşmayan toplama: sınırı aşarsa Int64.max'ta durur.
func satAdd(_ a: Int64, _ b: Int64) -> Int64 {
    let (r, o) = a.addingReportingOverflow(b); return o ? .max : r
}

struct ArchiveEntry: Hashable, Sendable {
    let path: String          // "klasor/dosya.txt" (baştaki ./ ve sondaki / yok)
    let size: Int64
    let modified: Date?
    let isDirectory: Bool
    let isSymlink: Bool
    let isEncrypted: Bool
    var hardlinkTarget: String? = nil
}

struct ArchiveListing: Sendable {
    var entries: [ArchiveEntry]
    var formatName: String
    var hasEncrypted: Bool
}

struct ExtractResult: Sendable {
    var count: Int
    /// CRC hatası gibi, dosyanın çıkartıldığı ama sorunlu olabileceği durumlar
    var warnings: [String]
    /// "Var olanları atla" modunda yazılmayan girdiler (arşivi çöpe taşımadan önce kontrol edilir)
    var skipped = 0
}

struct TestReport: Sendable {
    var checkedFiles: Int
    var errors: [String]
}

enum ArchiveError: LocalizedError {
    case open(String)
    case read(String)
    case write(String)
    case passwordRequired
    case wrongPassword
    case cancelled
    case unsupported(String)
    case unsafePath(String)
    case limit(String)

    var errorDescription: String? {
        switch self {
        case .open(let m): return L("Arşiv açılamadı: %@", m)
        case .read(let m): return L("Okuma hatası: %@", m)
        case .write(let m): return L("Yazma hatası: %@", m)
        case .passwordRequired: return L("Bu arşiv şifreli. Lütfen şifreyi girin.")
        case .wrongPassword: return L("Şifre yanlış.")
        case .cancelled: return L("İşlem iptal edildi.")
        case .unsupported(let m): return m
        case .limit(let m): return m
        case .unsafePath(let p): return L("Güvensiz dosya yolu atlandı: %@", p)
        }
    }
}

/// UnpackFox'nun oluşturabildiği biçimler. RAR yalnızca okunabilir (RAR oluşturmak
/// RARLAB'in lisanslı `rar` aracını gerektirir).
enum ArchiveFormat: String, CaseIterable, Identifiable, Sendable {
    case zip, sevenZip, tarGz, tarXz, tarBz2, tar

    var id: String { rawValue }

    var fileExtension: String {
        switch self {
        case .zip: return "zip"
        case .sevenZip: return "7z"
        case .tarGz: return "tar.gz"
        case .tarXz: return "tar.xz"
        case .tarBz2: return "tar.bz2"
        case .tar: return "tar"
        }
    }

    var displayName: String {
        switch self {
        case .zip: return "ZIP"
        case .sevenZip: return "7Z"
        case .tarGz: return "TAR.GZ"
        case .tarXz: return "TAR.XZ"
        case .tarBz2: return "TAR.BZ2"
        case .tar: return "TAR"
        }
    }

    var supportsPassword: Bool { self == .zip }
    var supportsLevel: Bool { self != .tar }

    /// Dosya adından yazılabilir biçimi tahmin eder; RAR vb. için nil döner.
    static func detect(_ url: URL) -> ArchiveFormat? {
        let n = url.lastPathComponent.lowercased()
        if n.hasSuffix(".zip") { return .zip }
        if n.hasSuffix(".7z") { return .sevenZip }
        if n.hasSuffix(".tar.gz") || n.hasSuffix(".tgz") { return .tarGz }
        if n.hasSuffix(".tar.xz") || n.hasSuffix(".txz") { return .tarXz }
        if n.hasSuffix(".tar.bz2") || n.hasSuffix(".tbz2") || n.hasSuffix(".tbz") { return .tarBz2 }
        if n.hasSuffix(".tar") { return .tar }
        return nil
    }

    /// Parçalara bölünmüş arşivin (7-Zip tarzı "ad.7z.001, ad.7z.002…") parça numarası olmadan adı.
    /// "yedek.7z.003" → "yedek.7z"; parçalı değilse nil.
    static func splitBaseName(_ name: String) -> String? {
        guard let r = name.range(of: #"\.[0-9]{3}$"#, options: .regularExpression) else { return nil }
        let base = String(name[..<r.lowerBound])
        let ext = (base as NSString).pathExtension.lowercased()
        return readableExtensions.contains(ext) ? base : nil
    }

    /// Bilinen arşiv uzantısını adın sonundan siler.
    static func stripExtension(_ name: String) -> String {
        let name = splitBaseName(name) ?? name
        let lower = name.lowercased()
        for ext in ["tar.gz", "tar.xz", "tar.bz2", "tgz", "txz", "tbz2", "tbz", "zip", "7z", "rar", "tar",
                    "gz", "xz", "bz2", "cab", "iso", "lzh", "lha", "arj", "cpio", "xar", "jar", "apk"] {
            if lower.hasSuffix("." + ext) { return String(name.dropLast(ext.count + 1)) }
        }
        return (name as NSString).deletingPathExtension
    }

    static let readableExtensions: Set<String> = [
        "rar", "zip", "7z", "tar", "gz", "tgz", "xz", "txz", "bz2", "tbz", "tbz2", "cab", "iso",
        "lzh", "lha", "arj", "cpio", "xar", "jar", "apk", "lzma", "z", "ipa", "epub", "pkg",
    ]

    /// Çıkartma klasörünün adı: "film.part1.rar" -> "film", "yedek.tar.gz" -> "yedek"
    static func folderName(for url: URL) -> String {
        var n = stripExtension(url.lastPathComponent)
        if let r = n.range(of: #"\.part[0-9]+$"#, options: [.regularExpression, .caseInsensitive]) { n.removeSubrange(r) }
        return n.isEmpty ? url.lastPathComponent : n
    }

    static func isArchive(_ url: URL) -> Bool {
        if url.lastPathComponent.lowercased().contains(".part") && url.pathExtension.lowercased() == "rar" { return true }
        if splitBaseName(url.lastPathComponent) != nil { return true }
        return readableExtensions.contains(url.pathExtension.lowercased())
    }
}

enum CompressionLevel: Int, CaseIterable, Identifiable, Sendable {
    case store = 0, fastest = 1, fast = 3, normal = 6, good = 7, best = 9
    var id: Int { rawValue }
    var displayName: String {
        switch self {
        case .store: return L("Saklama (sıkıştırma yok)")
        case .fastest: return L("En hızlı")
        case .fast: return L("Hızlı")
        case .normal: return L("Normal")
        case .good: return L("İyi")
        case .best: return L("En iyi")
        }
    }
}

enum OverwriteMode: String, CaseIterable, Identifiable, Sendable {
    case overwrite, skip
    var id: String { rawValue }
    var displayName: String {
        switch self {
        case .overwrite: return L("Üzerine yaz")
        case .skip: return L("Var olan dosyaları atla")
        }
    }
}

/// Arka plandaki işlemi iptal etmek için.
final class CancelToken: @unchecked Sendable {
    private let lock = NSLock()
    private var _cancelled = false
    var isCancelled: Bool { lock.lock(); defer { lock.unlock() }; return _cancelled }
    func cancel() { lock.lock(); _cancelled = true; lock.unlock() }
}

/// İlerleme bildirimi: (0...1 arası oran, o anki dosya adı)
typealias ProgressHandler = @Sendable (Double, String) -> Void

/// Arşive eklenecek bir disk dosyası.
struct AddItem: Sendable {
    let source: URL
    let archivePath: String
    let isDirectory: Bool
    let size: Int64
}

// MARK: - Motor

enum ArchiveEngine {
    private static let blockSize = 1 << 20

    // MARK: Okuma yardımcıları

    // MARK: Çok parçalı arşivler

    /// Çok parçalı bir arşivin tüm parçaları, sırayla. Tek parçalıysa [url].
    /// Desteklenen adlar: "ad.part1.rar, ad.part2.rar…", "ad.rar, ad.r00, ad.r01…"
    /// ve 7-Zip tarzı bölünmüş arşivler "ad.7z.001, ad.7z.002…" (ZIP, TAR… için de).
    static func volumes(for url: URL) -> [URL] {
        let fm = FileManager.default
        let dir = url.deletingLastPathComponent()
        let name = url.lastPathComponent

        if let base = ArchiveFormat.splitBaseName(name) {
            // 001'den başlayan kesintisiz dizi
            var seq: [URL] = []
            var i = 1
            while i < 1000 {
                let part = dir.appendingPathComponent(base + String(format: ".%03d", i))
                guard fm.fileExists(atPath: part.path) else { break }
                seq.append(part)
                i += 1
            }
            return seq.contains(where: { $0.lastPathComponent == name }) ? seq : [url]
        }
        let partRegex = try! NSRegularExpression(pattern: #"^(.*)\.part([0-9]+)\.rar$"#, options: .caseInsensitive)

        if let m = partRegex.firstMatch(in: name, range: NSRange(name.startIndex..., in: name)),
           let baseRange = Range(m.range(at: 1), in: name) {
            let base = String(name[baseRange])
            let siblings = (try? fm.contentsOfDirectory(atPath: dir.path)) ?? []
            var parts: [(Int, URL)] = []
            for s in siblings {
                guard let sm = partRegex.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)),
                      let b = Range(sm.range(at: 1), in: s), String(s[b]) == base,
                      let nr = Range(sm.range(at: 2), in: s), let n = Int(s[nr]) else { continue }
                parts.append((n, dir.appendingPathComponent(s)))
            }
            parts.sort { $0.0 < $1.0 }
            // Yalnızca 1'den başlayan kesintisiz dizi (ör. eski bir part9 dosyası dahil edilmez)
            var seq: [URL] = []
            for (k, part) in parts.enumerated() where part.0 == parts[0].0 + k { seq.append(part.1) }
            guard let firstNo = parts.first?.0, firstNo <= 1, seq.contains(where: { $0.lastPathComponent == name }) else { return [url] }
            return seq
        }

        let ext = url.pathExtension.lowercased()
        let isOldStyle = ext.count == 3 && ext.hasPrefix("r") && Int(ext.dropFirst()) != nil
        if ext == "rar" || isOldStyle {
            let base = url.deletingPathExtension()
            let first = base.appendingPathExtension(isOldStyle && !fm.fileExists(atPath: base.appendingPathExtension("rar").path)
                                                    ? "RAR" : "rar")
            var list = [first]
            var i = 0
            while true {
                let next = base.appendingPathExtension(String(format: "r%02d", i))
                let nextUpper = base.appendingPathExtension(String(format: "R%02d", i))
                if fm.fileExists(atPath: next.path) { list.append(next) }
                else if fm.fileExists(atPath: nextUpper.path) { list.append(nextUpper) }
                else { break }
                i += 1
            }
            if list.count > 1, fm.fileExists(atPath: first.path) { return list }
        }
        return [url]
    }

    /// "ad.001", "ad.002"… biçiminde zaten var olan parçalar (bölmeden önce denetlenir).
    static func existingNumberedParts(of url: URL) -> [URL] {
        let dir = url.deletingLastPathComponent(), base = url.lastPathComponent
        let names = (try? FileManager.default.contentsOfDirectory(atPath: dir.path)) ?? []
        return names.filter { n in
            guard n.hasPrefix(base + "."), n.count == base.count + 4 else { return false }
            return n.suffix(3).allSatisfy(\.isNumber)
        }.sorted().map { dir.appendingPathComponent($0) }
    }

    /// Bir arşivi "ad.7z.001, ad.7z.002…" parçalarına böler ve asıl dosyayı siler.
    /// Arşiv tek parçaya sığıyorsa dokunulmaz. 7-Zip, WinRAR ve The Unarchiver bu parçaları açabilir.
    static func split(_ url: URL, partSize: Int64, cancel: CancelToken) throws -> [URL] {
        precondition(partSize > 0)
        guard fileSize(url) > partSize else { return [url] }
        let fm = FileManager.default
        guard let input = FileHandle(forReadingAtPath: url.path) else {
            throw ArchiveError.read(L("%@ okunamadı", url.lastPathComponent))
        }
        defer { try? input.close() }
        var parts: [URL] = []
        do {
            var index = 1
            while true {
                let part = URL(fileURLWithPath: url.path + String(format: ".%03d", index))
                // O_EXCL: var olan bir dosyanın (ör. kullanıcının başka bir .002'si) üzerine asla yazılmaz.
                let fd = open(part.path, O_WRONLY | O_CREAT | O_EXCL, 0o644)
                guard fd >= 0 else {
                    throw ArchiveError.write(errno == EEXIST
                        ? L("“%@” zaten var. Başka bir arşiv adı seçin.", part.lastPathComponent)
                        : part.lastPathComponent)
                }
                parts.append(part)   // yalnızca bu çağrının oluşturduğu parçalar listelenir (hata olursa silinir)
                let out = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
                var written: Int64 = 0
                var eof = false
                while written < partSize {
                    if cancel.isCancelled { try? out.close(); throw ArchiveError.cancelled }
                    let chunk = try input.read(upToCount: Int(min(4 << 20, partSize - written))) ?? Data()
                    if chunk.isEmpty { eof = true; break }
                    try out.write(contentsOf: chunk)
                    written += Int64(chunk.count)
                }
                try out.close()
                if eof && written == 0 { try fm.removeItem(at: part); parts.removeLast() }
                if eof || written < partSize { break }
                // Tam sınırda biten dosyada son boş parça oluşmasın
                if (try input.offset()) >= UInt64(fileSize(url)) { break }
                index += 1
                if index > 999 { throw ArchiveError.write(L("Çok fazla parça (en fazla 999). Daha büyük bir parça boyutu seçin.")) }
            }
        } catch {
            for p in parts { try? fm.removeItem(at: p) }
            throw error
        }
        try fm.removeItem(at: url)
        return parts
    }

    /// Çok parçalı arşivde ilk parça; değilse kendisi.
    static func firstVolume(_ url: URL) -> URL { volumes(for: url).first ?? url }

    /// Arşivin diskteki toplam boyutu (tüm parçalar).
    static func inputSize(_ url: URL) -> Int64 {
        volumes(for: url).reduce(0) { $0 + fileSize($1) }
    }

    /// Okunan sıkıştırılmış bayt / toplam arşiv boyutu. Arşivi ikinci kez
    /// okumadan (önceden listelemeden) ilerleme hesaplamayı sağlar.
    private static func readFraction(_ a: OpaquePointer, _ total: Int64) -> Double {
        guard total > 0 else { return 0 }
        return min(1, max(0, Double(archive_filter_bytes(a, -1)) / Double(total)))
    }

    private static func openReader(_ url: URL, password: String?) throws -> OpaquePointer {
        guard let a = archive_read_new() else { throw ArchiveError.open(L("bellek yetersiz")) }
        archive_read_support_filter_all(a)
        archive_read_support_format_all(a)
        if let password, !password.isEmpty {
            archive_read_add_passphrase(a, password)
        }
        let vols = volumes(for: url)
        let rc: Int32
        if vols.count > 1 {
            let cstrs = vols.map { strdup($0.path) }
            defer { cstrs.forEach { free($0) } }
            var ptrs: [UnsafePointer<CChar>?] = cstrs.map { UnsafePointer($0) } + [nil]
            rc = ptrs.withUnsafeMutableBufferPointer { archive_read_open_filenames(a, $0.baseAddress, 64 * 1024) }
        } else {
            rc = archive_read_open_filename(a, url.path, 64 * 1024)
        }
        if rc != ARCHIVE_OK {
            let msg = errorString(a)
            archive_read_free(a)
            throw ArchiveError.open(msg)
        }
        return a
    }

    private static func errorString(_ a: OpaquePointer) -> String {
        if let c = archive_error_string(a) { return String(cString: c) }
        return L("bilinmeyen hata")
    }

    /// libarchive hata mesajını kullanıcıya uygun hataya çevirir.
    private static func classify(_ a: OpaquePointer, password: String?) -> ArchiveError {
        let msg = errorString(a)
        let lower = msg.lowercased()
        if lower.contains("passphrase") || lower.contains("password") || lower.contains("decrypt") {
            if let password, !password.isEmpty { return .wrongPassword }
            return .passwordRequired
        }
        if lower.contains("encrypt") {
            return .unsupported(L("Bu arşivin şifreleme türü desteklenmiyor (ör. şifreli RAR). Ayrıntı: %@", msg))
        }
        return .read(msg)
    }

    static func entryPath(_ e: OpaquePointer) -> String {
        var s = ""
        if let raw = archive_entry_pathname(e) {
            let data = Data(bytes: raw, count: strlen(raw))
            if let utf8 = String(data: data, encoding: .utf8) {
                s = utf8
            } else {
                // Eski (UTF-8 olmayan) ZIP adları: Ayarlar'daki kodlama, "otomatik"te dile göre
                s = String(data: data, encoding: LegacyEncoding.current.stringEncoding)
                    ?? String(decoding: data, as: UTF8.self)
            }
        } else if let u = archive_entry_pathname_utf8(e) {
            s = String(cString: u)
        }
        return normalize(s)
    }

    /// Girdinin ham adı UTF-8 mi? (Değilse eski kodlamalı ZIP adıdır.)
    static func rawPathIsUTF8(_ e: OpaquePointer) -> Bool {
        guard let raw = archive_entry_pathname(e) else { return true }
        return String(data: Data(bytes: raw, count: strlen(raw)), encoding: .utf8) != nil
    }

    static func normalize(_ p: String) -> String {
        var s = p.replacingOccurrences(of: "\\", with: "/")
        while s.hasPrefix("./") { s.removeFirst(2) }
        while s.hasPrefix("/") { s.removeFirst() }
        while s.hasSuffix("/") { s.removeLast() }
        return s.precomposedStringWithCanonicalMapping
    }

    private static func makeEntry(_ e: OpaquePointer) -> ArchiveEntry {
        let type = archive_entry_filetype(e) & mode_t(UNPACKFOX_AE_IFMT)
        let mtime = archive_entry_mtime(e)
        return ArchiveEntry(
            path: entryPath(e),
            size: archive_entry_size_is_set(e) != 0 ? clampSize(archive_entry_size(e)) : 0,
            modified: mtime > 0 ? Date(timeIntervalSince1970: TimeInterval(mtime)) : nil,
            isDirectory: type == mode_t(UNPACKFOX_AE_IFDIR),
            isSymlink: type == mode_t(UNPACKFOX_AE_IFLNK),
            isEncrypted: archive_entry_is_encrypted(e) != 0,
            hardlinkTarget: archive_entry_hardlink(e).map { normalize(String(cString: $0)) }
        )
    }

    /// `path`, `selection` içindeki bir yola eşit mi ya da onun altında mı?
    static func matches(_ path: String, _ selection: Set<String>) -> Bool {
        if selection.contains(path) { return true }
        var p = path
        while let slash = p.lastIndex(of: "/") {
            p = String(p[..<slash])
            if selection.contains(p) { return true }
        }
        return false
    }

    // MARK: Listeleme

    static func list(_ url: URL, password: String?) throws -> ArchiveListing {
        let a = try openReader(url, password: password)
        defer { archive_read_free(a) }
        var entries: [ArchiveEntry] = []
        var hasEncrypted = false
        var e: OpaquePointer?
        while true {
            let r = archive_read_next_header(a, &e)
            if r == ARCHIVE_EOF { break }
            if r < ARCHIVE_WARN { throw classify(a, password: password) }
            guard let e else { continue }
            let entry = makeEntry(e)
            if entry.isEncrypted { hasEncrypted = true }
            if !entry.path.isEmpty { entries.append(entry) }
            _ = archive_read_data_skip(a)
        }
        let format = archive_format_name(a).map { String(cString: $0) } ?? "?"
        if archive_read_has_encrypted_entries(a) > 0 { hasEncrypted = true }
        return ArchiveListing(entries: entries, formatName: format, hasEncrypted: hasEncrypted)
    }

    // MARK: Zip bombası / disk sınırları

    /// Bu kadar veri yazıldıktan sonra oran denetlenir (küçük arşivler etkilenmez).
    nonisolated(unsafe) static var bombMinBytes: Int64 = 1 << 30            // 1 GB
    /// Çıkan veri / arşiv boyutu bu oranı aşarsa durdurulur (normal dosyalar ~2–20 kat sıkışır).
    nonisolated(unsafe) static var bombMaxRatio: Int64 = 1000
    /// Çıkartma sonrası diskte en az bu kadar boş yer kalmalı.
    nonisolated(unsafe) static var diskReserve: Int64 = 512 << 20           // 512 MB
    /// Tek arşivde en fazla bu kadar dosya.
    nonisolated(unsafe) static var maxEntries = 2_000_000

    static func freeSpace(at url: URL) -> Int64? {
        let v = try? url.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey, .volumeAvailableCapacityKey])
        if let c = v?.volumeAvailableCapacityForImportantUsage, c > 0 { return c }
        return v?.volumeAvailableCapacity.map(Int64.init)
    }

    // MARK: Çıkartma

    /// - Parameters:
    ///   - only: Sadece bu yollar (ve altındakiler) çıkartılır; nil ise hepsi.
    ///   - stripPrefix: Arşiv içindeki bu klasör yolu hedefte atılır (ör. "a/b").
    @discardableResult
    static func extract(_ url: URL, to destination: URL, only: Set<String>?, stripPrefix: String,
                        password: String?, overwrite: OverwriteMode,
                        progress: ProgressHandler, cancel: CancelToken) throws -> ExtractResult {
        let totalBytes = inputSize(url)
        // Seçili dosyaların hepsi çıkınca arşivin geri kalanını okumadan dur
        var pending = only
        let a = try openReader(url, password: password)
        defer { archive_read_free(a) }
        guard let disk = archive_write_disk_new() else { throw ArchiveError.write(L("bellek yetersiz")) }
        defer { archive_write_free(disk) }
        var flags = ARCHIVE_EXTRACT_TIME | ARCHIVE_EXTRACT_PERM | ARCHIVE_EXTRACT_SECURE_SYMLINKS | ARCHIVE_EXTRACT_SECURE_NODOTDOT
        if overwrite == .skip { flags |= ARCHIVE_EXTRACT_NO_OVERWRITE }
        archive_write_disk_set_options(disk, Int32(flags))
        archive_write_disk_set_standard_lookup(disk)

        let destinationExisted = FileManager.default.fileExists(atPath: destination.path)
        try FileManager.default.createDirectory(at: destination, withIntermediateDirectories: true)
        // Hedefin kendisi sembolik bağlantı içerebilir (ör. /var -> /private/var);
        // güvenli-symlink kontrolü yalnızca arşivin oluşturduğu yolları denetlesin.
        // (resolvingSymlinksInPath /private önekini sildiği için realpath kullanılıyor.)
        let destination: URL = {
            guard let r = realpath(destination.path, nil) else { return destination }
            defer { free(r) }
            return URL(fileURLWithPath: String(cString: r), isDirectory: true)
        }()
        let prefix = stripPrefix.isEmpty ? "" : stripPrefix + "/"
        var count = 0
        var warnings: [String] = []
        var lastReport = Date.distantPast
        var e: OpaquePointer?

        func mapped(_ path: String) -> String? {
            guard path.hasPrefix(prefix) else { return nil }
            let rel = String(path.dropFirst(prefix.count))
            let parts = rel.split(separator: "/")
            if rel.isEmpty || parts.contains("..") { return nil }
            return destination.appendingPathComponent(rel).path
        }

        // İndirilen arşivin karantina işareti çıkan dosyalara da aktarılır; böylece
        // arşivden çıkan uygulamalar/betikler Gatekeeper denetiminden geçer.
        let quarantine = quarantineAttribute(of: firstVolume(url))
        // Bu çıkartmada yazılan arşiv yolları (hard link hedefi doğrulaması için)
        var written = Set<String>()
        var skipped = 0
        var writtenBytes: Int64 = 0
        var entriesSeen = 0
        let freeAtStart = freeSpace(at: destination)
        func checkLimits() throws {
            if let free = freeAtStart, writtenBytes > free - diskReserve {
                throw ArchiveError.limit(L("Diskte yeterli boş yer yok. Çıkartma, diski doldurmamak için durduruldu (%@ yazıldı).",
                                           ByteCountFormatter.string(fromByteCount: writtenBytes, countStyle: .file)))
            }
            if writtenBytes > bombMinBytes, totalBytes > 0, writtenBytes / max(totalBytes, 1) > bombMaxRatio {
                throw ArchiveError.limit(L("Bu arşiv olağandışı yüksek oranda sıkıştırılmış (zip bombası olabilir). Güvenlik için çıkartma durduruldu (%@ yazıldı).",
                                           ByteCountFormatter.string(fromByteCount: writtenBytes, countStyle: .file)))
            }
        }
        var tagged = Set<String>()
        let destPath = destination.path
        if let quarantine, !destinationExisted { setQuarantine(quarantine, on: destPath); tagged.insert(destPath) }
        /// Dosyayı ve hedef klasöre kadar (örtük oluşturulanlar dahil) tüm üst klasörlerini işaretle.
        func tag(_ target: String) {
            guard let quarantine else { return }
            var p = target
            while p.hasPrefix(destPath + "/"), !tagged.contains(p) {
                setQuarantine(quarantine, on: p)
                tagged.insert(p)
                p = (p as NSString).deletingLastPathComponent
            }
        }

        func skipEntry() { _ = archive_read_data_skip(a) }

        while true {
            if cancel.isCancelled { throw ArchiveError.cancelled }
            if let p = pending, p.isEmpty { break }
            let r = archive_read_next_header(a, &e)
            if r == ARCHIVE_EOF { break }
            if r == ARCHIVE_RETRY { continue }
            if r < ARCHIVE_WARN {
                let err = classify(a, password: password)
                // Tek bozuk girdi tüm çıkartmayı durdurmasın; ölümcül hata ya da şifre sorunu durdurur.
                if r == ARCHIVE_FAILED, case .read(let m) = err { warnings.append(m); continue }
                throw err
            }
            guard let e else { continue }
            entriesSeen += 1
            if entriesSeen > maxEntries {
                throw ArchiveError.limit(L("Arşivde çok fazla dosya var (%ld üzeri). Güvenlik için çıkartma durduruldu.", maxEntries))
            }
            let path = entryPath(e)
            if let only, !matches(path, only) { skipEntry(); continue }
            let ftype = archive_entry_filetype(e) & mode_t(UNPACKFOX_AE_IFMT)
            let isDir = ftype == mode_t(UNPACKFOX_AE_IFDIR)
            if !isDir { pending?.remove(path) }
            // Yalnızca normal dosya, klasör ve sembolik bağlantı (FIFO, aygıt dosyası vb. oluşturulmaz)
            if ftype != mode_t(UNPACKFOX_AE_IFREG) && !isDir && ftype != mode_t(UNPACKFOX_AE_IFLNK) && archive_entry_hardlink(e) == nil {
                warnings.append(L("Desteklenmeyen dosya türü atlandı: %@", path))
                skipEntry(); continue
            }
            // Herkesin yazabildiği izinleri ve setuid/setgid/sticky bitlerini kaldır
            archive_entry_set_perm(e, archive_entry_perm(e) & ~mode_t(0o7022))
            guard path.hasPrefix(prefix) else { skipEntry(); continue }
            guard let target = mapped(path) else {
                if path != stripPrefix { warnings.append(L("Güvensiz dosya yolu atlandı: %@", path)) }
                skipEntry(); continue
            }

            archive_entry_copy_pathname(e, target)
            if let hl = archive_entry_hardlink(e) {
                // GÜVENLİK: bağlantı yalnızca bu çıkartmada hedefe yazılmış bir dosyayı gösterebilir.
                // Aksi halde göreli bağlantı adı hedef klasörün dışındaki bir dosyaya bağlanabilir.
                let link = normalize(String(cString: hl))
                guard let t = mapped(link), written.contains(link) else {
                    warnings.append(L("Bağlantı hedefi çıkartılmadığı için atlandı: %@", path))
                    skipEntry(); continue
                }
                archive_entry_copy_hardlink(e, t)
            }

            let hr = archive_write_header(disk, e)
            if hr < ARCHIVE_WARN {
                var st = stat()
                let exists = lstat(target, &st) == 0
                // "Var olanları atla" modunda var olan dosya sessizce atlanır; diğer her şey bildirilir.
                if overwrite == .skip && exists { skipped += 1 } else { warnings.append("\(path): \(errorString(disk))") }
                if hr == ARCHIVE_FATAL { throw ArchiveError.write("\(path): \(errorString(disk))") }
                skipEntry(); continue
            }
            if !isDir {
                // Boyutu bilinmeyen girdiler (ör. bazı RAR5) de okunur: veri EOF'a kadar okunur.
                var buf: UnsafeRawPointer?
                var size = 0
                var offset: Int64 = 0
                while true {
                    if cancel.isCancelled { throw ArchiveError.cancelled }
                    let rr = archive_read_data_block(a, &buf, &size, &offset)
                    if rr == ARCHIVE_EOF { break }
                    if rr < ARCHIVE_OK {
                        let err = classify(a, password: password)
                        switch err {
                        case .passwordRequired, .wrongPassword, .unsupported: throw err
                        default: break
                        }
                        // ör. CRC hatası: WinRAR gibi dosyayı bırak ama kullanıcıyı uyar
                        warnings.append("\(path): \(errorString(a))")
                        if rr == ARCHIVE_FATAL { throw err }
                        break
                    }
                    if archive_write_data_block(disk, buf, size, offset) < 0 {
                        warnings.append("\(path): \(errorString(disk))")
                        break
                    }
                    writtenBytes += Int64(size)
                    try checkLimits()
                    if Date().timeIntervalSince(lastReport) > 0.08 {
                        lastReport = Date()
                        progress(readFraction(a, totalBytes), path)
                    }
                }
            }
            if archive_write_finish_entry(disk) < ARCHIVE_WARN {
                warnings.append("\(path): \(errorString(disk))")
            }
            tag(target)
            written.insert(path)
            count += 1
        }
        progress(1, "")
        return ExtractResult(count: count, warnings: warnings, skipped: skipped)
    }

    // MARK: Karantina (Gatekeeper)

    static let quarantineName = "com.apple.quarantine"

    static func quarantineAttribute(of url: URL) -> Data? {
        let size = getxattr(url.path, quarantineName, nil, 0, 0, 0)
        guard size > 0 else { return nil }
        var data = Data(count: size)
        let read = data.withUnsafeMutableBytes { getxattr(url.path, quarantineName, $0.baseAddress, size, 0, 0) }
        return read > 0 ? data.prefix(read) : nil
    }

    @discardableResult
    static func setQuarantine(_ value: Data, on path: String) -> Bool {
        func set() -> Bool {
            value.withUnsafeBytes { setxattr(path, quarantineName, $0.baseAddress, value.count, 0, XATTR_NOFOLLOW) } == 0
        }
        if set() { return true }
        // Salt okunur dosya/klasör: işaret koymak için geçici olarak yazma izni ver
        var st = stat()
        guard lstat(path, &st) == 0, (st.st_mode & S_IFMT) != S_IFLNK else { return false }
        guard chmod(path, st.st_mode | S_IWUSR) == 0 else { return false }
        defer { chmod(path, st.st_mode & 0o7777) }
        return set()
    }

    // MARK: Test

    static func test(_ url: URL, password: String?,
                     progress: ProgressHandler, cancel: CancelToken) throws -> TestReport {
        let totalBytes = inputSize(url)
        let a = try openReader(url, password: password)
        defer { archive_read_free(a) }
        var report = TestReport(checkedFiles: 0, errors: [])
        var lastReport = Date.distantPast
        var e: OpaquePointer?
        while true {
            if cancel.isCancelled { throw ArchiveError.cancelled }
            let r = archive_read_next_header(a, &e)
            if r == ARCHIVE_EOF { break }
            if r == ARCHIVE_RETRY { continue }
            if r < ARCHIVE_WARN {
                let err = classify(a, password: password)
                if case .read(let m) = err { report.errors.append(m); if r == ARCHIVE_FATAL { break } else { continue } }
                throw err
            }
            guard let e else { continue }
            let path = entryPath(e)
            let type = archive_entry_filetype(e) & mode_t(UNPACKFOX_AE_IFMT)
            if type == mode_t(UNPACKFOX_AE_IFDIR) { continue }   // klasörlerin verisi yok
            var buf: UnsafeRawPointer?
            var size = 0
            var offset: Int64 = 0
            while true {
                if cancel.isCancelled { throw ArchiveError.cancelled }
                let rr = archive_read_data_block(a, &buf, &size, &offset)
                if rr == ARCHIVE_EOF { break }
                if rr < ARCHIVE_OK {
                    if rr == ARCHIVE_WARN { report.errors.append("\(path): \(errorString(a))"); break }
                    let err = classify(a, password: password)
                    if case .read(let m) = err { report.errors.append("\(path): \(m)"); break }
                    throw err
                }
                if Date().timeIntervalSince(lastReport) > 0.08 {
                    lastReport = Date()
                    progress(readFraction(a, totalBytes), path)
                }
            }
            report.checkedFiles += 1
        }
        return report
    }

    // MARK: Oluşturma / Değiştirme

    /// Disk dosyalarını arşive eklenecek öğelere çevirir (klasörleri içiyle birlikte).
    /// Okunamayan dosya/klasör varsa hata verir: eksik arşiv oluşup kaynakların
    /// çöpe taşınmasını önlemek için.
    static func collect(_ sources: [URL], into base: String, excludeMacJunk: Bool) throws -> [AddItem] {
        var items: [AddItem] = []
        var unreadable: [String] = []
        let fm = FileManager.default
        func check(_ url: URL, isDir: Bool) {
            let ok = isDir ? (fm.isReadableFile(atPath: url.path) && fm.isExecutableFile(atPath: url.path))
                           : (isSymlink(url) || fm.isReadableFile(atPath: url.path))
            if !ok { unreadable.append(url.path) }
        }
        let prefix = base.isEmpty ? "" : base + "/"
        func junk(_ name: String) -> Bool {
            excludeMacJunk && (name == ".DS_Store" || name.hasPrefix("._") || name == "__MACOSX")
        }
        for src in sources {
            let name = src.lastPathComponent.precomposedStringWithCanonicalMapping
            if junk(name) { continue }
            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: src.path, isDirectory: &isDir) else { continue }
            let rootIsDir = isDir.boolValue && !isSymlink(src)
            check(src, isDir: rootIsDir)
            items.append(AddItem(source: src, archivePath: prefix + name, isDirectory: rootIsDir,
                                 size: rootIsDir ? 0 : fileSize(src)))
            guard rootIsDir, let en = fm.enumerator(atPath: src.path) else { continue }
            for case let relPath as String in en {
                let url = src.appendingPathComponent(relPath)
                if junk(url.lastPathComponent) {
                    en.skipDescendants()
                    continue
                }
                let vals = try? url.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey, .fileSizeKey])
                let dir = (vals?.isDirectory ?? false) && !(vals?.isSymbolicLink ?? false)
                let rel = relPath.precomposedStringWithCanonicalMapping
                check(url, isDir: dir)
                items.append(AddItem(source: url, archivePath: prefix + name + "/" + rel, isDirectory: dir,
                                     size: dir ? 0 : Int64(vals?.fileSize ?? 0)))
            }
        }
        if !unreadable.isEmpty {
            throw ArchiveError.read(L("Okunamayan dosyalar var (izin yok): %@",
                                      unreadable.prefix(5).joined(separator: ", ") + (unreadable.count > 5 ? "…" : "")))
        }
        return items
    }

    private static func isSymlink(_ url: URL) -> Bool {
        (try? url.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink) ?? false
    }

    static func fileSize(_ url: URL) -> Int64 {
        Int64((try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0)
    }

    private static func makeWriter(format: ArchiveFormat, level: CompressionLevel, password: String?) throws -> OpaquePointer {
        guard let w = archive_write_new() else { throw ArchiveError.write(L("bellek yetersiz")) }
        let lv = level.rawValue
        var options: [String] = []
        switch format {
        case .zip:
            archive_write_set_format_zip(w)
            if level == .store { options.append("zip:compression=store") }
            else { options.append("zip:compression=deflate"); options.append("zip:compression-level=\(lv)") }
            if let password, !password.isEmpty {
                options.append("zip:encryption=aes256")
                archive_write_set_passphrase(w, password)
            }
        case .sevenZip:
            archive_write_set_format_7zip(w)
            if level == .store { options.append("7zip:compression=store") }
            else { options.append("7zip:compression=lzma2"); options.append("7zip:compression-level=\(lv)") }
        case .tarGz:
            archive_write_set_format_pax_restricted(w)
            archive_write_add_filter_gzip(w)
            options.append("gzip:compression-level=\(max(1, lv))")
        case .tarXz:
            archive_write_set_format_pax_restricted(w)
            archive_write_add_filter_xz(w)
            options.append("xz:compression-level=\(lv)")
        case .tarBz2:
            archive_write_set_format_pax_restricted(w)
            archive_write_add_filter_bzip2(w)
            options.append("bzip2:compression-level=\(max(1, lv))")
        case .tar:
            archive_write_set_format_pax_restricted(w)
            archive_write_add_filter_none(w)
        }
        for opt in options where archive_write_set_options(w, opt) < ARCHIVE_WARN {
            let msg = errorString(w)
            archive_write_free(w)
            throw ArchiveError.write("\(opt): \(msg)")
        }
        return w
    }

    /// Yeni arşiv yazar. `existing` verilirse önce onun içeriği (`remove` hariç)
    /// kopyalanır; böylece mevcut arşive ekleme ve arşivden silme yapılabilir.
    /// Önce geçici dosyaya yazar, bitince hedefin yerine koyar.
    static func write(to destination: URL, format: ArchiveFormat, level: CompressionLevel, password: String?,
                      existing: URL?, existingPassword: String?, remove: Set<String>,
                      add: [AddItem], progress: ProgressHandler, cancel: CancelToken) throws {
        let fm = FileManager.default
        let tmp = destination.deletingLastPathComponent()
            .appendingPathComponent(".unpackfox-\(UUID().uuidString).tmp")
        var success = false
        defer { if !success { try? fm.removeItem(at: tmp) } }

        let w = try makeWriter(format: format, level: level, password: password)
        defer { archive_write_free(w) }
        if archive_write_open_filename(w, tmp.path) != ARCHIVE_OK {
            throw ArchiveError.write(errorString(w))
        }

        let replaced = Set(add.map(\.archivePath))
        var total: Int64 = add.reduce(0) { satAdd($0, $1.size) }
        if let existing {
            let oldEntries = try list(existing, password: existingPassword).entries
            func dropped(_ p: String) -> Bool { matches(p, remove) || replaced.contains(p) }
            // Kalan bir hard link, silinen/değiştirilen bir dosyayı gösteriyorsa verisi kaybolur: engelle.
            if let broken = oldEntries.first(where: { !dropped($0.path) && ($0.hardlinkTarget.map(dropped) ?? false) }) {
                throw ArchiveError.unsupported(L("“%@” başka bir dosyaya bağlı (hard link). Bağlantının hedefi silinemez veya değiştirilemez.", broken.path))
            }
            total = satAdd(total, oldEntries.filter { !dropped($0.path) }.reduce(0) { satAdd($0, $1.size) })
        }
        var done: Int64 = 0
        var lastReport = Date.distantPast
        func report(_ name: String) {
            if Date().timeIntervalSince(lastReport) > 0.08 {
                lastReport = Date()
                progress(total > 0 ? min(1, Double(done) / Double(total)) : 0, name)
            }
        }

        let buffer = UnsafeMutableRawPointer.allocate(byteCount: blockSize, alignment: 16)
        defer { buffer.deallocate() }

        // 1) Mevcut arşivin içeriğini kopyala
        if let existing {
            let r = try openReader(existing, password: existingPassword)
            defer { archive_read_free(r) }
            var e: OpaquePointer?
            while true {
                if cancel.isCancelled { throw ArchiveError.cancelled }
                let rc = archive_read_next_header(r, &e)
                if rc == ARCHIVE_EOF { break }
                if rc == ARCHIVE_RETRY { continue }
                if rc < ARCHIVE_WARN { throw classify(r, password: existingPassword) }
                guard let e else { continue }
                let path = entryPath(e)
                if path.isEmpty || matches(path, remove) || replaced.contains(path) {
                    _ = archive_read_data_skip(r); continue
                }
                // Ad yalnızca eski kodlamalıysa UTF-8'e çevrilir; aksi halde olduğu gibi korunur.
                if !rawPathIsUTF8(e) { archive_entry_update_pathname_utf8(e, path + (makeEntry(e).isDirectory ? "/" : "")) }
                if archive_write_header(w, e) < ARCHIVE_WARN { throw ArchiveError.write("\(path): \(errorString(w))") }
                while true {
                    if cancel.isCancelled { throw ArchiveError.cancelled }
                    let n = archive_read_data(r, buffer, blockSize)
                    if n == 0 { break }
                    if n < 0 { throw classify(r, password: existingPassword) }
                    if archive_write_data(w, buffer, n) < 0 { throw ArchiveError.write("\(path): \(errorString(w))") }
                    done += Int64(n)
                    report(path)
                }
                if archive_write_finish_entry(w) < ARCHIVE_WARN { throw ArchiveError.write("\(path): \(errorString(w))") }
            }
        }

        // 2) Yeni dosyaları ekle
        guard let disk = archive_read_disk_new() else { throw ArchiveError.write(L("bellek yetersiz")) }
        defer { archive_read_free(disk) }
        archive_read_disk_set_standard_lookup(disk)
        archive_read_disk_set_behavior(disk, ARCHIVE_READDISK_NO_XATTR | ARCHIVE_READDISK_NO_ACL)

        for item in add {
            if cancel.isCancelled { throw ArchiveError.cancelled }
            guard let entry = archive_entry_new() else { continue }
            defer { archive_entry_free(entry) }
            archive_entry_copy_sourcepath(entry, item.source.path)
            if archive_read_disk_entry_from_file(disk, entry, -1, nil) < ARCHIVE_WARN {
                throw ArchiveError.read("\(item.source.path): \(errorString(disk))")
            }
            archive_entry_update_pathname_utf8(entry, item.archivePath + (item.isDirectory ? "/" : ""))
            if archive_write_header(w, entry) < ARCHIVE_WARN {
                throw ArchiveError.write("\(item.archivePath): \(errorString(w))")
            }
            let isRegular = (archive_entry_filetype(entry) & mode_t(UNPACKFOX_AE_IFMT)) == mode_t(UNPACKFOX_AE_IFREG)
            if isRegular {
                guard let fh = FileHandle(forReadingAtPath: item.source.path) else {
                    throw ArchiveError.read(L("%@ okunamadı", item.source.path))
                }
                defer { try? fh.close() }
                while true {
                    if cancel.isCancelled { throw ArchiveError.cancelled }
                    let data = fh.readData(ofLength: blockSize)
                    if data.isEmpty { break }
                    let wrote = data.withUnsafeBytes { archive_write_data(w, $0.baseAddress, data.count) }
                    if wrote < 0 { throw ArchiveError.write("\(item.archivePath): \(errorString(w))") }
                    done += Int64(data.count)
                    report(item.archivePath)
                }
            }
            if archive_write_finish_entry(w) < ARCHIVE_WARN { throw ArchiveError.write("\(item.archivePath): \(errorString(w))") }
        }

        if archive_write_close(w) != ARCHIVE_OK { throw ArchiveError.write(errorString(w)) }

        if let existing, let q = quarantineAttribute(of: existing) { setQuarantine(q, on: tmp.path) }
        if fm.fileExists(atPath: destination.path) {
            _ = try fm.replaceItemAt(destination, withItemAt: tmp)
        } else {
            try fm.moveItem(at: tmp, to: destination)
        }
        success = true
        progress(1, "")
    }
}
