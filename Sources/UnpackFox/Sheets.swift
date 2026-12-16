import AppKit
import SwiftUI

// MARK: - Arşiv adı ve parametreleri (Ekle)

struct AddSheet: View {
    @ObservedObject var model: BrowserModel
    @State var request: AddRequest
    @State private var name = ""
    @State private var level: CompressionLevel = CompressionLevel(rawValue: UserDefaults.standard.object(forKey: "lastLevel") as? Int ?? 6) ?? .normal
    @State private var usePassword = false
    @State private var password = ""
    @State private var password2 = ""
    @State private var excludeJunk = Prefs.excludeJunk
    @State private var trashSources = false
    @State private var splitSize: Int64 = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label(request.intoExisting ? L("Arşive ekle") : L("Arşiv adı ve parametreleri"), systemImage: "archivebox.fill")
                .font(.headline)

            GroupBox(L("Arşiv adı")) {
                HStack {
                    TextField(L("Arşiv adı"), text: $name).disabled(request.intoExisting)
                    Button(L("Gözat…")) { browse() }.disabled(request.intoExisting)
                }.padding(4)
            }

            HStack(alignment: .top, spacing: 14) {
                GroupBox(L("Arşiv biçimi")) {
                    Picker("", selection: $request.format) {
                        ForEach(ArchiveFormat.allCases) { Text($0.displayName).tag($0) }
                    }
                    .pickerStyle(.radioGroup)
                    .labelsHidden()
                    .disabled(request.intoExisting)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(4)
                }
                .frame(width: 150)

                VStack(alignment: .leading, spacing: 10) {
                    GroupBox(L("Sıkıştırma yöntemi")) {
                        Picker("", selection: $level) {
                            ForEach(CompressionLevel.allCases) { Text($0.displayName).tag($0) }
                        }
                        .labelsHidden()
                        .disabled(!request.format.supportsLevel)
                        .padding(4)
                    }
                    GroupBox(L("Parçalara böl")) {
                        SplitSizePicker(size: $splitSize)
                            .disabled(request.intoExisting)
                            .padding(4)
                    }
                    GroupBox(L("Arşivleme seçenekleri")) {
                        VStack(alignment: .leading, spacing: 6) {
                            Toggle(L("Arşivledikten sonra dosyaları çöpe taşı"), isOn: $trashSources)
                                .disabled(request.intoExisting && false)
                            Toggle(L("macOS'a özel gizli dosyaları hariç tut (.DS_Store, ._*)"), isOn: $excludeJunk)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(4)
                    }
                }
            }

            GroupBox(L("Şifre")) {
                VStack(alignment: .leading, spacing: 6) {
                    Toggle(L("Şifre belirle (ZIP, AES-256)"), isOn: $usePassword)
                        .disabled(!request.format.supportsPassword)
                    if usePassword && request.format.supportsPassword {
                        SecureField(L("Şifre"), text: $password)
                        SecureField(L("Şifre (tekrar)"), text: $password2)
                        if !password2.isEmpty && password != password2 {
                            Text(L("Şifreler eşleşmiyor")).font(.caption).foregroundStyle(.red)
                        }
                    }
                    if !request.format.supportsPassword {
                        Text(L("Şifreleme yalnızca ZIP biçiminde destekleniyor.")).font(.caption).foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(4)
            }

            Text(L("%ld öğe eklenecek: ", request.sources.count) + request.sources.prefix(3).map(\.lastPathComponent).joined(separator: ", ") + (request.sources.count > 3 ? "…" : ""))
                .font(.caption).foregroundStyle(.secondary).lineLimit(1)

            HStack {
                Spacer()
                Button(L("İptal")) { model.addRequest = nil }.keyboardShortcut(.cancelAction)
                Button(L("Tamam")) { confirm() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(name.isEmpty || (usePassword && request.format.supportsPassword && (password.isEmpty || password != password2)))
            }
        }
        .padding(20)
        .frame(width: 520)
        .onAppear { name = request.archiveURL.path }
        .onChange(of: request.format) { _, newFormat in
            // Uzantıyı seçilen biçime göre güncelle
            let url = URL(fileURLWithPath: name)
            let base = ArchiveFormat.stripExtension(url.lastPathComponent)
            name = url.deletingLastPathComponent().appendingPathComponent(base).path + "." + newFormat.fileExtension
        }
    }

    private func browse() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = URL(fileURLWithPath: name).lastPathComponent
        panel.directoryURL = URL(fileURLWithPath: name).deletingLastPathComponent()
        if panel.runModal() == .OK, let url = panel.url { name = url.path }
    }

    private func confirm() {
        var req = request
        var url = URL(fileURLWithPath: (name as NSString).expandingTildeInPath)
        if !request.intoExisting && ArchiveFormat.detect(url) != req.format {
            url = url.appendingPathExtension(req.format.fileExtension)
        }
        req.archiveURL = url
        req.splitSize = splitSize
        model.performAdd(req, level: request.format.supportsLevel ? level : .store,
                         password: usePassword && req.format.supportsPassword ? password : nil,
                         excludeJunk: excludeJunk, trashSources: trashSources)
    }
}

// MARK: - Çıkartma yolu ve seçenekleri

struct ExtractSheet: View {
    @ObservedObject var model: BrowserModel
    let request: ExtractRequest
    @State private var path = ""
    @AppStorage("extractIntoNamedFolder") private var subfolder = true
    @State private var overwrite: OverwriteMode = .skip
    @State private var reveal = Prefs.reveal
    @State private var onlySelected = true

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label(L("Çıkartma yolu ve seçenekleri"), systemImage: "arrow.up.doc.on.clipboard").font(.headline)

