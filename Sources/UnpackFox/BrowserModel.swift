import AppKit
import OSLog
import SwiftUI
import UniformTypeIdentifiers

/// Listede gösterilen satır (disk dosyası ya da arşiv içi öğe).
struct Item: Identifiable, Hashable {
    let id: String            // disk: tam yol, arşiv: arşiv içi yol, "..": üst klasör
    let name: String
    let isDirectory: Bool
    let isParent: Bool
    let size: Int64
    let modified: Date?
    let kind: String
    let isEncrypted: Bool
    let fileURL: URL?         // yalnızca disk modunda

    var sizeKey: Int64 { isDirectory ? -1 : size }
    var dateKey: Date { modified ?? .distantPast }
    var nameKey: String { name.lowercased() }
}

enum Location: Equatable {
    case folder(URL)
    case archive(URL, inner: String)
}

struct ArchiveSummary {
    var url: URL
    var formatName: String
    var fileCount: Int
    var folderCount: Int
    var totalSize: Int64
    var archiveSize: Int64
    var encrypted: Bool
}

struct Operation: Identifiable {
    let id = UUID()
    var title: String
    var fraction: Double = 0
    var current: String = ""
    let cancel = CancelToken()
}

struct AddRequest: Identifiable {
    let id = UUID()
    var sources: [URL]
    var archiveURL: URL
    var format: ArchiveFormat
    var intoExisting: Bool
    var innerFolder: String
    /// 0 değilse arşiv bu boyutta parçalara bölünür ("ad.7z.001, ad.7z.002…").
    var splitSize: Int64 = 0
}

struct ExtractRequest: Identifiable {
    let id = UUID()
    var archives: [URL]
    var destination: URL
    var selectionOnly: Set<String>?
    var stripPrefix: String
    /// true: her arşiv kendi bulunduğu klasöre çıkartılır (destination yok sayılır).
    var besideEach = false
}

/// Bir arşivde oluşan hata; çoklu çıkartmada şifrenin doğru arşive sorulması için.
struct ArchiveFailure: Error {
    let archive: URL
    let index: Int
    let underlying: Error
    /// Bu çalıştırmada oluşturulan hedef klasör (yeniden denemede aynı klasör kullanılır).
    let destination: URL?
}

struct PasswordRequest: Identifiable {
    let id = UUID()
    var url: URL
    var message: String
    var onSubmit: (_ password: String, _ remember: Bool) -> Void
}

struct Message: Identifiable {
    let id = UUID()
    var title: String
    var text: String
}

@MainActor
final class BrowserModel: ObservableObject {
    @Published var location: Location
    @Published private(set) var items: [Item] = []
    @Published var selection = Set<Item.ID>()
    @Published var sortOrder: [KeyPathComparator<Item>] = [KeyPathComparator(\Item.nameKey)] { didSet { applySort() } }
    @Published var filterText = "" { didSet { rebuild() } }
    @Published var operation: Operation?
    @Published var addRequest: AddRequest?
    @Published var extractRequest: ExtractRequest?
    @Published var passwordRequest: PasswordRequest?
    @Published var message: Message?
    @Published var summary: ArchiveSummary?
    @Published var showWizard = false

    // Açık arşivin durumu
    private(set) var archiveEntries: [ArchiveEntry] = []
    private var archiveListing: ArchiveListing?
    private var tree: [String: [Item]] = [:]
    private var passwords: [URL: String] = [:]
    private var keychainChecked = Set<URL>()

    /// Bu oturumda girilen ya da Anahtar Zinciri'nde kayıtlı şifre.
    private func knownPassword(_ url: URL) -> String? {
        if let p = passwords[url] { return p }
        guard !keychainChecked.contains(url) else { return nil }
        keychainChecked.insert(url)
        let p = PasswordStore.password(for: url)
        if let p { passwords[url] = p }
        return p
    }

    /// Birden çok arşivin şifresini (varsa) önceden yükler; arka plan işine anlık kopya verilir.
    private func passwordSnapshot(_ urls: [URL]) -> [URL: String] {
        for u in urls { _ = knownPassword(u) }
        return passwords
    }
    private var rawItems: [Item] = []

    init() {
        var start = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser
        if let last = UserDefaults.standard.string(forKey: "lastFolder"),
           FileManager.default.fileExists(atPath: last) { start = URL(fileURLWithPath: last) }
        location = .folder(start)
        rebuild()
    }

    // MARK: Konum bilgisi

    var isInArchive: Bool { if case .archive = location { return true } else { return false } }

    var currentArchive: URL? { if case .archive(let u, _) = location { return u } else { return nil } }

    var innerPath: String { if case .archive(_, let p) = location { return p } else { return "" } }

    var archiveIsWritable: Bool {
        guard let url = currentArchive else { return false }
        return ArchiveFormat.detect(url) != nil
    }

    var title: String {
        switch location {
        case .folder(let u): return u.path == "/" ? "/" : u.lastPathComponent
        case .archive(let u, let p): return p.isEmpty ? u.lastPathComponent : "\(u.lastPathComponent) – \(p)"
        }
    }

    /// Yalnızca ekran görüntüsü üretimi için: gösterilen yolu kısaltır.
    nonisolated(unsafe) static var pathDisplayRewrite: ((String) -> String)?

    var pathDisplay: String {
        let path: String
        switch location {
        case .folder(let u): path = u.path
        case .archive(let u, let p): path = p.isEmpty ? u.path : u.path + "/" + p
        }
        return Self.pathDisplayRewrite?(path) ?? path
    }

    var selectedItems: [Item] { items.filter { selection.contains($0.id) && !$0.isParent } }

    var statusText: String {
        let sel = selectedItems
        if !sel.isEmpty {
            let size = sel.reduce(Int64(0)) { satAdd($0, $1.isDirectory ? 0 : $1.size) }
            return L("Seçili: %ld öğe, %@", sel.count, Fmt.bytes(size))
        }
        let files = items.filter { !$0.isDirectory && !$0.isParent }
        let dirs = items.filter { $0.isDirectory && !$0.isParent }.count
        let size = files.reduce(Int64(0)) { satAdd($0, $1.size) }
        return L("Toplam %ld klasör ve %ld dosyada %@", dirs, files.count, Fmt.bytes(size))
    }

    // MARK: Gezinme

    func navigate(to loc: Location) {
        location = loc
        if case .folder(let u) = loc { UserDefaults.standard.set(u.path, forKey: "lastFolder") }
        selection = []
        rebuild()
    }

