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
        guard let data else { SecItemDelete(query(key) as CFDictionary); return }
        // Replaced in one step: if it were deleted first and the app ended in between, she would be signed out and he would be gone.
        let new: [String: Any] = [kSecValueData as String: data, kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly]
        if SecItemUpdate(query(key) as CFDictionary, new as CFDictionary) == errSecItemNotFound {
            SecItemAdd(query(key).merging(new) { $1 } as CFDictionary, nil)
        }
    }
    /// The keychain outlives a deleted app. A fresh install starts fresh.
    static func wipeAfterReinstall() {
        guard !UserDefaults.standard.bool(forKey: "installed") else { return }
        // iOS may start the app in the background after a restart, before the iPhone has been unlocked. Then it can't read its own settings,
        // and an old app looks like a new one. The keychain says so, and nothing is wiped.
        guard !keys.contains(where: { SecItemCopyMatching(query($0).merging([kSecReturnData as String: true]) { $1 } as CFDictionary, nil) == errSecInteractionNotAllowed }) else { return }
        keys.forEach { write($0, nil) }
        UserDefaults.standard.set(true, forKey: "installed")
    }
}
