import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct MainView: View {
    @StateObject private var model: BrowserModel
    @EnvironmentObject private var router: OpenRouter

    /// `model` yalnızca önizleme/ekran görüntüsü üretimi içindir; uygulama kendi modelini oluşturur.
    init(model: BrowserModel? = nil) {
        _model = StateObject(wrappedValue: model ?? BrowserModel())
    }
    @AppStorage(AppLanguage.defaultsKey) private var language = ""
    @AppStorage(LegacyEncoding.defaultsKey) private var zipEncoding = ""

    var body: some View {
        VStack(spacing: 0) {
            CommandStrip(model: model)
            Divider()
            AddressBar(model: model)
            Divider()
            FileTable(model: model)
            Divider()
            StatusBar(model: model)
        }
        .frame(minWidth: 840, minHeight: 440)
        .navigationTitle(model.title)
        .focusedSceneObject(model)
        .onDrop(of: [.fileURL], isTargeted: nil) { providers in
            loadURLs(providers) { model.handleDrop($0) }
            return true
        }
        .onReceive(router.$pending) { urls in
            guard !urls.isEmpty else { return }
            router.pending = []
            model.open(urls: urls)
        }
        .sheet(item: $model.addRequest) { req in AddSheet(model: model, request: req) }
        .sheet(item: $model.extractRequest) { req in ExtractSheet(model: model, request: req) }
        .sheet(item: $model.passwordRequest) { req in PasswordSheet(request: req) { model.passwordRequest = nil } }
        .sheet(item: Binding(get: { model.operation }, set: { _ in })) { op in ProgressSheet(operation: op) }
        .sheet(item: Binding(get: { model.summary.map { SummaryBox(summary: $0) } }, set: { _ in model.summary = nil })) { box in
            InfoSheet(summary: box.summary) { model.summary = nil }
        }
        .sheet(isPresented: $model.showWizard) { WizardSheet(model: model) }
        .alert(item: $model.message) { msg in
            Alert(title: Text(msg.title), message: Text(msg.text), dismissButton: .default(Text(L("Tamam"))))
        }
        .appLanguage()
        .onChange(of: language) { model.refresh() }
        .onChange(of: zipEncoding) { model.refresh() }
        .onReceive(router.$service) { req in
            guard let req else { return }
            router.service = nil
            model.handleService(req)
        }
    }
}

struct SummaryBox: Identifiable {
    let summary: ArchiveSummary
    var id: URL { summary.url }
}

func loadURLs(_ providers: [NSItemProvider], completion: @escaping ([URL]) -> Void) {
    let group = DispatchGroup()
    var urls: [URL] = []
    let lock = NSLock()
    for p in providers {
        group.enter()
        _ = p.loadObject(ofClass: URL.self) { url, _ in
            if let url { lock.lock(); urls.append(url); lock.unlock() }
            group.leave()
        }
    }
    group.notify(queue: .main) { completion(urls) }
}

// MARK: - Arşiv komutları

