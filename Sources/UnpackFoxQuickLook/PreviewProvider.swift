import CArchive
import Foundation
import QuickLookUI
import UniformTypeIdentifiers

/// Finder'da arşivi seçip boşluk tuşuna basınca içindeki dosyaların listesini gösterir.
/// Yalnızca başlıklar okunur; hiçbir dosya çıkartılmaz, diske yazılmaz, ağa bağlanılmaz.
@objc(UnpackFoxPreviewProvider)
final class PreviewProvider: QLPreviewProvider, QLPreviewingController {
    private static let maxRows = 2_000

    func providePreview(for request: QLFilePreviewRequest) async throws -> QLPreviewReply {
        let url = request.fileURL
        let html = Self.render(url)
        return QLPreviewReply(dataOfContentType: .html, contentSize: CGSize(width: 760, height: 560)) { reply in
            reply.stringEncoding = .utf8
            reply.title = url.lastPathComponent
            return Data(html.utf8)
        }
    }

    struct Row { let path: String; let size: Int64; let isDir: Bool; let encrypted: Bool }

    static func list(_ url: URL) -> (rows: [Row], total: Int, bytes: Int64, format: String, error: String?) {
        guard let a = archive_read_new() else { return ([], 0, 0, "", "libarchive") }
        defer { archive_read_free(a) }
        archive_read_support_filter_all(a)
        archive_read_support_format_all(a)
        guard archive_read_open_filename(a, url.path, 64 * 1024) == ARCHIVE_OK else {
            return ([], 0, 0, "", archive_error_string(a).map { String(cString: $0) } ?? "")
        }
        var rows: [Row] = [], total = 0, bytes: Int64 = 0, error: String?
        var entry: OpaquePointer?
        while true {
            let rc = archive_read_next_header(a, &entry)
            if rc == ARCHIVE_EOF { break }
            if rc < ARCHIVE_WARN || entry == nil {
                error = archive_error_string(a).map { String(cString: $0) }
                break
            }
            let raw = archive_entry_pathname_utf8(entry).map { String(cString: $0) }
                ?? archive_entry_pathname(entry).map { String(cString: $0) } ?? "?"
            var path = raw.hasPrefix("./") ? String(raw.dropFirst(2)) : raw
            let isDir = archive_entry_filetype(entry) == 0o040000 || path.hasSuffix("/")
            if path.hasSuffix("/") { path.removeLast() }
            if path.isEmpty { continue }
            let size = min(max(archive_entry_size(entry), 0), 1 << 40)   // sahte boyutlar taşma yapmasın
            if !isDir { total += 1; bytes = bytes.addingReportingOverflow(size).overflow ? .max : bytes + size }
            if rows.count < maxRows {
                rows.append(Row(path: path, size: size, isDir: isDir, encrypted: archive_entry_is_encrypted(entry) != 0))
            }
            archive_read_data_skip(a)
        }
        let fmt = archive_format_name(a).map { String(cString: $0) } ?? ""
        return (rows, total, bytes, fmt, error)
    }

    static func render(_ url: URL) -> String {
        let r = list(url)
        let bf = ByteCountFormatter()
        func esc(_ s: String) -> String {
            s.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;")
                .replacingOccurrences(of: ">", with: "&gt;").replacingOccurrences(of: "\"", with: "&quot;")
        }
        let L = Strings.current
        var body = ""
        for row in r.rows.sorted(by: { $0.path.localizedStandardCompare($1.path) == .orderedAscending }) {
            let depth = row.path.split(separator: "/").count - 1
            let name = (row.path as NSString).lastPathComponent
            body += "<tr><td style=\"padding-left:\(8 + depth * 16)px\">\(row.isDir ? "📁" : "📄") \(esc(name))\(row.encrypted ? " 🔒" : "")</td>"
            body += "<td class=n>\(row.isDir ? "" : bf.string(fromByteCount: row.size))</td></tr>\n"
        }
        var notes = ""
        if r.rows.count < r.total + r.rows.filter(\.isDir).count, r.rows.count >= maxRows {
            notes += "<p class=note>\(esc(String(format: L.more, maxRows)))</p>"
        }
        if let e = r.error, !e.isEmpty {
            notes += "<p class=note>⚠️ \(esc(L.partial)) (\(esc(e)))</p>"
        }
        return """
        <!doctype html><html><head><meta charset="utf-8"><style>
        :root { color-scheme: light dark; }
        body { font: 13px -apple-system, sans-serif; margin: 0; }
        header { padding: 14px 16px 10px; border-bottom: 1px solid #8884; }
        h1 { font-size: 15px; margin: 0 0 4px; } .sub { color: #888; }
        table { border-collapse: collapse; width: 100%; }
        td { padding: 3px 8px; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; max-width: 560px; }
        tr:nth-child(even) { background: #8881; } .n { text-align: right; color: #888; font-variant-numeric: tabular-nums; }
        .note { color: #888; padding: 0 16px; }
        </style></head><body>
        <header><h1>\(esc(url.lastPathComponent))</h1>
        <div class=sub>\(esc(String(format: L.summary, r.total, bf.string(fromByteCount: r.bytes))))\(r.format.isEmpty ? "" : " · " + esc(r.format)) · UnpackFox</div></header>
        <table>\(body)</table>\(notes)
        </body></html>
        """
    }
}

/// Eklenti küçük tutulsun diye yalnızca birkaç metin; dil sistemden seçilir.
struct Strings {
    let summary: String, more: String, partial: String

    static var current: Strings {
        let lang = Bundle.preferredLocalizations(from: ["en", "tr", "de", "es", "fr", "ru", "zh-Hans", "zh-Hant", "ja"],
                                                 forPreferences: Locale.preferredLanguages).first ?? "en"
        switch lang {
        case "tr": return Strings(summary: "%ld dosya, %@", more: "Yalnızca ilk %ld öğe gösteriliyor.", partial: "Arşivin tamamı okunamadı")
        case "de": return Strings(summary: "%ld Dateien, %@", more: "Nur die ersten %ld Einträge werden angezeigt.", partial: "Das Archiv konnte nicht vollständig gelesen werden")
        case "es": return Strings(summary: "%ld archivos, %@", more: "Solo se muestran los primeros %ld elementos.", partial: "No se pudo leer todo el archivo")
        case "fr": return Strings(summary: "%ld fichiers, %@", more: "Seuls les %ld premiers éléments sont affichés.", partial: "L’archive n’a pas pu être lue entièrement")
        case "ru": return Strings(summary: "Файлов: %ld, %@", more: "Показаны только первые %ld элементов.", partial: "Архив прочитан не полностью")
        case "zh-Hans": return Strings(summary: "%ld 个文件，%@", more: "仅显示前 %ld 个项目。", partial: "无法完整读取归档")
        case "zh-Hant": return Strings(summary: "%ld 個檔案，%@", more: "僅顯示前 %ld 個項目。", partial: "無法完整讀取壓縮檔")
        case "ja": return Strings(summary: "%ld 個のファイル、%@", more: "最初の %ld 項目のみ表示しています。", partial: "アーカイブ全体を読み取れませんでした")
        default: return Strings(summary: "%ld files, %@", more: "Showing only the first %ld items.", partial: "The archive could not be read completely")
        }
    }
}
