import Foundation
import Security

/// The keychain: her login, or his key.
enum Vault {
    static let keys = ["session", "token"]

    private static func query(_ key: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "yules", kSecAttrAccount as String: key, kSecAttrAccessGroup as String: Store.group]
    }
    static func read(_ key: String) -> Data? {
        var q = query(key), found: CFTypeRef?
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        return SecItemCopyMatching(q as CFDictionary, &found) == errSecSuccess ? found as? Data : nil
    }
    static func write(_ key: String, _ data: Data?) {
        SecItemDelete(query(key) as CFDictionary)
        guard let data else { return }
        var q = query(key)
        q[kSecValueData as String] = data
        q[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(q as CFDictionary, nil)
    }
    /// The keychain outlives a deleted app. A fresh install starts fresh.
    static func wipeAfterReinstall() {
        guard !UserDefaults.standard.bool(forKey: "installed") else { return }
        keys.forEach { write($0, nil) }
        UserDefaults.standard.set(true, forKey: "installed")
    }
}
