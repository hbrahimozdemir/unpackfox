import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// Yeni başlayanlar için adım adım arşiv işlemleri (WinRAR'daki "Sihirbaz" gibi).
struct WizardSheet: View {
    @ObservedObject var model: BrowserModel

    enum Task: String, CaseIterable, Identifiable {
        case extract, create, addToExisting
        var id: String { rawValue }
        var title: String {
            switch self {
            case .extract: return L("Bir arşivi çıkart")
            case .create: return L("Yeni bir arşiv oluştur")
            case .addToExisting: return L("Var olan bir arşive dosya ekle")
            }
        }
        var detail: String {
            switch self {
            case .extract: return L("RAR, ZIP, 7Z ve diğer arşivlerin içindeki dosyaları bir klasöre çıkartır.")
            case .create: return L("Seçtiğiniz dosya ve klasörleri sıkıştırarak yeni bir arşiv oluşturur.")
            case .addToExisting: return L("ZIP, 7Z veya TAR arşivine yeni dosyalar ekler.")
            }
        }
        var symbol: String {
            switch self {
            case .extract: return "arrow.up.doc.on.clipboard"
            case .create: return "archivebox.fill"
            case .addToExisting: return "plus.rectangle.on.folder.fill"
            }
        }
    }

    @State private var step = 0
    @State private var task: Task = .extract
    @State private var archive: URL?
    @State private var files: [URL] = []
    @State private var destination: URL?
    @State private var archiveName = ""
    @State private var format: ArchiveFormat = .zip
    @State private var level: CompressionLevel = .normal
    @State private var splitSize: Int64 = 0
    @State private var usePassword = false
    @State private var password = ""
    @State private var password2 = ""
    @AppStorage("extractIntoNamedFolder") private var subfolder = true
    @State private var reveal = Prefs.reveal

    private let lastStep = 2

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Divider()
            Group {
                switch step {
                case 0: chooseTask
                case 1: secondStep
                default: thirdStep
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .padding(20)
            Divider()
            footer
        }
        .frame(width: 560, height: 430)
        .onAppear(perform: prefill)
    }

    // MARK: Parçalar

    private var header: some View {
        HStack(spacing: 12) {
            Image(systemName: "wand.and.stars")
                .font(.system(size: 28)).symbolRenderingMode(.hierarchical).foregroundStyle(.pink.gradient)
            VStack(alignment: .leading, spacing: 2) {
                Text(L("Sihirbaz")).font(.title3.bold())
                Text(stepTitle).font(.callout).foregroundStyle(.secondary)
            }
            Spacer()
            HStack(spacing: 6) {
                ForEach(0...lastStep, id: \.self) { i in
                    Circle().fill(i <= step ? Color.accentColor : Color.secondary.opacity(0.3)).frame(width: 8, height: 8)
                }
            }
        }
        .padding(16)
    }

    private var stepTitle: String {
        switch step {
        case 0: return L("Adım %ld / %ld: Ne yapmak istiyorsunuz?", 1, lastStep + 1)
        case 1:
            switch task {
            case .extract, .addToExisting: return L("Adım %ld / %ld: Arşivi seçin", 2, lastStep + 1)
            case .create: return L("Adım %ld / %ld: Dosyaları seçin", 2, lastStep + 1)
            }
        default:
            switch task {
            case .extract: return L("Adım %ld / %ld: Nereye çıkartılsın?", 3, lastStep + 1)
            case .create: return L("Adım %ld / %ld: Arşiv adı ve ayarlar", 3, lastStep + 1)
            case .addToExisting: return L("Adım %ld / %ld: Eklenecek dosyaları seçin", 3, lastStep + 1)
            }
        }
    }