    func goUp() {
        switch location {
        case .folder(let u):
            let parent = u.deletingLastPathComponent()
            if parent.path != u.path { navigate(to: .folder(parent)) }
        case .archive(let u, let p):
            if p.isEmpty {
                closeArchive()
                navigate(to: .folder(u.deletingLastPathComponent()))
                selection = [u.path]
            } else {
                let parent = (p as NSString).deletingLastPathComponent
                navigate(to: .archive(u, inner: parent))
            }
        }
    }

    func goTo(path: String) {
        let expanded = (path as NSString).expandingTildeInPath
        var isDir: ObjCBool = false
        if FileManager.default.fileExists(atPath: expanded, isDirectory: &isDir) {
            let url = URL(fileURLWithPath: expanded)
            if isDir.boolValue { closeArchive(); navigate(to: .folder(url)) }
            else if ArchiveFormat.isArchive(url) { openArchive(url) }
        } else {
            NSSound.beep()
        }
    }

    /// Aynı çift tıklama hem hücreden hem tablodan gelebilir: ikincisi yok sayılır.
    private var lastActivation: (id: String, time: Date)?

    func activate(_ item: Item) {
        let now = Date()
        if let last = lastActivation, last.id == item.id, now.timeIntervalSince(last.time) < 0.5 { return }
        lastActivation = (item.id, now)
        if item.isParent { goUp(); return }
        switch location {
        case .folder:
            guard let url = item.fileURL else { return }
            if item.isDirectory && !isPackage(url) { navigate(to: .folder(url)) }
            else if ArchiveFormat.isArchive(url) { openArchive(url) }
            else { NSWorkspace.shared.open(url) }
        case .archive(let u, _):
            if item.isDirectory { navigate(to: .archive(u, inner: item.id)) }
            else { view([item]) }
        }
    }

    private func isPackage(_ url: URL) -> Bool {
        (try? url.resourceValues(forKeys: [.isPackageKey]).isPackage) ?? false
    }

    func refresh() {
        if let url = currentArchive {
            let inner = innerPath
            loadArchive(url) { [weak self] in
                guard let self else { return }
                if self.tree[inner] != nil { self.location = .archive(url, inner: inner) }
                self.rebuild()
            }
        } else {
            rebuild()
        }
    }

    // MARK: Arşiv açma

    func open(urls: [URL]) {
        let archives = urls.filter { ArchiveFormat.isArchive($0) }
        if urls.count == 1, let first = archives.first {
            openArchive(first)
        } else if !urls.isEmpty {
            if urls.count == 1, urls[0].hasDirectoryPath {
                closeArchive(); navigate(to: .folder(urls[0])); return
            }
            beginAdd(sources: urls)
        }
    }

    func openArchive(_ url: URL) {
        let url = ArchiveEngine.firstVolume(url)
        loadArchive(url) { [weak self] in
            self?.navigate(to: .archive(url, inner: ""))
            NSDocumentController.shared.noteNewRecentDocumentURL(url)
        }
    }

    private func closeArchive() {
        dragCache = [:]
        archiveEntries = []
        archiveListing = nil
        tree = [:]
    }

    private func loadArchive(_ url: URL, then: @escaping () -> Void) {
        dragCache = [:]
        let password = knownPassword(url)
        Task {
            let result = await Task.detached { Result { try ArchiveEngine.list(url, password: password) } }.value
            switch result {
            case .success(let listing):
                self.archiveListing = listing
                self.archiveEntries = listing.entries
                self.buildTree()
                then()
            case .failure(let error as ArchiveError):
                switch error {
                case .passwordRequired, .wrongPassword:
                    self.askPassword(for: url, message: error.localizedDescription) { self.loadArchive(url, then: then) }
                default:
                    self.show(error, title: url.lastPathComponent)
                }
            case .failure(let error):
                self.show(error, title: url.lastPathComponent)
            }
        }
    }