struct CommandStrip: View {
    @ObservedObject var model: BrowserModel
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        // İki yan grup eşit genişlik alır: Sihirbaz pencere ne kadar geniş olursa olsun tam ortada kalır.
        HStack(spacing: 0) {
            HStack(spacing: 4) {
                StripButton(title: L("Arşiv Aç…"), symbol: "folder.fill", tint: .purple,
                            help: L("Açılacak arşivi seçin")) { openArchivePanel(model) }
                Group {
                    StripButton(title: L("Buraya Çıkart"), symbol: "arrow.down.to.line", tint: .green,
                                help: L("Buraya Çıkart") + " (⌥⌘X)") { model.extractHere() }
                    StripButton(title: L("Klasöre Çıkart"), symbol: "folder.fill.badge.plus", tint: .blue,
                                help: L("Arşivin yanında, arşiv adıyla bir klasöre çıkart (⇧⌥⌘X)")) { model.extractToNamedFolder() }
                    StripButton(title: L("Hedef klasör") + "…", symbol: "folder.badge.gearshape", tint: .blue,
                                help: L("Çıkartma yolu ve seçenekleri (⌥⌘E)")) { model.extractCommand() }
                }
                .disabled(!model.canExtract)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            WizardButton { model.showWizard = true }
                .padding(.horizontal, 10)

            HStack(spacing: 4) {
                StripButton(title: L("Ekle"), symbol: "archivebox.fill", tint: .purple,
                            help: L("Seçili dosyaları arşive ekle (⌥⌘A)")) { model.addCommand() }
                StripButton(title: L("Görüntüle"), symbol: "eye.fill", tint: .secondary,
                            help: L("Seçili dosyayı aç")) { model.view() }
                StripButton(title: L("Test Et"), symbol: "checkmark.seal", tint: .secondary,
                            help: L("Arşivdeki dosyaları hatalara karşı test et (⌥⌘K)")) { model.testCommand() }
                    .disabled(!model.canExtract)
                Menu {
                    Button(L("Bilgi"), systemImage: "info.circle") { model.infoCommand() }
                        .help(L("Arşiv bilgileri (⌘I)"))
                    Button(L("Ayarlar"), systemImage: "gearshape") { openSettings() }
                        .help(L("Dil ve varsayılan ayarlar (⌘,)"))
                    Divider()
                    Button(L("Sil"), systemImage: "trash", role: .destructive) { model.deleteCommand() }
                        .help(L("Seçili öğeleri sil"))
                        .disabled(model.selectedItems.isEmpty)
                } label: {
                    Label(L("Komutlar"), systemImage: "ellipsis.circle")
                        .labelStyle(.iconOnly)
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
                .help(L("Komutlar"))
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 4)
        .background(Color(nsColor: .windowBackgroundColor))
    }
}

/// Şeridin ortasındaki büyük, renkli Sihirbaz düğmesi.
/// Asa tutan tilki (Resources/WizardFox.png); yoksa sihirli değnek sembolü.
struct WizardIcon: View {
    let size: CGFloat
    static let image: NSImage? = {
        if let dir = AppLanguage.resourcesDirectory,
           let img = NSImage(contentsOf: dir.appendingPathComponent("WizardFox.png")) { return img }
        return Bundle.main.url(forResource: "WizardFox", withExtension: "png").flatMap(NSImage.init(contentsOf:))
    }()
    var body: some View {
        if let img = Self.image {
            Image(nsImage: img).resizable().interpolation(.high).scaledToFit()
                .frame(width: size, height: size)
                .shadow(color: .black.opacity(0.25), radius: 1.5, y: 1)
        } else {
            Image(systemName: "wand.and.stars").font(.system(size: size * 0.8, weight: .semibold))
        }
    }
}

struct WizardButton: View {
    let action: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            VStack(spacing: 3) {
                WizardIcon(size: 36)
                Text(L("Sihirbaz"))
                    .font(.system(size: 12, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .foregroundStyle(.white)
            .frame(width: 112, height: 58)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(LinearGradient(colors: [Color(red: 0.93, green: 0.36, blue: 0.70), Color(red: 0.45, green: 0.25, blue: 0.85)],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
                    .shadow(color: .purple.opacity(hover ? 0.5 : 0.25), radius: hover ? 8 : 4, y: 2)
            )
            .scaleEffect(hover ? 1.04 : 1)
            .animation(.easeOut(duration: 0.12), value: hover)
        }
        .buttonStyle(.plain)
        .onHover { hover = $0 }
        .help(L("Adım adım arşiv oluşturma ve çıkartma (⌥⌘Z)"))
    }
}

struct StripButton: View {
    @Environment(\.isEnabled) private var isEnabled
    let title: String
    let symbol: String
    let tint: Color
    let help: String
    let action: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: symbol)
                    .font(.system(size: 22, weight: .medium))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(tint.gradient)
                    .frame(height: 30)
                Text(title)
                    .font(.system(size: 11))
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(width: 84, height: 60)
            .background(RoundedRectangle(cornerRadius: 6).fill(hover && isEnabled ? Color.accentColor.opacity(0.12) : .clear))
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(hover && isEnabled ? Color.accentColor.opacity(0.35) : .clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .opacity(isEnabled ? 1 : 0.45)
        .help(help)
        .onHover { hover = $0 }
    }
}

// MARK: - Adres çubuğu

struct AddressBar: View {
    @ObservedObject var model: BrowserModel
    @State private var text = ""

    var body: some View {
        HStack(spacing: 6) {
            Button { model.goUp() } label: {
                Image(systemName: "arrow.up.circle.fill").font(.system(size: 18))
                    .symbolRenderingMode(.hierarchical).foregroundStyle(.green)
            }
            .buttonStyle(.plain)
            .help(L("Üst klasöre git"))
            .keyboardShortcut(.upArrow, modifiers: .command)

            Image(nsImage: model.isInArchive
                  ? NSWorkspace.shared.icon(for: UTType(filenameExtension: model.currentArchive?.pathExtension ?? "zip") ?? .archive)
                  : NSWorkspace.shared.icon(for: .folder))
                .resizable().frame(width: 18, height: 18)

            TextField(L("Yol"), text: $text)
                .textFieldStyle(.roundedBorder)
                .onSubmit { model.goTo(path: text) }

            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField(L("Bul"), text: $model.filterText)
                    .textFieldStyle(.plain)
                if !model.filterText.isEmpty {
                    Button { model.filterText = "" } label: { Image(systemName: "xmark.circle.fill") }
                        .buttonStyle(.plain).foregroundStyle(.secondary)
                }
            }
            .frame(width: 170)
            .padding(.horizontal, 7).padding(.vertical, 3)
            .background(RoundedRectangle(cornerRadius: 6).fill(Color(nsColor: .textBackgroundColor)))
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.secondary.opacity(0.3)))

            Menu {
                Button(L("Ev Klasörü")) { model.goTo(path: "~") }
                Button(L("Masaüstü")) { model.goTo(path: "~/Desktop") }
                Button(L("Belgeler")) { model.goTo(path: "~/Documents") }
                Button(L("İndirilenler")) { model.goTo(path: "~/Downloads") }
                Divider()
                Button(L("Arşiv Aç…")) { openArchivePanel(model) }
            } label: {
                Image(systemName: "chevron.down.circle")
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .onAppear { text = model.pathDisplay }
        .onChange(of: model.location) { text = model.pathDisplay }
    }
}

@MainActor
func openArchivePanel(_ model: BrowserModel) {
    let panel = NSOpenPanel()
    panel.allowsMultipleSelection = false
    panel.canChooseDirectories = false
    panel.message = L("Açılacak arşivi seçin")
    if panel.runModal() == .OK, let url = panel.url { model.openArchive(url) }
}

// MARK: - Dosya listesi

struct FileTable: View {
    @ObservedObject var model: BrowserModel

    var body: some View {
        Table(of: Item.self, selection: $model.selection, sortOrder: $model.sortOrder) {
            TableColumn(L("Ad"), value: \Item.nameKey) { item in
                HStack(spacing: 6) {
                    if item.isParent {
                        Image(systemName: "arrow.turn.left.up").frame(width: 16, height: 16).foregroundStyle(.secondary)
                    } else {
                        Image(nsImage: Fmt.icon(for: item)).resizable().frame(width: 16, height: 16)
                    }
                    Text(item.name + (item.isEncrypted ? " *" : ""))
                        .lineLimit(1).truncationMode(.middle)
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
                // Finder'a sürükle: SwiftUI Table'ın satır sürüklemesi Finder'a ulaşmadığı için hücreden.
                // .onDrag hücredeki çift tıklamayı yutar; o yüzden çift tıklama burada ayrıca yakalanır.
                .onDrag { model.dragProvider(for: item) ?? NSItemProvider() }
                .simultaneousGesture(TapGesture(count: 2).onEnded {
                    model.selection = [item.id]
                    model.activate(item)
                })
            }
            .width(min: 180, ideal: 340)

            TableColumn(L("Boyut"), value: \Item.sizeKey) { item in
                Text(item.isParent ? "" : (item.isDirectory && !model.isInArchive ? "" : Fmt.bytes(item.size)))
                    .monospacedDigit()
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .foregroundStyle(item.isDirectory ? .secondary : .primary)
            }
            .width(min: 70, ideal: 90)

            TableColumn(L("Tür"), value: \Item.kind) { item in
                Text(item.kind).lineLimit(1).foregroundStyle(.secondary)
            }
            .width(min: 80, ideal: 150)

            TableColumn(L("Değiştirilme"), value: \Item.dateKey) { item in
                Text(Fmt.date(item.modified)).monospacedDigit().foregroundStyle(.secondary)
            }
            .width(min: 110, ideal: 140)
        } rows: {
            ForEach(model.items) { item in
                TableRow(item)
            }
        }
        .contextMenu(forSelectionType: Item.ID.self) { ids in
            if !ids.isEmpty && !(ids.count == 1 && ids.first == "..") {
                Button(L("Görüntüle")) { model.selection = ids; model.view() }
                Button(L("Çıkart…")) { model.selection = ids; model.extractCommand() }
                if !model.isInArchive {
                    Button(L("Arşive Ekle…")) { model.selection = ids; model.addCommand() }
                    Button(L("Arşiv adlı klasöre çıkart")) { model.selection = ids; model.extractToNamedFolder() }
                    Button(L("Buraya Çıkart")) { model.selection = ids; model.extractHere() }
                    Button(L("Test Et")) { model.selection = ids; model.testCommand() }
                    Divider()
                    Button(L("Finder'da Göster")) {
                        let urls = model.items.filter { ids.contains($0.id) }.compactMap(\.fileURL)
                        NSWorkspace.shared.activateFileViewerSelecting(urls)
                    }
                }
                Divider()
                Button(L("Sil"), role: .destructive) { model.selection = ids; model.deleteCommand() }
            }
        } primaryAction: { ids in
            if let id = ids.first, let item = model.items.first(where: { $0.id == id }) {
                model.activate(item)
            }
        }
        .onKeyPress(.return) {
            if let item = model.items.first(where: { model.selection.contains($0.id) }) { model.activate(item) }
            return .handled
        }
        .onDeleteCommand { model.deleteCommand() }
        .background(ExternalDragEnabler())
    }
}

/// SwiftUI Table'ın altındaki NSTableView, varsayılan olarak yalnızca uygulama içine
/// sürüklemeye izin verir; Finder'a bırakılan öğe yok sayılır. Uygulama dışına da kopyalamayı açar.
struct ExternalDragEnabler: NSViewRepresentable {
    final class Probe: NSView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            DispatchQueue.main.async { [weak self] in self?.enable() }
        }
        func enable() {
            guard let root = window?.contentView else { return }
            func visit(_ v: NSView) {
                if let table = v as? NSTableView {
                    table.setDraggingSourceOperationMask(.copy, forLocal: false)
                }
                v.subviews.forEach(visit)
            }
            visit(root)
        }
    }
    func makeNSView(context: Context) -> Probe { Probe() }
    func updateNSView(_ view: Probe, context: Context) {
        // Tablo yeniden oluşturulmuş olabilir (ör. klasör/arşiv değişince)
        DispatchQueue.main.async { view.enable() }
    }
}

// MARK: - Durum çubuğu

struct StatusBar: View {
    @ObservedObject var model: BrowserModel

    var body: some View {
        HStack(spacing: 8) {
            if model.isInArchive {
                Image(systemName: model.archiveIsWritable ? "archivebox" : "lock")
                    .foregroundStyle(.secondary)
                    .help(model.archiveIsWritable ? L("Arşiv düzenlenebilir") : L("Salt okunur arşiv"))
            }
            Text(model.statusText)
            Spacer()
            if model.isInArchive, let url = model.currentArchive {
                Text(url.pathExtension.uppercased()).foregroundStyle(.secondary)
            }
        }
        .font(.system(size: 11))
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .background(Color(nsColor: .windowBackgroundColor))
    }
}