    private var chooseTask: some View {
        VStack(spacing: 10) {
            ForEach(Task.allCases) { t in
                Button { task = t } label: {
                    HStack(spacing: 14) {
                        Image(systemName: t.symbol)
                            .font(.system(size: 24)).symbolRenderingMode(.hierarchical)
                            .foregroundStyle(Color.accentColor).frame(width: 36)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(t.title).font(.headline)
                            Text(t.detail).font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.leading)
                        }
                        Spacer()
                        Image(systemName: task == t ? "largecircle.fill.circle" : "circle")
                            .foregroundStyle(task == t ? Color.accentColor : .secondary)
                    }
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 8).fill(task == t ? Color.accentColor.opacity(0.1) : Color.secondary.opacity(0.06)))
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(task == t ? Color.accentColor.opacity(0.5) : .clear))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    @ViewBuilder private var secondStep: some View {
        switch task {
        case .extract, .addToExisting:
            VStack(alignment: .leading, spacing: 12) {
                Text(task == .extract ? L("Çıkartmak istediğiniz arşiv dosyasını seçin.")
                                      : L("Dosya eklemek istediğiniz arşivi seçin (ZIP, 7Z, TAR)."))
                fileRow(archive, placeholder: L("Arşiv seçilmedi")) { pickArchive() }
                    .onDrop(of: [.fileURL], isTargeted: nil) { providers in
                        loadURLs(providers) { urls in
                            if let a = urls.first(where: { ArchiveFormat.isArchive($0) }) { archiveChosen(ArchiveEngine.firstVolume(a)) }
                        }
                        return true
                    }
                Text(L("İpucu: arşiv dosyasını bu kutunun üzerine sürükleyip bırakabilirsiniz."))
                    .font(.caption).foregroundStyle(.secondary)
                if task == .addToExisting, let archive, ArchiveFormat.detect(archive) == nil {
                    Label(L("Bu arşiv türüne dosya eklenemez. RAR arşivleri yalnızca açılabilir."), systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange).font(.callout)
                }
            }
        case .create:
            fileList(L("Arşive koymak istediğiniz dosya ve klasörleri ekleyin."))
        }
    }

    @ViewBuilder private var thirdStep: some View {
        switch task {
        case .extract:
            VStack(alignment: .leading, spacing: 12) {
                Text(L("Dosyaların çıkartılacağı yer (varsayılan: Masaüstü). Değiştirmek için “Gözat…” deyin."))
                fileRow(destination, placeholder: L("Klasör seçilmedi")) { pickFolder { destination = $0 } }
                Toggle(L("Arşiv adıyla klasör oluştur ve içine çıkart"), isOn: $subfolder)
                Toggle(L("Bitince Finder'da göster"), isOn: $reveal)
                if let preview = extractPreview {
                    Label(preview, systemImage: "arrow.down.to.line")
                        .font(.callout).foregroundStyle(.secondary).lineLimit(2).truncationMode(.middle)
                        .padding(.top, 4)
                }
            }
        case .addToExisting:
            fileList(L("Arşive eklenecek dosya ve klasörleri seçin."))
        case .create:
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(L("Arşiv adı")).frame(width: 110, alignment: .leading)
                    TextField(L("Arşiv adı"), text: $archiveName)
                    Text("." + format.fileExtension).foregroundStyle(.secondary)
                }
                HStack {
                    Text(L("Konum")).frame(width: 110, alignment: .leading)
                    fileRow(destination, placeholder: L("Klasör seçilmedi")) { pickFolder { destination = $0 } }
                }
                HStack {
                    Text(L("Biçim")).frame(width: 110, alignment: .leading)
                    Picker("", selection: $format) {
                        ForEach(ArchiveFormat.allCases) { Text($0.displayName).tag($0) }
                    }
                    .pickerStyle(.segmented).labelsHidden()
                }
                HStack {
                    Text(L("Sıkıştırma")).frame(width: 110, alignment: .leading)
                    Picker("", selection: $level) {
                        ForEach(CompressionLevel.allCases) { Text($0.displayName).tag($0) }
                    }
                    .labelsHidden().disabled(!format.supportsLevel)
                }
                HStack(alignment: .top) {
                    Text(L("Parçalara böl")).frame(width: 110, alignment: .leading)
                    SplitSizePicker(size: $splitSize)
                }
                Text(formatHint).font(.caption).foregroundStyle(.secondary)
                if format.supportsPassword {
                    Toggle(L("Şifre belirle (ZIP, AES-256)"), isOn: $usePassword)
                    if usePassword {
                        HStack {
                            SecureField(L("Şifre"), text: $password)
                            SecureField(L("Şifre (tekrar)"), text: $password2)
                        }
                    }
                }
            }
        }
    }

    /// "Dosyalar şuraya çıkartılacak: ~/Desktop/ornek"
    private var extractPreview: String? {
        guard let archive, let destination else { return nil }
        var target = destination
        if subfolder { target = BrowserModel.uniqueFolder(destination.appendingPathComponent(ArchiveFormat.folderName(for: archive))) }
        let path = (target.path as NSString).abbreviatingWithTildeInPath
        return L("Dosyalar şuraya çıkartılacak: %@", path)
    }

    private var formatHint: String {
        switch format {
        case .zip: return L("ZIP: her bilgisayarda açılır, en geniş uyumluluk.")
        case .sevenZip: return L("7Z: en iyi sıkıştırma oranı; açmak için 7-Zip uyumlu bir program gerekir.")
        default: return L("TAR tabanlı biçimler: macOS ve Linux'ta yaygın.")
        }
    }

    private var footer: some View {
        HStack {
            Button(L("İptal")) { model.showWizard = false }.keyboardShortcut(.cancelAction)
            Spacer()
            Button(L("‹ Geri")) { step -= 1 }.disabled(step == 0)
            if step < lastStep {
                Button(L("İleri ›")) { step += 1 }
                    .keyboardShortcut(.defaultAction)
                    .disabled(!canAdvance)
            } else {
                Button(task == .extract ? L("Çıkart") : L("Bitir")) { finish() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(!canFinish)
            }
        }
        .padding(16)
    }

    private func fileRow(_ url: URL?, placeholder: String, choose: @escaping () -> Void) -> some View {
        HStack(spacing: 8) {
            if let url {
                Image(nsImage: NSWorkspace.shared.icon(forFile: url.path)).resizable().frame(width: 20, height: 20)
                Text((url.path as NSString).abbreviatingWithTildeInPath).lineLimit(1).truncationMode(.middle)
            } else {
                Text(placeholder).foregroundStyle(.secondary)
            }
            Spacer()
            Button(L("Gözat…"), action: choose)
        }
        .padding(8)
        .background(RoundedRectangle(cornerRadius: 6).fill(Color(nsColor: .textBackgroundColor)))
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.secondary.opacity(0.25)))
    }

    private func fileList(_ prompt: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(prompt)
            List {
                ForEach(files, id: \.self) { url in
                    HStack {
                        Image(nsImage: NSWorkspace.shared.icon(forFile: url.path)).resizable().frame(width: 16, height: 16)
                        Text(url.lastPathComponent)
                        Spacer()
                        Button { files.removeAll { $0 == url } } label: { Image(systemName: "minus.circle.fill") }
                            .buttonStyle(.plain).foregroundStyle(.secondary)
                    }
                }
            }
            .frame(minHeight: 150)
            .overlay {
                if files.isEmpty {
                    Text(L("Dosyaları buraya sürükleyin ya da “Dosya Ekle…” düğmesini kullanın"))
                        .foregroundStyle(.secondary).font(.callout).multilineTextAlignment(.center).padding()
                }
            }
            .onDrop(of: [.fileURL], isTargeted: nil) { providers in
                loadURLs(providers) { urls in files.append(contentsOf: urls.filter { !files.contains($0) }) }
                return true
            }
            Button(L("Dosya Ekle…")) { pickFiles() }
        }
    }

    // MARK: Mantık

    private var canAdvance: Bool {
        switch step {
        case 0: return true
        case 1:
            switch task {
            case .extract: return archive != nil
            case .addToExisting: return archive.map { ArchiveFormat.detect($0) != nil } ?? false
            case .create: return !files.isEmpty
            }
        default: return false
        }
    }

    private var canFinish: Bool {
        switch task {
        case .extract: return archive != nil && destination != nil
        case .addToExisting: return archive != nil && !files.isEmpty
        case .create:
            let pwOK = !(usePassword && format.supportsPassword) || (!password.isEmpty && password == password2)
            return !files.isEmpty && destination != nil && !archiveName.trimmingCharacters(in: .whitespaces).isEmpty && pwOK
        }
    }

    private func prefill() {
        // Hedef her zaman Masaüstü ile başlar; kullanıcı "Gözat…" ile değiştirebilir.
        destination = Prefs.desktop
        // Ana pencerede açık ya da seçili arşiv varsa onunla başla
        let selected = model.selectedItems.compactMap(\.fileURL)
        if let current = model.currentArchive {
            archive = current
        } else if let a = selected.first(where: { ArchiveFormat.isArchive($0) }) {
            archive = ArchiveEngine.firstVolume(a)
        } else if !selected.isEmpty {
            task = .create
            files = selected
            archiveName = selected.count == 1 ? ArchiveFormat.stripExtension(selected[0].lastPathComponent)
                                              : selected[0].deletingLastPathComponent().lastPathComponent
        }
        if let raw = UserDefaults.standard.string(forKey: "lastFormat"), let f = ArchiveFormat(rawValue: raw) { format = f }
        // Arşiv zaten belliyse doğrudan "Nereye çıkartılsın?" adımı: Masaüstü seçili, tek tık yeter
        if task == .extract, archive != nil {
            destination = Prefs.defaultExtractDestination(for: archive)
            step = lastStep
        }
    }

    private func archiveChosen(_ url: URL) {
        archive = url
        if task == .extract {
            destination = Prefs.defaultExtractDestination(for: url)
            step = lastStep
        }
    }

    private func pickArchive() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.message = L("Açılacak arşivi seçin")
        if panel.runModal() == .OK, let url = panel.url { archiveChosen(ArchiveEngine.firstVolume(url)) }
    }

    private func pickFiles() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = true
        panel.allowsMultipleSelection = true
        panel.prompt = L("Ekle")
        if panel.runModal() == .OK {
            files.append(contentsOf: panel.urls.filter { !files.contains($0) })
            if archiveName.isEmpty, let first = files.first {
                archiveName = files.count == 1 ? ArchiveFormat.stripExtension(first.lastPathComponent)
                                               : first.deletingLastPathComponent().lastPathComponent
            }
        }
    }

    private func pickFolder(_ done: @escaping (URL) -> Void) {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.prompt = L("Seç")
        if panel.runModal() == .OK, let url = panel.url { done(url) }
    }

    private func finish() {
        model.showWizard = false
        switch task {
        case .extract:
            guard let archive, let destination else { return }
            model.performExtract(ExtractRequest(archives: [archive], destination: destination, selectionOnly: nil, stripPrefix: ""),
                                 subfolder: subfolder, overwrite: .skip, reveal: reveal)
        case .addToExisting:
            guard let archive, let fmt = ArchiveFormat.detect(archive) else { return }
            model.performAdd(AddRequest(sources: files, archiveURL: archive, format: fmt, intoExisting: true, innerFolder: ""),
                             level: .normal, password: nil, excludeJunk: true, trashSources: false)
        case .create:
            guard let destination else { return }
            if archiveName.isEmpty, let first = files.first { archiveName = first.lastPathComponent }
            let url = destination.appendingPathComponent(archiveName.trimmingCharacters(in: .whitespaces))
                .appendingPathExtension(format.fileExtension)
            model.performAdd(AddRequest(sources: files, archiveURL: url, format: format, intoExisting: false, innerFolder: "",
                                        splitSize: splitSize),
                             level: format.supportsLevel ? level : .store,
                             password: usePassword && format.supportsPassword ? password : nil,
                             excludeJunk: true, trashSources: false)
        }
    }
}