    private func askPassword(for url: URL, message: String, retry: @escaping () -> Void) {
        // Elimizdeki şifre işe yaramadıysa bu oturum için unut. Anahtar Zinciri'ndeki kayıt sessizce
        // silinmez; kullanıcı yeni şifreyi "kaydet" ile girerse üzerine yazılır.
        passwords[url] = nil
        let request = PasswordRequest(url: url, message: message) { [weak self] pw, remember in
            self?.passwords[url] = pw
            if remember { PasswordStore.save(pw, for: url) }
            retry()
        }
        // İlerleme sayfası kapanırken aynı anda yeni sayfa açılırsa SwiftUI onu gösteremeyebilir.
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(350))
            self?.passwordRequest = request
        }
    }

    /// Şifre hatasıysa şifre sorar ve true döner.
    private func handlePasswordError(_ error: Error, archive: URL, retry: @escaping () -> Void) -> Bool {
        guard let ae = error as? ArchiveError else { return false }
        switch ae {
        case .passwordRequired, .wrongPassword:
            askPassword(for: archive, message: ae.localizedDescription, retry: retry)
            return true
        default:
            return false
        }
    }

    /// "a/../b", ".", "/x" gibi yollar ağaçta gösterilmez (çıkartmada da atlanır).
    nonisolated static func isCleanPath(_ p: String) -> Bool {
        !p.hasPrefix("/") && !p.split(separator: "/", omittingEmptySubsequences: false)
            .contains { $0.isEmpty || $0 == "." || $0 == ".." }
    }

    /// Arşiv girdilerinden klasör ağacı kurar (eksik klasör girdilerini de üretir).
    private func buildTree() {
        var dirs: [String: (date: Date?, encrypted: Bool)] = ["": (nil, false)]
        var files: [String: [Item]] = [:]
        for e in archiveEntries where Self.isCleanPath(e.path) {
            var parent = (e.path as NSString).deletingLastPathComponent
            if e.isDirectory {
                dirs[e.path] = (e.modified, false)
            } else {
                let name = (e.path as NSString).lastPathComponent
                files[parent, default: []].append(Item(
                    id: e.path, name: name, isDirectory: false, isParent: false, size: e.size,
                    modified: e.modified, kind: Fmt.kind(forName: name), isEncrypted: e.isEncrypted, fileURL: nil))
            }
            // ara klasörler
            while !parent.isEmpty, dirs[parent] == nil {
                dirs[parent] = (nil, false)
                parent = (parent as NSString).deletingLastPathComponent
            }
        }
        var t: [String: [Item]] = [:]
        for (path, info) in dirs where !path.isEmpty {
            let parent = (path as NSString).deletingLastPathComponent
            let name = (path as NSString).lastPathComponent
            t[parent, default: []].append(Item(
                id: path, name: name, isDirectory: true, isParent: false, size: 0,
                modified: info.date, kind: L("Klasör"), isEncrypted: false, fileURL: nil))
        }
        for (parent, list) in files { t[parent, default: []].append(contentsOf: list) }
        // klasör boyutlarını hesapla
        var dirSizes: [String: Int64] = [:]
        for e in archiveEntries where !e.isDirectory && Self.isCleanPath(e.path) {
            var p = (e.path as NSString).deletingLastPathComponent
            while !p.isEmpty {
                dirSizes[p] = satAdd(dirSizes[p] ?? 0, e.size)
                p = (p as NSString).deletingLastPathComponent
            }
        }
        for (k, list) in t {
            t[k] = list.map { item in
                guard item.isDirectory else { return item }
                return Item(id: item.id, name: item.name, isDirectory: true, isParent: false,
                            size: dirSizes[item.id] ?? 0, modified: item.modified, kind: item.kind,
                            isEncrypted: false, fileURL: nil)
            }
        }
        tree = t
    }

    // MARK: Liste oluşturma

    func rebuild() {
        var list: [Item] = []
        switch location {
        case .folder(let url):
            let keys: [URLResourceKey] = [.isDirectoryKey, .fileSizeKey, .contentModificationDateKey, .localizedTypeDescriptionKey, .isPackageKey]
            let urls = (try? FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles])) ?? []
            list = urls.map { u in
                let v = try? u.resourceValues(forKeys: Set(keys))
                let isDir = (v?.isDirectory ?? false) && !(v?.isPackage ?? false)
                return Item(id: u.path, name: u.lastPathComponent, isDirectory: isDir, isParent: false,
                            size: Int64(v?.fileSize ?? 0), modified: v?.contentModificationDate,
                            kind: isDir ? L("Klasör") : (v?.localizedTypeDescription ?? Fmt.kind(forName: u.lastPathComponent)),
                            isEncrypted: false, fileURL: u)
            }
            if url.path != "/" { list.insert(parentItem, at: 0) }
        case .archive(_, let inner):
            list = tree[inner] ?? []
            list.insert(parentItem, at: 0)
        }
        if !filterText.isEmpty {
            list = list.filter { $0.isParent || $0.name.localizedCaseInsensitiveContains(filterText) }
        }
        rawItems = list
        applySort()
    }

    private var parentItem: Item {
        Item(id: "..", name: "..", isDirectory: true, isParent: true, size: 0, modified: nil,
             kind: L("Üst klasör"), isEncrypted: false, fileURL: nil)
    }

    private func applySort() {
        var list = rawItems
        let comparators = sortOrder
        list.sort { a, b in
            if a.isParent != b.isParent { return a.isParent }
            if a.isDirectory != b.isDirectory { return a.isDirectory }
            for c in comparators {
                switch c.compare(a, b) {
                case .orderedAscending: return true
                case .orderedDescending: return false
                case .orderedSame: continue
                }
            }
            return false
        }
        items = list
    }

    // MARK: Yardımcılar

    func show(_ error: Error, title: String = L("Hata")) {
        message = Message(title: title, text: error.localizedDescription)
    }

    /// İşlemi arka planda çalıştırır; ilerleme sayfasını yönetir.
    private func run<T>(_ title: String, work: @escaping @Sendable (CancelToken, @escaping ProgressHandler) throws -> T,
                        completion: @escaping (Result<T, Error>) -> Void) {
        // Aynı anda tek işlem: ilerleme penceresi ve İptal düğmesi her zaman doğru işi gösterir.
        guard operation == nil else { NSSound.beep(); return }
        var op = Operation(title: title)
        op.current = L("Hazırlanıyor…")
        operation = op
        let token = op.cancel
        let id = op.id
        let progress: ProgressHandler = { fraction, current in
            Task { @MainActor [weak self] in
                guard let self, self.operation?.id == id else { return }
                self.operation?.fraction = fraction
                if !current.isEmpty { self.operation?.current = current }
                DockProgress.show(fraction)
            }
        }
        Task {
            let result = await Task.detached { Result { try work(token, progress) } }.value
            self.operation = nil
            DockProgress.finish()
            completion(result)
        }
    }

    // MARK: Komutlar – Ekle

    /// "Ekle" düğmesi: diskte seçili dosyaları arşivler; arşiv içindeyken dosya seçtirip ekler.
    func addCommand() {
        switch location {
        case .folder:
            let urls = selectedItems.compactMap(\.fileURL)
            if urls.isEmpty {
                pickFiles { [weak self] in self?.beginAdd(sources: $0) }
            } else {
                beginAdd(sources: urls)
            }
        case .archive:
            pickFiles { [weak self] in self?.beginAdd(sources: $0) }
        }
    }

    private func pickFiles(_ done: @escaping ([URL]) -> Void) {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = true
        panel.canChooseFiles = true
        panel.prompt = L("Ekle")
        panel.message = L("Arşive eklenecek dosya ve klasörleri seçin")
        if panel.runModal() == .OK { done(panel.urls) }
    }

    func beginAdd(sources: [URL], intoOpenArchive: Bool = true) {
        guard !sources.isEmpty else { return }
        if intoOpenArchive, let archive = currentArchive {
            guard let format = ArchiveFormat.detect(archive) else {
                message = Message(title: L("Salt okunur arşiv"),
                                  text: L("Bu arşiv türü (%@) değiştirilemez. RAR arşivleri yalnızca açılabilir; RAR oluşturmak ya da değiştirmek RARLAB'in lisanslı aracını gerektirir.", archive.pathExtension.uppercased()))
                return
            }
            addRequest = AddRequest(sources: sources, archiveURL: archive, format: format, intoExisting: true, innerFolder: innerPath)
        } else {
            let first = sources[0]
            let base = sources.count == 1
                ? ArchiveFormat.stripExtension(first.lastPathComponent)
                : first.deletingLastPathComponent().lastPathComponent
            let dir = first.deletingLastPathComponent()
            let format = ArchiveFormat(rawValue: UserDefaults.standard.string(forKey: "lastFormat") ?? "") ?? .zip
            addRequest = AddRequest(sources: sources,
                                    archiveURL: dir.appendingPathComponent(base.isEmpty ? L("Arşiv") : base).appendingPathExtension(format.fileExtension),
                                    format: format, intoExisting: false, innerFolder: "")
        }
    }

    func performAdd(_ req: AddRequest, level: CompressionLevel, password: String?, excludeJunk: Bool, trashSources: Bool) {
        addRequest = nil
        let dest = req.archiveURL.standardizedFileURL
        // Arşiv, kaynaklardan birinin kendisi ya da içinde olamaz (ör. "a.zip" → "a.zip").
        if let clash = req.sources.first(where: { src in
            let s = src.standardizedFileURL.path
            return dest.path == s || dest.path.hasPrefix(s + "/")
        }) {
            message = Message(title: L("Arşivleme başarısız"),
                              text: L("Arşiv, eklenen “%@” ile aynı yerde olamaz. Başka bir arşiv adı seçin.", clash.lastPathComponent))
            return
        }
        let splitSize = req.intoExisting ? 0 : req.splitSize
        if splitSize > 0 {
            // Bölünecek arşiv var olan bir arşive eklenmez; eski parçaların üzerine de yazılmaz.
            let taken0 = FileManager.default.fileExists(atPath: dest.path) ? [dest] : []
            if let taken = (taken0 + ArchiveEngine.existingNumberedParts(of: dest)).first {
                message = Message(title: L("Arşivleme başarısız"),
                                  text: L("“%@” zaten var. Başka bir arşiv adı seçin.", taken.lastPathComponent))
                return
            }
        }
        UserDefaults.standard.set(req.format.rawValue, forKey: "lastFormat")
        if req.format != .tar { UserDefaults.standard.set(level.rawValue, forKey: "lastLevel") }
        let existingPW = knownPassword(dest)
        // Aynı biçimde bir arşiv zaten varsa, WinRAR gibi ona ekle.
        let existing: URL? = FileManager.default.fileExists(atPath: dest.path) && ArchiveFormat.detect(dest) == req.format ? dest : nil
        // Eski şifre yalnızca var olan arşiv gerçekten şifreliyse kullanılır; şifresiz arşiv sessizce şifrelenmez.
        let existingEncrypted = existing.map { (try? ArchiveEngine.list($0, password: existingPW).hasEncrypted) ?? true } ?? false
        let writePW = (password?.isEmpty == false) ? password : (existingEncrypted ? existingPW : nil)
        let sources = req.sources
        let inner = req.innerFolder
        let format = req.format
        run(L("%@ oluşturuluyor", dest.lastPathComponent)) { cancel, progress in
            let add = try ArchiveEngine.collect(sources, into: inner, excludeMacJunk: excludeJunk)
            try ArchiveEngine.write(to: dest, format: format, level: level, password: writePW,
                                    existing: existing, existingPassword: existingPW, remove: [],
                                    add: add, progress: progress, cancel: cancel)
            if splitSize > 0 {
                progress(1, L("Parçalara bölünüyor…"))
                _ = try ArchiveEngine.split(dest, partSize: splitSize, cancel: cancel)
            }
        } completion: { [weak self] result in
            guard let self else { return }
            switch result {
            case .success:
                // Bölündüyse artık ilk parça ("ad.7z.001") arşivin kendisidir
                let made = FileManager.default.fileExists(atPath: dest.path) ? dest : URL(fileURLWithPath: dest.path + ".001")
                if let writePW { self.passwords[made] = writePW }
                if trashSources {
                    // Yalnızca arşiv gerçekten oluştuysa; arşivin kendisi asla çöpe gitmez.
                    let ok = (try? made.checkResourceIsReachable()) ?? false
                    for s in sources where ok && s.standardizedFileURL != dest {
                        try? FileManager.default.trashItem(at: s, resultingItemURL: nil)
                    }
                }
                if self.currentArchive == dest { self.refresh() } else {
                    self.rebuild()
                    self.selection = [made.path]
                }
                self.notifyDone(L("%@ oluşturuldu", made == dest ? dest.lastPathComponent
                                  : dest.lastPathComponent + ".001…"))
            case .failure(let error):
                if case ArchiveError.cancelled = error { return }
                // Şifreli bir arşive ekleniyorsa şifre sor ve tekrar dene.
                if existing != nil, self.handlePasswordError(error, archive: dest, retry: {
                    self.performAdd(req, level: level, password: password, excludeJunk: excludeJunk, trashSources: trashSources)
                }) { return }
                self.show(error, title: L("Arşivleme başarısız"))
            }
        }
    }

    // MARK: Komutlar – Çıkart

    private var selectedArchives: [URL] {
        selectedItems.compactMap(\.fileURL).filter { ArchiveFormat.isArchive($0) }
    }

    var canExtract: Bool {
        isInArchive || (!selection.isEmpty && !selectedArchives.isEmpty)
    }

    private func openArchiveRequest(_ url: URL, inner: String) -> ExtractRequest {
        let ids = Set(selectedItems.map(\.id))
        return ExtractRequest(archives: [url], destination: url.deletingLastPathComponent(),
                              selectionOnly: ids.isEmpty ? nil : ids, stripPrefix: inner)
    }

    func extractCommand() {
        switch location {
        case .folder(let dir):
            let archives = selectedArchives
            guard !archives.isEmpty else {
                message = Message(title: L("Çıkart"), text: L("Önce listeden bir ya da daha fazla arşiv dosyası seçin."))
                return
            }
            extractRequest = ExtractRequest(archives: archives, destination: dir, selectionOnly: nil, stripPrefix: "")
        case .archive(let url, let inner):
            extractRequest = openArchiveRequest(url, inner: inner)
        }
    }

    /// WinRAR "Buraya çıkart": arşivin bulunduğu klasöre doğrudan çıkartır.
    func extractHere() { quickExtract(subfolder: false) }

    /// WinRAR "<ad>\ klasörüne çıkart": arşiv adıyla yeni bir klasöre çıkartır.
    func extractToNamedFolder() { quickExtract(subfolder: true) }

    private func quickExtract(subfolder: Bool) {
        switch location {
        case .folder:
            extract(archives: selectedArchives, subfolder: subfolder)
        case .archive(let url, let inner):
            performExtract(openArchiveRequest(url, inner: inner), subfolder: subfolder,
                           overwrite: .skip, reveal: true)
        }
    }

    /// Her arşivi kendi bulunduğu klasöre çıkartır (Finder servisleri de bunu kullanır).
    func extract(archives: [URL], subfolder: Bool, fromService: Bool = false) {
        let archives = Self.uniqueVolumes(archives)
        guard let first = archives.first else {
            message = Message(title: L("Çıkart"), text: L("Önce listeden bir ya da daha fazla arşiv dosyası seçin."))
            return
        }
        // Tek işlemde: tek ilerleme penceresi, tek İptal düğmesi.
        performExtract(ExtractRequest(archives: archives, destination: first.deletingLastPathComponent(),
                                      selectionOnly: nil, stripPrefix: "", besideEach: true),
                       subfolder: subfolder, overwrite: .skip, reveal: archives.count == 1, fromService: fromService)
    }

    func performExtract(_ req: ExtractRequest, subfolder: Bool, overwrite: OverwriteMode, reveal: Bool,
                        startAt: Int = 0, reuseDestination: URL? = nil, fromService: Bool = false) {
        extractRequest = nil
        let archives = Self.uniqueVolumes(req.archives)
        guard startAt < archives.count else { return }
        let pw = passwordSnapshot(archives)
        let fullExtract = req.selectionOnly == nil && req.stripPrefix.isEmpty
        let smart = fullExtract && Prefs.smartExtract
        let trashArchive = fullExtract && Prefs.trashArchiveAfterExtract
        let title = archives.count == 1 ? L("%@ çıkartılıyor", archives[0].lastPathComponent)
                                        : L("%ld arşiv çıkartılıyor", archives.count)
        run(title) { cancel, progress in
            var lastDest = req.destination
            var warnings: [String] = []
            for i in startAt..<archives.count {
                let archive = archives[i]
                let base = req.besideEach ? archive.deletingLastPathComponent() : req.destination
                var dest = base
                var createdFolder = false
                if subfolder {
                    if i == startAt, let reuse = reuseDestination { dest = reuse } else {
                        dest = Self.uniqueFolder(base.appendingPathComponent(ArchiveFormat.folderName(for: archive)))
                        createdFolder = true
                    }
                }
                let n = Double(archives.count - startAt)
                let k = Double(i - startAt)
                do {
                    let r = try ArchiveEngine.extract(archive, to: dest, only: req.selectionOnly, stripPrefix: req.stripPrefix,
                                                      password: pw[archive], overwrite: overwrite,
                                                      progress: { f, c in progress((k + f) / n, c) }, cancel: cancel)
                    warnings += r.warnings
                    if subfolder && smart { dest = Self.flattenSingleItem(dest) }
                    // Uyarı ya da atlanan (zaten var olan) dosya yoksa: içerik gerçekten çıkartıldı.
                    if trashArchive && r.warnings.isEmpty && r.skipped == 0 && !fromService {
                        for v in ArchiveEngine.volumes(for: archive) { try? FileManager.default.trashItem(at: v, resultingItemURL: nil) }
                    }
                } catch {
                    throw ArchiveFailure(archive: archive, index: i, underlying: error,
                                         destination: createdFolder || (i == startAt && reuseDestination != nil) ? dest : nil)
                }
                lastDest = dest
            }
            return (lastDest, warnings)
        } completion: { [weak self] result in
            guard let self else { return }
            switch result {
            case .success(let (dest, warnings)):
                if reveal && Prefs.reveal { NSWorkspace.shared.activateFileViewerSelecting([dest]) }
                if !warnings.isEmpty {
                    self.message = Message(title: L("Bazı dosyalar hatalı olabilir"),
                                           text: warnings.prefix(20).joined(separator: "\n"))
                }
                if !self.isInArchive { self.rebuild() }
                self.notifyDone(L("Çıkartma tamamlandı"))
            case .failure(let error):
                let failure = error as? ArchiveFailure
                let underlying = failure?.underlying ?? error
                if case ArchiveError.cancelled = underlying { return }
                if let failure, self.handlePasswordError(underlying, archive: failure.archive, retry: {
                    // Yalnızca şifre isteyen arşivden devam et, aynı klasöre.
                    self.performExtract(req, subfolder: subfolder, overwrite: overwrite, reveal: reveal,
                                        startAt: failure.index, reuseDestination: failure.destination, fromService: fromService)
                }) { return }
                self.show(underlying, title: L("Çıkartma başarısız"))
            }
        }
    }

    /// Akıllı çıkartma: klasörde tek bir öğe varsa (ör. arşiv zaten "proje/" klasörü içeriyorsa)
    /// iç içe "proje/proje" oluşmasın diye öğeyi bir üst klasöre taşır.
    nonisolated static func flattenSingleItem(_ folder: URL) -> URL {
        let fm = FileManager.default
        guard let items = try? fm.contentsOfDirectory(atPath: folder.path).filter({ $0 != ".DS_Store" }),
              items.count == 1 else { return folder }
        var st = stat()
        // Tek öğe sembolik bağlantıysa (ör. etc -> /etc) dışarı taşınmaz
        guard lstat(folder.appendingPathComponent(items[0]).path, &st) == 0, (st.st_mode & S_IFMT) != S_IFLNK else { return folder }
        let parent = folder.deletingLastPathComponent()
        let tmp = parent.appendingPathComponent(".unpackfox-\(UUID().uuidString.prefix(8))")
        do {
            try fm.moveItem(at: folder, to: tmp)
            let target = uniqueFolder(parent.appendingPathComponent(items[0]))
            try fm.moveItem(at: tmp.appendingPathComponent(items[0]), to: target)
            try? fm.removeItem(at: tmp.appendingPathComponent(".DS_Store"))
            try fm.removeItem(at: tmp)   // artık boş
            return target
        } catch {
            if fm.fileExists(atPath: tmp.path) && !fm.fileExists(atPath: folder.path) { try? fm.moveItem(at: tmp, to: folder) }
            return folder
        }
    }

    /// Uygulama arka plandayken iş bitince Dock simgesi zıplar.
    private func notifyDone(_ text: String) {
        if !NSApp.isActive { NSApp.requestUserAttention(.informationalRequest) }
    }

    /// "film.part1.rar, film.part2.rar" seçilse bile arşiv bir kez çıkartılır.
    nonisolated static func uniqueVolumes(_ urls: [URL]) -> [URL] {
        var seen = Set<URL>()
        return urls.map { ArchiveEngine.firstVolume($0) }.filter { seen.insert($0).inserted }
    }

    nonisolated static func uniqueFolder(_ url: URL) -> URL {
        var candidate = url
        var i = 2
        while FileManager.default.fileExists(atPath: candidate.path) {
            candidate = url.deletingLastPathComponent().appendingPathComponent("\(url.lastPathComponent) (\(i))")
            i += 1
        }
        return candidate
    }

    // MARK: Komutlar – Test, Görüntüle, Sil, Bilgi

    func testCommand() {
        let archives: [URL]
        switch location {
        case .folder: archives = Self.uniqueVolumes(selectedItems.compactMap(\.fileURL).filter { ArchiveFormat.isArchive($0) })
        case .archive(let u, _): archives = [u]
        }
        guard !archives.isEmpty else {
            message = Message(title: L("Test Et"), text: L("Test etmek için bir arşiv seçin."))
            return
        }
        let pw = passwordSnapshot(archives)
        run(L("Arşiv test ediliyor")) { cancel, progress in
            var lines: [String] = []
            var errors = 0
            for (i, a) in archives.enumerated() {
                let n = Double(archives.count)
                let r = try ArchiveEngine.test(a, password: pw[a],
                                               progress: { f, c in progress((Double(i) + f) / n, c) }, cancel: cancel)
                errors += r.errors.count
                if r.errors.isEmpty {
                    lines.append("✓ " + L("%@: %ld dosya sorunsuz", a.lastPathComponent, r.checkedFiles))
                } else {
                    lines.append("✗ \(a.lastPathComponent):")
                    lines.append(contentsOf: r.errors.prefix(20).map { "   • " + $0 })
                }
            }
            return (errors, lines.joined(separator: "\n"))
        } completion: { [weak self] result in
            guard let self else { return }
            switch result {
            case .success(let (errors, text)):
                self.message = Message(title: errors == 0 ? L("Test edilen arşivlerde hata bulunamadı") : L("Hatalar bulundu"), text: text)
            case .failure(let error):
                if case ArchiveError.cancelled = error { return }
                if let ae = error as? ArchiveError, let a = archives.first {
                    switch ae {
                    case .passwordRequired, .wrongPassword:
                        self.askPassword(for: a, message: ae.localizedDescription) { self.testCommand() }
                        return
                    default: break
                    }
                }
                self.show(error, title: L("Test başarısız"))
            }
        }
    }

    /// Seçili dosyaları geçici klasöre çıkartıp varsayılan uygulamayla açar.
    func view(_ list: [Item]? = nil) {
        let targets = (list ?? selectedItems).filter { !$0.isDirectory }
        switch location {
        case .folder:
            for t in targets { if let u = t.fileURL { NSWorkspace.shared.open(u) } }
        case .archive(let url, _):
            guard !targets.isEmpty else { return }
            let tmp = Self.viewFolder.appendingPathComponent(UUID().uuidString)
            let ids = Set(targets.map(\.id))
            let pw = knownPassword(url)
            run(L("Açılıyor")) { cancel, progress in
                try ArchiveEngine.extract(url, to: tmp, only: ids, stripPrefix: "", password: pw,
                                          overwrite: .overwrite, progress: progress, cancel: cancel)
            } completion: { [weak self] result in
                guard let self else { return }
                switch result {
                case .success:
                    for t in targets {
                        let file = tmp.appendingPathComponent(t.id)
                        // Sembolik bağlantı açılmaz: "fatura.pdf -> /Applications/X.app" gibi hileler
                        var st = stat()
                        guard lstat(file.path, &st) == 0, (st.st_mode & S_IFMT) == S_IFREG else {
                            self.message = Message(title: L("Görüntüle"), text: L("“%@” normal bir dosya değil (ör. bağlantı); güvenlik nedeniyle açılmadı.", t.name))
                            continue
                        }
                        if Self.isExecutable(file), !self.confirmOpenExecutable(t.name) { continue }
                        NSWorkspace.shared.open(file)
                    }
                case .failure(let error):
                    if case ArchiveError.cancelled = error { return }
                    if self.handlePasswordError(error, archive: url, retry: { self.view(targets) }) { return }
                    self.show(error)
                }
            }
        }
    }

    /// "Görüntüle" ile açılan ve Finder'a sürüklenen dosyaların geçici klasörü (yalnızca UnpackFox'ya ait).
    nonisolated static var viewFolder: URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("io.github.unpackfox.UnpackFox/view", isDirectory: true)
    }

    // MARK: Sürükle-bırak

    /// Listedeki bir öğeyi Finder'a (ya da başka bir uygulamaya) sürüklemek için.
    /// Arşivdeki öğeler, bırakıldıkları anda geçici klasöre çıkartılır; karantina ve güvenlik
    /// denetimleri normal çıkartmadaki gibi uygulanır. Alıcı uygulama dosyayı kendi yerine kopyalar.
    func dragProvider(for item: Item) -> NSItemProvider? {
        guard !item.isParent else { return nil }
        switch location {
        case .folder:
            // Finder dosya adresini (public.file-url) bekler; NSURL bunu verir.
            return item.fileURL.map(Self.fileDragProvider)
        case .archive(let url, let inner):
            // WinRAR gibi: sürükleme başlarken öğe geçici klasöre çıkartılır ve Finder'a gerçek bir
            // dosya olarak verilir. (Bırakınca çıkartma sözü — file promise — SwiftUI tablosunda
            // Finder'a ulaşmıyor.) Finder dosyayı bırakılan yere taşır ya da kopyalar.
            // SwiftUI bu kapanışı tek sürüklemede birkaç kez çağırabilir: aynı öğe yeniden çıkartılmasın.
            let key = url.path + "\u{0}" + item.id
            if let cached = dragCache[key], FileManager.default.fileExists(atPath: cached.path) {
                return Self.fileDragProvider(cached)
            }
            Self.dragLog.debug("drag start")
            do {
                let file = try Self.extractForDrag(archive: url, id: item.id, name: item.name,
                                                   inner: inner, password: knownPassword(url))
                dragCache[key] = file
                Self.dragLog.debug("drag ready")
                return Self.fileDragProvider(file)
            } catch {
                Self.dragLog.error("drag failed: \(error.localizedDescription, privacy: .private)")
                if handlePasswordError(error, archive: url, retry: {}) { return nil }
                show(error)
                return nil
            }
        }
    }

    nonisolated static let dragLog = Logger(subsystem: "io.github.unpackfox.UnpackFox", category: "drag")

    /// Finder'ın dosya olarak kabul ettiği tür "public.file-url"dir; NSURL tek başına bazı yollarda
    /// yalnızca "public.url" olarak gidiyor. İkisi de verilir. Sürükleme, tablo satırı yerine dosya adı
    /// hücresinden (.onDrag) başlar: SwiftUI Table'ın satır sürüklemesi Finder'a ulaşmıyor.
    nonisolated static func fileDragProvider(_ url: URL) -> NSItemProvider {
        let provider = NSItemProvider()
        provider.suggestedName = url.lastPathComponent
        provider.registerDataRepresentation(forTypeIdentifier: UTType.fileURL.identifier, visibility: .all) { done in
            done(url.absoluteURL.dataRepresentation, nil)
            return nil
        }
        provider.registerObject(url as NSURL, visibility: .all)
        return provider
    }
    private var dragCache: [String: URL] = [:]

    nonisolated static func extractForDrag(archive: URL, id: String, name: String, inner: String,
                                           password: String?) throws -> URL {
        guard isCleanPath(id), !name.isEmpty, name != ".", name != "..", !name.contains("/") else {
            throw ArchiveError.read(L("“%@” normal bir dosya değil (ör. bağlantı); güvenlik nedeniyle açılmadı.", name))
        }
        let tmp = viewFolder.appendingPathComponent("drag-" + UUID().uuidString, isDirectory: true)
        _ = try ArchiveEngine.extract(archive, to: tmp, only: [id], stripPrefix: inner, password: password,
                                      overwrite: .overwrite, progress: { _, _ in }, cancel: CancelToken())
        let out = tmp.appendingPathComponent(name)
        // Yalnızca normal dosya ya da klasör verilir; sembolik bağlantı verilmez.
        // Verilen yol, bu sürüklemenin geçici klasörünün doğrudan içinde olmalı.
        let realTmp = (tmp.path as NSString).resolvingSymlinksInPath
        let realOut = (out.path as NSString).resolvingSymlinksInPath
        var st = stat()
        guard (realOut as NSString).deletingLastPathComponent == realTmp,
              lstat(out.path, &st) == 0,
              (st.st_mode & S_IFMT) == S_IFREG || (st.st_mode & S_IFMT) == S_IFDIR else {
            throw ArchiveError.read(L("“%@” normal bir dosya değil (ör. bağlantı); güvenlik nedeniyle açılmadı.", name))
        }
        return out
    }

    nonisolated static func isExecutable(_ url: URL) -> Bool {
        let risky: Set<String> = ["app", "command", "sh", "zsh", "bash", "csh", "ksh", "tcsh", "fish", "tool", "pkg", "mpkg",
                                  "dmg", "iso", "jar", "scpt", "scptd", "applescript", "workflow", "action", "terminal",
                                  "py", "pl", "rb", "js", "php", "lua", "dylib", "bundle", "kext", "osax", "plugin",
                                  "prefpane", "saver", "qlgenerator", "mdimporter", "webloc", "inetloc", "fileloc", "url",
                                  "mobileconfig", "shortcut", "html", "htm", "xhtml", "hta"]
        if risky.contains(url.pathExtension.lowercased()) { return true }
        if let type = UTType(filenameExtension: url.pathExtension),
           [UTType.executable, .script, .application, .bundle, .internetLocation].contains(where: { type.conforms(to: $0) }) {
            return true
        }
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir), !isDir.boolValue else { return false }
        return FileManager.default.isExecutableFile(atPath: url.path)
    }

    private func confirmOpenExecutable(_ name: String) -> Bool {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = L("“%@” çalıştırılabilir bir dosya. Açılsın mı?", name)
        alert.informativeText = L("Arşivden çıkan uygulama ve betikler bilgisayarınızda kod çalıştırabilir. Yalnızca kaynağına güveniyorsanız açın.")
        alert.addButton(withTitle: L("Vazgeç"))
        alert.addButton(withTitle: L("Aç"))
        return alert.runModal() == .alertSecondButtonReturn
    }

    func deleteCommand() {
        let sel = selectedItems
        guard !sel.isEmpty else { return }
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.addButton(withTitle: isInArchive ? L("Sil") : L("Çöpe Taşı"))
        alert.addButton(withTitle: L("Vazgeç"))
        switch location {
        case .folder:
            alert.messageText = L("%ld öğe çöp sepetine taşınsın mı?", sel.count)
            alert.informativeText = sel.prefix(8).map(\.name).joined(separator: "\n")
            guard alert.runModal() == .alertFirstButtonReturn else { return }
            for item in sel { if let u = item.fileURL { try? FileManager.default.trashItem(at: u, resultingItemURL: nil) } }
            selection = []
            rebuild()
        case .archive(let url, _):
            guard let format = ArchiveFormat.detect(url) else {
                message = Message(title: L("Salt okunur arşiv"), text: L("Bu arşiv türünden dosya silinemez."))
                return
            }
            alert.messageText = L("Seçili %ld öğe arşivden kalıcı olarak silinsin mi?", sel.count)
            alert.informativeText = sel.prefix(8).map(\.name).joined(separator: "\n")
            guard alert.runModal() == .alertFirstButtonReturn else { return }
            performDelete(Set(sel.map(\.id)), from: url, format: format)
        }
    }

    private func performDelete(_ remove: Set<String>, from url: URL, format: ArchiveFormat) {
        do {
            let pw = knownPassword(url)
            // Kayıt yoksa ya da son arşiv TAR ise (seviye "saklama") normal sıkıştırma kullanılır.
            let saved = UserDefaults.standard.object(forKey: "lastLevel") as? Int
            let level = saved.flatMap(CompressionLevel.init(rawValue:)).flatMap { $0 == .store ? nil : $0 } ?? .normal
            run(L("Arşivden siliniyor")) { cancel, progress in
                try ArchiveEngine.write(to: url, format: format, level: level, password: pw, existing: url,
                                        existingPassword: pw, remove: remove, add: [], progress: progress, cancel: cancel)
            } completion: { [weak self] result in
                if case .failure(let error) = result {
                    if case ArchiveError.cancelled = error { return }
                    if let self, self.handlePasswordError(error, archive: url, retry: {
                        self.performDelete(remove, from: url, format: format)
                    }) { return }
                    self?.show(error, title: L("Silme başarısız"))
                }
                self?.selection = []
                self?.refresh()
            }
        }
    }

    func infoCommand() {
        var target = currentArchive
        if target == nil {
            target = selectedItems.compactMap(\.fileURL).first { ArchiveFormat.isArchive($0) }
        }
        guard let url = target else {
            message = Message(title: L("Bilgi"), text: L("Bilgi görmek için bir arşiv açın ya da seçin."))
            return
        }
        let pw = knownPassword(url)
        let cached = url == currentArchive ? archiveListing : nil
        Task {
            let result: Result<ArchiveListing, Error>
            if let cached { result = .success(cached) } else {
                result = await Task.detached { Result { try ArchiveEngine.list(url, password: pw) } }.value
            }
            switch result {
            case .success(let l):
                let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize).map(Int64.init) ?? 0
                var folders = Set(l.entries.filter(\.isDirectory).map(\.path))
                for e in l.entries {
                    var p = (e.path as NSString).deletingLastPathComponent
                    while !p.isEmpty { folders.insert(p); p = (p as NSString).deletingLastPathComponent }
                }
                self.summary = ArchiveSummary(
                    url: url, formatName: l.formatName,
                    fileCount: l.entries.filter { !$0.isDirectory }.count, folderCount: folders.count,
                    totalSize: l.entries.reduce(0) { satAdd($0, $1.size) }, archiveSize: size, encrypted: l.hasEncrypted)
            case .failure(let error):
                self.show(error)
            }
        }
    }

    // MARK: Finder servisleri

    func handleService(_ req: ServiceRequest) {
        switch req.action {
        case .extractHere, .extractToFolder:
            let archives = req.urls.filter { ArchiveFormat.isArchive($0) }
            guard !archives.isEmpty else { NSSound.beep(); return }
            closeArchive(); navigate(to: .folder(archives[0].deletingLastPathComponent()))
            extract(archives: archives, subfolder: req.action == .extractToFolder, fromService: true)
        case .compress:
            // Başka bir uygulama servis üzerinden farklı klasörlerdeki dosyaları (ör. ~/.ssh) toplatamasın:
            // tüm kaynaklar aynı klasörde olmalı ve kullanıcı onaylamalı.
            let parents = Set(req.urls.map { $0.standardizedFileURL.deletingLastPathComponent().path })
            guard parents.count == 1 else {
                message = Message(title: L("Sıkıştır"), text: L("Sıkıştırılacak öğeler aynı klasörde olmalı."))
                return
            }
            let alert = NSAlert()
            alert.messageText = L("%ld öğe sıkıştırılsın mı?", req.urls.count)
            alert.informativeText = req.urls.prefix(8).map(\.lastPathComponent).joined(separator: "\n")
            alert.addButton(withTitle: L("Sıkıştır"))
            alert.addButton(withTitle: L("Vazgeç"))
            guard alert.runModal() == .alertFirstButtonReturn else { return }
            compressQuick(req.urls)
        }
    }

    /// WinRAR "Arşive ekle: <ad>.zip" gibi: soru sormadan, kaynakların yanına benzersiz adla.
    func compressQuick(_ sources: [URL]) {
        guard let first = sources.first else { return }
        let dir = first.deletingLastPathComponent()
        let base = sources.count == 1
            ? ArchiveFormat.stripExtension(first.lastPathComponent)
            : (dir.lastPathComponent.isEmpty ? L("Arşiv") : dir.lastPathComponent)
        let format = ArchiveFormat(rawValue: UserDefaults.standard.string(forKey: Prefs.lastFormat) ?? "") ?? .zip
        var dest = dir.appendingPathComponent(base).appendingPathExtension(format.fileExtension)
        var i = 2
        while FileManager.default.fileExists(atPath: dest.path) {
            dest = dir.appendingPathComponent("\(base) (\(i))").appendingPathExtension(format.fileExtension)
            i += 1
        }
        let saved = UserDefaults.standard.object(forKey: Prefs.lastLevel) as? Int
        let level = saved.flatMap(CompressionLevel.init(rawValue:)) ?? .normal
        closeArchive(); navigate(to: .folder(dir))
        performAdd(AddRequest(sources: sources, archiveURL: dest, format: format, intoExisting: false, innerFolder: ""),
                   level: format == .tar ? .store : level, password: nil, excludeJunk: Prefs.excludeJunk, trashSources: false)
    }

    // MARK: Sürükle-bırak

    func handleDrop(_ urls: [URL]) {
        // UnpackFox'nun kendi listesinden sürüklenip yine UnpackFox'ya bırakılanları yok say
        let own = Self.viewFolder.resolvingSymlinksInPath().path + "/"
        let urls = urls.filter { !$0.resolvingSymlinksInPath().path.hasPrefix(own) }
        guard !urls.isEmpty else { return }
        if isInArchive || urls.contains(where: { !ArchiveFormat.isArchive($0) }) || urls.count > 1 {
            beginAdd(sources: urls)
        } else {
            openArchive(urls[0])
        }
    }
}

