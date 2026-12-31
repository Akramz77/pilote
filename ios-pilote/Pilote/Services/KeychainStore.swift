import Foundation
import Security

/// Minimal Keychain wrapper. All credential material (password hashes, provider
/// tokens) lives here — never in UserDefaults and never in the database.
nonisolated enum KeychainStore {
    nonisolated static let service = "app.rork.pilote.credentials"

    nonisolated static func set(_ data: Data, for account: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)

        var attributes = query
        attributes[kSecValueData as String] = data
        attributes[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        let status = SecItemAdd(attributes as CFDictionary, nil)
        if status != errSecSuccess {
            print("[Keychain] write failed for account with status \(status)")
        }
    }

    nonisolated static func get(_ account: String) -> Data? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess else { return nil }
        return item as? Data
    }

    nonisolated static func delete(_ account: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
    }

    nonisolated static func setString(_ value: String, for account: String) {
        set(Data(value.utf8), for: account)
    }

    nonisolated static func string(_ account: String) -> String? {
        guard let data = get(account) else { return nil }
        return String(data: data, encoding: .utf8)
    }
}
