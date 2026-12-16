import Foundation
import SwiftUI

/// Arayüz metinleri: anahtar Türkçe metnin kendisidir. Çeviriler
/// Resources/<dil>.lproj/Localizable.strings dosyalarında durur.
/// Dil, Ayarlar'dan seçilebilir; "Sistem dili" seçiliyse macOS'un dil
/// sırasına göre uygun olan (yoksa İngilizce) kullanılır.
/// Yeni dil eklemek için: Resources/en.lproj klasörünü kopyalayıp çevirin ve
/// AppLanguage.supported listesine ekleyin.
func L(_ key: String) -> String {
    AppLanguage.bundle.localizedString(forKey: key, value: key, table: nil)
}

/// Biçimli metin: L("%ld dosya", 3)
func L(_ key: String, _ args: CVarArg...) -> String {
    String(format: L(key), locale: AppLanguage.locale, arguments: args)
}

enum AppLanguage {
    static let defaultsKey = "appLanguage"

    /// Dünyada en çok konuşulan 21 dil + Türk dilleri.
    static let supported: [String] = [
        "en", "zh-Hans", "zh-Hant", "es", "hi", "ar", "pt-BR", "bn", "ru", "ja", "de", "fr",
        "tr", "ko", "it", "vi", "id", "pl", "uk", "fa", "th", "nl",
        "az", "uz", "kk", "ky", "tk", "tt",
    ]

    /// Ayarlarda seçilen dil; boşsa sistem dili.
    static var selected: String {
        UserDefaults.standard.string(forKey: defaultsKey) ?? ""
    }

    /// Şu an kullanılan dil kodu.
    static var current: String {
        let sel = selected
        if !sel.isEmpty { return sel }
        return Bundle.preferredLocalizations(from: supported, forPreferences: Locale.preferredLanguages).first ?? "en"
    }

    /// Testlerde (uygulama paketi dışında) çevirilerin okunacağı klasör, ör. proje/Resources.
    nonisolated(unsafe) static var resourcesDirectory: URL?

    static var bundle: Bundle {
        let sel = selected
        if !sel.isEmpty, let dir = resourcesDirectory, let b = Bundle(path: dir.appendingPathComponent("\(sel).lproj").path) {
            return b
        }
        guard !sel.isEmpty,
              let path = Bundle.main.path(forResource: sel, ofType: "lproj"),
              let b = Bundle(path: path) else { return .main }
        return b
    }

    static var locale: Locale { Locale(identifier: current) }

    static var isRightToLeft: Bool {
        Locale.Language(identifier: current).characterDirection == .rightToLeft
    }

    /// Dilin kendi dilindeki adı: "Türkçe", "Deutsch", "Oʻzbek"…
    static func nativeName(_ code: String) -> String {
        let loc = Locale(identifier: code)
        let name = loc.localizedString(forIdentifier: code) ?? code
        return name.prefix(1).uppercased(with: loc) + name.dropFirst()
    }

    /// Dilin, şu anki arayüz dilindeki adı: "German", "Almanca"…
    static func localizedName(_ code: String) -> String {
        locale.localizedString(forIdentifier: code) ?? code
    }

    /// Seçimi kaydeder. macOS'un kendi pencereleri (Aç/Kaydet paneli vb.) de
    /// bir sonraki açılışta aynı dili kullansın diye AppleLanguages da ayarlanır.
    static func set(_ code: String) {
        let d = UserDefaults.standard
        if code.isEmpty {
            d.removeObject(forKey: defaultsKey)
            d.removeObject(forKey: "AppleLanguages")
        } else {
            d.set(code, forKey: defaultsKey)
            d.set([code], forKey: "AppleLanguages")
        }
    }
}

/// Dil değişince arayüzü yeniden çizer, sağdan sola dilleri (Arapça, Farsça) çevirir.
struct LanguageEnvironment: ViewModifier {
    @AppStorage(AppLanguage.defaultsKey) private var language = ""

    func body(content: Content) -> some View {
        content
            .id(language)
            .environment(\.locale, AppLanguage.locale)
            .environment(\.layoutDirection, AppLanguage.isRightToLeft ? .rightToLeft : .leftToRight)
    }
}

extension View {
    func appLanguage() -> some View { modifier(LanguageEnvironment()) }
}