// MARK: - Biçimlendirme

enum Fmt {
    static let byteFormatter: ByteCountFormatter = {
        let f = ByteCountFormatter()
        f.countStyle = .file
        return f
    }()

    static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .short
        f.timeStyle = .short
        return f
    }()

    static func bytes(_ n: Int64) -> String { byteFormatter.string(fromByteCount: n) }

    static func date(_ d: Date?) -> String { d.map { dateFormatter.string(from: $0) } ?? "" }

    private static var kindCache: [String: String] = [:]
    static func kind(forName name: String) -> String {
        let ext = (name as NSString).pathExtension.lowercased()
        if ext.isEmpty { return L("Dosya") }
        if let k = kindCache[ext] { return k }
        let k = UTType(filenameExtension: ext)?.localizedDescription ?? L("%@ dosyası", ext.uppercased())
        kindCache[ext] = k
        return k
    }

    private static var iconCache: [String: NSImage] = [:]
    private static var pathIconCache: [String: NSImage] = [:]
    static func icon(for item: Item) -> NSImage {
        if let u = item.fileURL {
            if let i = pathIconCache[u.path] { return i }
            if pathIconCache.count > 3000 { pathIconCache.removeAll() }
            let i = NSWorkspace.shared.icon(forFile: u.path)
            pathIconCache[u.path] = i
            return i
        }
        let key = item.isDirectory ? "/dir" : (item.name as NSString).pathExtension.lowercased()
        if let i = iconCache[key] { return i }
        let type: UTType = item.isDirectory ? .folder : (UTType(filenameExtension: key) ?? .data)
        let icon = NSWorkspace.shared.icon(for: type)
        iconCache[key] = icon
        return icon
    }
}
