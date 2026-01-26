import Foundation
import Security

/// Simple Keychain wrapper for storing small auth blobs (e.g., last-used email/password).
/// Do not store tokens here; Supabase SDK manages those.
protocol KeychainStoring: AnyObject {
    func save(credentials: KeychainStore.Credentials)
    func load() -> KeychainStore.Credentials?
    func clear()
}

final class KeychainStore {
    static let shared = KeychainStore()
    private init() {}

    private let service = "com.tunnelvision.auth"
    private let account = "user_credentials"

    struct Credentials: Codable {
        let email: String
        let password: String
    }

    func save(credentials: Credentials) {
        guard let data = try? JSONEncoder().encode(credentials) else { return }

        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]

        let update: [String: Any] = [kSecValueData as String: data]

        // Try update first
        let status = SecItemUpdate(query as CFDictionary, update as CFDictionary)
        if status == errSecItemNotFound {
            var addQuery = query
            addQuery[kSecValueData as String] = data
            _ = SecItemAdd(addQuery as CFDictionary, nil)
        }
    }

    func load() -> Credentials? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess, let data = item as? Data else { return nil }
        return try? JSONDecoder().decode(Credentials.self, from: data)
    }

    func clear() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
    }
}

extension KeychainStore: KeychainStoring {}