            GroupBox(L("Hedef klasör")) {
                HStack {
                    TextField(L("Hedef"), text: $path)
                    Button(L("Gözat…")) {
                        let panel = NSOpenPanel()
                        panel.canChooseFiles = false
                        panel.canChooseDirectories = true
                        panel.canCreateDirectories = true
                        panel.directoryURL = URL(fileURLWithPath: path)
                        panel.prompt = L("Seç")
                        if panel.runModal() == .OK, let u = panel.url { path = u.path }
                    }
                }.padding(4)
            }

            HStack(alignment: .top, spacing: 14) {
                GroupBox(L("Üzerine yazma")) {
                    Picker("", selection: $overwrite) {
                        ForEach(OverwriteMode.allCases) { Text($0.displayName).tag($0) }
                    }
                    .pickerStyle(.radioGroup).labelsHidden()
                    .frame(maxWidth: .infinity, alignment: .leading).padding(4)
                }
                GroupBox(L("Seçenekler")) {
                    VStack(alignment: .leading, spacing: 6) {
                        Toggle(L("Arşiv adıyla klasör oluştur ve içine çıkart"), isOn: $subfolder)
                        Toggle(L("Bitince Finder'da göster"), isOn: $reveal)
                        if request.selectionOnly != nil {
                            Toggle(L("Yalnızca seçili dosyalar"), isOn: $onlySelected)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading).padding(4)
                }
            }

            Text(request.archives.count == 1 ? request.archives[0].lastPathComponent : L("%ld arşiv", request.archives.count))
                .font(.caption).foregroundStyle(.secondary)

            HStack {
                Spacer()
                Button(L("İptal")) { model.extractRequest = nil }.keyboardShortcut(.cancelAction)
                Button(L("Çıkart")) {
                    var req = request
                    req.destination = URL(fileURLWithPath: (path as NSString).expandingTildeInPath)
                    if !onlySelected { req.selectionOnly = nil; req.stripPrefix = "" }
                    model.performExtract(req, subfolder: subfolder, overwrite: overwrite, reveal: reveal)
                }
                .keyboardShortcut(.defaultAction)
                .disabled(path.isEmpty)
            }
        }
        .padding(20)
        .frame(width: 520)
        .onAppear {
            // Varsayılan hedef Masaüstü; "Gözat…" ile değiştirilebilir
            path = Prefs.defaultExtractDestination(for: request.archives.first).path
        }
    }
}

// MARK: - Şifre

