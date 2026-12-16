import Foundation
import Security

/// Arşiv şifrelerini macOS Anahtar Zinciri'nde saklar. Her arşiv için bir kayıt; anahtar, arşivin
/// (çok parçalıysa ilk parçasının) tam yoludur. Şifreler hiçbir zaman diskte düz metin olarak tutulmaz.
enum PasswordStore {
    static let service = "io.github.unpackfox.UnpackFox.archive-password"

    static func account(for url: URL) -> String {
        ArchiveEngine.firstVolume(url).standardizedFileURL.resolvingSymlinksInPath().path
    }

    private static func baseQuery(_ account: String? = nil) -> [String: Any] {
        var q: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                kSecAttrService as String: service]
        if let account { q[kSecAttrAccount as String] = account }
        return q
    }

    static func password(for url: URL) -> String? {
        var q = baseQuery(account(for: url))
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var out: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let data = out as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    @discardableResult
    static func save(_ password: String, for url: URL) -> Bool {
        let acc = account(for: url)
        let data = Data(password.utf8)
        let update: [String: Any] = [kSecValueData as String: data]
        let status = SecItemUpdate(baseQuery(acc) as CFDictionary, update as CFDictionary)
        if status == errSecSuccess { return true }
        guard status == errSecItemNotFound else { return false }
        var add = baseQuery(acc)
        add[kSecValueData as String] = data
        add[kSecAttrLabel as String] = "UnpackFox: " + ArchiveEngine.firstVolume(url).lastPathComponent
        add[kSecAttrDescription as String] = "UnpackFox archive password"
        return SecItemAdd(add as CFDictionary, nil) == errSecSuccess
    }

    static func remove(for url: URL) {
        SecItemDelete(baseQuery(account(for: url)) as CFDictionary)
    }

    /// Kayıtlı şifre sayısı (şifrelerin kendileri okunmaz).
    static func count() -> Int {
        var q = baseQuery()
        q[kSecReturnAttributes as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitAll
        var out: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let items = out as? [[String: Any]] else { return 0 }
        return items.count
    }

    static func removeAll() {
        // Eski (dosya tabanlı) anahtar zincirinde tek çağrı yalnızca bir kaydı silebilir.
        var n = 0
        while n < 10_000, SecItemDelete(baseQuery() as CFDictionary) == errSecSuccess { n += 1 }
    }
}
