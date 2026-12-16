import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// Kalıcı ayarların anahtarları ve varsayılanları.
enum Prefs {
    static let rememberPasswords = "rememberPasswords"
    static let extractDestination = "extractDestination"   // "desktop" | "archiveFolder"
    static let extractIntoNamedFolder = "extractIntoNamedFolder"
    static let revealAfterExtract = "revealAfterExtract"
    static let excludeMacJunk = "excludeMacJunk"
    static let lastFormat = "lastFormat"
    static let lastLevel = "lastLevel"
    static let smartExtractKey = "smartExtract"
    static let trashArchiveKey = "trashArchiveAfterExtract"

    static var desktop: URL {
        FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser
    }

    /// Ayarlara göre varsayılan çıkartma hedefi.
    static func defaultExtractDestination(for archive: URL?) -> URL {
        if UserDefaults.standard.string(forKey: extractDestination) == "archiveFolder", let archive {
            return archive.deletingLastPathComponent()
        }
        return desktop
    }

    static var reveal: Bool { UserDefaults.standard.object(forKey: revealAfterExtract) as? Bool ?? true }
    static var excludeJunk: Bool { UserDefaults.standard.object(forKey: excludeMacJunk) as? Bool ?? true }
    static var smartExtract: Bool { UserDefaults.standard.object(forKey: smartExtractKey) as? Bool ?? true }
    static var trashArchiveAfterExtract: Bool { UserDefaults.standard.bool(forKey: trashArchiveKey) }
}

/// Uzun işlemlerde Dock simgesinde yüzde gösterir.
@MainActor
enum DockProgress {
    private static var last = -1
    static func show(_ fraction: Double) {
        let pct = max(0, min(99, Int(fraction * 100)))
        guard pct != last else { return }
        last = pct
        NSApp.dockTile.badgeLabel = "\(pct)%"
    }
    static func finish() {
        last = -1
        NSApp.dockTile.badgeLabel = nil
    }
}

/// UnpackFox'yu arşiv türleri için varsayılan uygulama yapar.
enum DefaultApp {
    static let types: [UTType] = [
        "com.rarlab.rar-archive", "org.7-zip.7-zip-archive", "public.zip-archive", "public.tar-archive",
        "org.gnu.gnu-zip-archive", "org.gnu.gnu-zip-tar-archive", "org.tukaani.xz-archive",
        "public.bzip2-archive", "public.tar-bzip2-archive", "com.microsoft.cab", "public.iso-image",
    ].compactMap { UTType($0) }

    static var isDefault: Bool {
        guard let rar = UTType("com.rarlab.rar-archive"),
              let app = NSWorkspace.shared.urlForApplication(toOpen: rar) else { return false }
        return app.standardizedFileURL == Bundle.main.bundleURL.standardizedFileURL
    }

    static func makeDefault(completion: @escaping @MainActor (Bool) -> Void) {
        let app = Bundle.main.bundleURL
        Task { @MainActor in
            var ok = true
            for t in types {
                do { try await NSWorkspace.shared.setDefaultApplication(at: app, toOpen: t) } catch { ok = false }
            }
            completion(ok)
        }
    }
}

struct SettingsView: View {
    @AppStorage(AppLanguage.defaultsKey) private var language = ""
    @AppStorage(Prefs.extractDestination) private var destination = "desktop"
    @AppStorage(Prefs.extractIntoNamedFolder) private var namedFolder = true
    @AppStorage(Prefs.revealAfterExtract) private var reveal = true
    @AppStorage(Prefs.excludeMacJunk) private var excludeJunk = true
    @AppStorage(Prefs.rememberPasswords) private var rememberPasswords = false
    @State private var savedPasswords = 0
    @AppStorage(Prefs.lastFormat) private var format = ArchiveFormat.zip.rawValue
    @AppStorage(Prefs.lastLevel) private var level = CompressionLevel.normal.rawValue
    @AppStorage(Prefs.smartExtractKey) private var smart = true
    @AppStorage(Prefs.trashArchiveKey) private var trashArchive = false
    @AppStorage(LegacyEncoding.defaultsKey) private var encoding = LegacyEncoding.auto.rawValue
    @State private var isDefault = DefaultApp.isDefault
    @State private var defaultFailed = false

    private var sortedLanguages: [String] {
        AppLanguage.supported.sorted {
            AppLanguage.nativeName($0).localizedCompare(AppLanguage.nativeName($1)) == .orderedAscending
        }
    }