struct PasswordSheet: View {
    let request: PasswordRequest
    let dismiss: () -> Void
    @State private var password = ""
    @AppStorage(Prefs.rememberPasswords) private var remember = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(L("Şifre gerekli"), systemImage: "lock.fill").font(.headline)
            Text(request.url.lastPathComponent).font(.callout).foregroundStyle(.secondary)
            Text(request.message)
            SecureField(L("Şifre"), text: $password)
                .onSubmit(submit)
            Toggle(L("Bu arşivin şifresini Anahtar Zinciri'ne kaydet"), isOn: $remember)
                .help(L("UnpackFox bu arşivi bir daha açtığınızda şifreyi sormaz. Şifre macOS Anahtar Zinciri'nde güvenle saklanır."))
            HStack {
                Spacer()
                Button(L("İptal"), action: dismiss).keyboardShortcut(.cancelAction)
                Button(L("Tamam"), action: submit).keyboardShortcut(.defaultAction).disabled(password.isEmpty)
            }
        }
        .padding(20)
        .frame(width: 380)
    }

    private func submit() {
        guard !password.isEmpty else { return }
        let pw = password, save = remember
        dismiss()
        DispatchQueue.main.async { request.onSubmit(pw, save) }
    }
}

// MARK: - İlerleme

struct ProgressSheet: View {
    let operation: Operation

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(operation.title).font(.headline)
            Text(operation.current)
                .font(.caption).foregroundStyle(.secondary)
                .lineLimit(1).truncationMode(.middle)
            ProgressView(value: operation.fraction)
            HStack {
                Text("\(Int(operation.fraction * 100))%").monospacedDigit().font(.caption)
                Spacer()
                Button(L("İptal")) { operation.cancel.cancel() }.keyboardShortcut(.cancelAction)
            }
        }
        .padding(20)
        .frame(width: 420)
    }
}

// MARK: - Bilgi

struct InfoSheet: View {
    let summary: ArchiveSummary
    let dismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Image(nsImage: NSWorkspace.shared.icon(forFile: summary.url.path)).resizable().frame(width: 40, height: 40)
                VStack(alignment: .leading) {
                    Text(summary.url.lastPathComponent).font(.headline)
                    Text(summary.url.deletingLastPathComponent().path).font(.caption).foregroundStyle(.secondary)
                }
            }
            Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 6) {
                row(L("Biçim"), summary.formatName)
                row(L("Dosyalar"), "\(summary.fileCount)")
                row(L("Klasörler"), "\(summary.folderCount)")
                row(L("Toplam boyut"), Fmt.bytes(summary.totalSize))
                row(L("Arşiv boyutu"), Fmt.bytes(summary.archiveSize))
                row(L("Oran"), summary.totalSize > 0 ? "\(Int(Double(summary.archiveSize) / Double(summary.totalSize) * 100))%" : "—")
                row(L("Şifreli"), summary.encrypted ? L("Evet") : L("Hayır"))
                row(L("Düzenlenebilir"), ArchiveFormat.detect(summary.url) != nil ? L("Evet") : L("Hayır (salt okunur)"))
            }
            HStack { Spacer(); Button(L("Tamam"), action: dismiss).keyboardShortcut(.defaultAction) }
        }
        .padding(20)
        .frame(width: 400)
    }

    @ViewBuilder private func row(_ k: String, _ v: String) -> some View {
        GridRow {
            Text(k).foregroundStyle(.secondary)
            Text(v).textSelection(.enabled)
        }
    }
}


/// Arşivi parçalara bölme boyutu seçimi (WinRAR'daki "Birimlere böl").
struct SplitSizePicker: View {
    @Binding var size: Int64

    static let presets: [(String, Int64)] = [
        ("100 MB", 100_000_000), ("700 MB (CD)", 700 * 1_048_576), ("1 GB", 1_000_000_000),
        ("4 GB (FAT32)", 4_294_967_295), ("4,7 GB (DVD)", 4_700_000_000),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Picker("", selection: $size) {
                Text(L("Bölme")).tag(Int64(0))
                ForEach(Self.presets, id: \.1) { Text($0.0).tag($0.1) }
            }
            .labelsHidden()
            if size > 0 {
                Text(L("Parçalar: ad.uzantı.001, .002… — 7-Zip, WinRAR ve UnpackFox ile açılır."))
                    .font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
