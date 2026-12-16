import AppKit
import SwiftUI

/// Finder'dan "Birlikte Aç", Dock'a sürükleme vb. ile gelen dosyaları pencereye iletir.
@MainActor
final class OpenRouter: ObservableObject {
    static let shared = OpenRouter()
    @Published var pending: [URL] = []
    @Published var service: ServiceRequest?
}

/// Finder sağ tık (Hızlı İşlemler / Servisler) komutları.
struct ServiceRequest {
    enum Action { case extractHere, extractToFolder, compress }
    let action: Action
    let urls: [URL]
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationWillFinishLaunching(_ notification: Notification) {
        // libarchive'in UTF-8 dosya adlarını doğru çevirmesi için
        setlocale(LC_CTYPE, "UTF-8")
        cleanTemporaryFiles()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.servicesProvider = self
        NSUpdateDynamicServices()
    }


    // MARK: Finder servisleri (Info.plist → NSServices)

    @objc func serviceExtractHere(_ pboard: NSPasteboard, userData: String?, error: AutoreleasingUnsafeMutablePointer<NSString?>) {
        route(.extractHere, pboard)
    }

    @objc func serviceExtractToFolder(_ pboard: NSPasteboard, userData: String?, error: AutoreleasingUnsafeMutablePointer<NSString?>) {
        route(.extractToFolder, pboard)
    }

    @objc func serviceCompress(_ pboard: NSPasteboard, userData: String?, error: AutoreleasingUnsafeMutablePointer<NSString?>) {
        route(.compress, pboard)
    }

    private func route(_ action: ServiceRequest.Action, _ pboard: NSPasteboard) {
        let urls = (pboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL]) ?? []
        guard !urls.isEmpty else { return }
        Task { @MainActor in
            OpenRouter.shared.service = ServiceRequest(action: action, urls: urls)
            Self.ensureWindow()
        }
    }

    @MainActor static func ensureWindow() {
        if NSApp.windows.filter({ $0.isVisible }).isEmpty {
            NSApp.sendAction(Selector(("newWindowForTab:")), to: nil, from: nil)
        }
        NSApp.activate(ignoringOtherApps: true)
    }

    /// Önceki oturumda "Görüntüle" ile açılan geçici dosyaları siler. Yalnızca açılışta ve yalnızca
    /// UnpackFox'nun kendi klasöründe: kapanışta silinseydi başka bir uygulamada açık dosyalar kaybolurdu.
    private func cleanTemporaryFiles() {
        try? FileManager.default.removeItem(at: BrowserModel.viewFolder)
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        Task { @MainActor in
            OpenRouter.shared.pending = urls
            Self.ensureWindow()
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

@main
struct UnpackFoxApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @StateObject private var router = OpenRouter.shared

    var body: some Scene {
        WindowGroup {
            MainView()
                .environmentObject(router)
        }
        .defaultSize(width: 920, height: 580)
        .commands { UnpackFoxCommands() }

        Settings {
            SettingsView()
        }
    }
}

struct UnpackFoxCommands: Commands {
    @AppStorage(AppLanguage.defaultsKey) private var language = ""   // dil değişince menüler yenilenir
    @FocusedObject private var model: BrowserModel?

    var body: some Commands {
        CommandGroup(after: .newItem) {
            Button(L("Arşiv Aç…")) { if let model { openArchivePanel(model) } }
                .keyboardShortcut("o")
                .disabled(model == nil)
        }
        CommandMenu(L("Komutlar")) {
            Button(L("Arşive Ekle…")) { model?.addCommand() }.keyboardShortcut("a", modifiers: [.command, .option])
            Button(L("Çıkart…")) { model?.extractCommand() }.keyboardShortcut("e", modifiers: [.command, .option])
            Button(L("Buraya Çıkart")) { model?.extractHere() }.keyboardShortcut("x", modifiers: [.command, .option])
            Button(L("Arşiv adlı klasöre çıkart")) { model?.extractToNamedFolder() }.keyboardShortcut("x", modifiers: [.command, .option, .shift])
            Button(L("Test Et")) { model?.testCommand() }.keyboardShortcut("k", modifiers: [.command, .option])
            Button(L("Görüntüle")) { model?.view() }.keyboardShortcut("v", modifiers: [.command, .option])
            Button(L("Sihirbaz…")) { model?.showWizard = true }.keyboardShortcut("z", modifiers: [.command, .option])
            Divider()
            Button(L("Bilgi")) { model?.infoCommand() }.keyboardShortcut("i")
            Button(L("Yenile")) { model?.refresh() }.keyboardShortcut("r")
            Button(L("Üst Klasör")) { model?.goUp() }.keyboardShortcut(.delete, modifiers: [.command, .option])
        }
        CommandGroup(replacing: .help) {
            Link(L("UnpackFox GitHub Sayfası"), destination: URL(string: "https://github.com/hbrahimozdemir/UnpackFox")!)
        }
    }
}