    var body: some View {
        Form {
            Section {
                Picker(L("Arayüz dili"), selection: Binding(get: { language }, set: { AppLanguage.set($0) })) {
                    Text(L("Sistem dili (otomatik)")).tag("")
                    Divider()
                    ForEach(sortedLanguages, id: \.self) { code in
                        Text(label(for: code)).tag(code)
                    }
                }
                Text(L("Dil hemen değişir. macOS'un Aç/Kaydet pencereleri yeni dili uygulama yeniden açılınca kullanır."))
                    .font(.caption).foregroundStyle(.secondary)
            } header: {
                Label(L("Dil"), systemImage: "globe")
            }

            Section {
                Picker(L("Varsayılan hedef"), selection: $destination) {
                    Text(L("Masaüstü")).tag("desktop")
                    Text(L("Arşivin bulunduğu klasör")).tag("archiveFolder")
                }
                Toggle(L("Arşiv adıyla klasör oluştur ve içine çıkart"), isOn: $namedFolder)
                Toggle(L("Akıllı çıkartma: arşivde tek klasör varsa iç içe klasör oluşturma"), isOn: $smart)
                    .disabled(!namedFolder)
                Toggle(L("Bitince Finder'da göster"), isOn: $reveal)
                Toggle(L("Hatasız çıkartılan arşivi çöp sepetine taşı"), isOn: $trashArchive)
                Picker(L("Eski ZIP dosya adı kodlaması"), selection: $encoding) {
                    ForEach(LegacyEncoding.allCases) { Text($0.displayName).tag($0.rawValue) }
                }
                Text(L("Windows'ta oluşturulmuş eski ZIP'lerde dosya adları bozuk görünüyorsa değiştirin."))
                    .font(.caption).foregroundStyle(.secondary)
            } header: {
                Label(L("Çıkartma"), systemImage: "arrow.up.doc.on.clipboard")
            }

            Section {
                Picker(L("Varsayılan biçim"), selection: $format) {
                    ForEach(ArchiveFormat.allCases) { Text($0.displayName).tag($0.rawValue) }
                }
                Picker(L("Sıkıştırma yöntemi"), selection: $level) {
                    ForEach(CompressionLevel.allCases) { Text($0.displayName).tag($0.rawValue) }
                }
                Toggle(L("macOS'a özel gizli dosyaları hariç tut (.DS_Store, ._*)"), isOn: $excludeJunk)
            } header: {
                Label(L("Arşiv oluşturma"), systemImage: "archivebox")
            }

            Section {
                Toggle(L("Girilen şifreleri Anahtar Zinciri'ne kaydet"), isOn: $rememberPasswords)
                HStack {
                    Text(L("Kayıtlı şifre: %ld", savedPasswords))
                    Spacer()
                    Button(L("Tümünü Sil")) {
                        PasswordStore.removeAll()
                        savedPasswords = PasswordStore.count()
                    }
                    .disabled(savedPasswords == 0)
                }
                Text(L("Şifreler yalnızca bu Mac'in Anahtar Zinciri'nde saklanır; UnpackFox hiçbir yere göndermez."))
                    .font(.caption).foregroundStyle(.secondary)
            } header: {
                Label(L("Şifreler"), systemImage: "key")
            }
            .onAppear { savedPasswords = PasswordStore.count() }

            Section {
                HStack {
                    if isDefault {
                        Label(L("UnpackFox, arşivler için varsayılan uygulama."), systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                    } else {
                        Text(L("RAR, ZIP, 7Z… dosyalarını çift tıklayınca UnpackFox ile aç."))
                        Spacer()
                        Button(L("Varsayılan Yap")) {
                            DefaultApp.makeDefault { ok in
                                defaultFailed = !ok
                                isDefault = DefaultApp.isDefault
                            }
                        }
                    }
                }
                if defaultFailed {
                    Text(L("Bazı türler ayarlanamadı. Finder'da dosyaya sağ tıklayıp Bilgi Al → Birlikte aç → Tümünü Değiştir yolunu kullanın."))
                        .font(.caption).foregroundStyle(.secondary)
                }
                Text(L("Finder'da dosyalara sağ tıklayıp Hızlı İşlemler (ya da Servisler) menüsünden “UnpackFox” komutlarını kullanabilirsiniz."))
                    .font(.caption).foregroundStyle(.secondary)
            } header: {
                Label(L("Finder"), systemImage: "folder")
            }
        }
        .formStyle(.grouped)
        .frame(width: 500)
        .fixedSize(horizontal: false, vertical: true)
        .navigationTitle(L("Ayarlar"))
        .appLanguage()
    }

    /// "Deutsch — Almanca" (dil kendi dilinde, yanında arayüz dilindeki adı)
    private func label(for code: String) -> String {
        let native = AppLanguage.nativeName(code)
        let local = AppLanguage.localizedName(code)
        return native.compare(local, options: .caseInsensitive) == .orderedSame ? native : "\(native) — \(local)"
    }
}
