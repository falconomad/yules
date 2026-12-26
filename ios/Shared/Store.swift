import Foundation
import Security

/// What the page worked out for the coming days. Notifications and widgets are made from it.
struct Plan: Codable, Equatable {
    struct Day: Codable, Equatable {
        var day: String
        var text: String?
        var mood: String?
        /// One small idea for him, only for today.
        var idea: String?
    }
    struct Extra: Codable, Equatable {
        var day: String
        var hour: Int
        var minute: Int?
        var text: String
    }
    /// Comes back every day at the same time, even if the app is never opened.
    struct Daily: Codable, Equatable {
        var id: String
        var hour: Int
        var minute: Int
        var text: String
    }
    /// She can answer with one tap. `to`: who sees it.
    struct Ask: Codable, Equatable { var to: String? }
    /// "her" or "him"
    var role: String
    /// Her name, on both phones.
    var name: String
    var hour: Int
    var minute: Int?
    /// False: no message in the morning. The widget still shows it.
    var morning: Bool?
    /// Keeps the words out of notifications. On until the person wants them there.
    var hidden: Bool
    /// Keeps the words out of widgets too. Only if the person asked for it. Plans from before this existed don't have it.
    var bare: Bool?
    /// Changes whenever her mood does. Only used on his phone.
    var sign: String
    var days: [Day]
    var extra: [Extra]
    var daily: [Daily]?
    var quick: Ask?
    /// Until when her tap can be taken back, in milliseconds. Written by the phone, never by the page.
    var held: Int?

    var isHis: Bool { role == "him" }
    var isBare: Bool { bare ?? hidden }
    /// She can be asked how she is.
    func asks(_ day: Day?) -> Bool { !isHis && quick != nil && day?.mood == nil }
    var today: Day? { on(.now) }
    func on(_ date: Date) -> Day? {
        let key = Self.key(date)
        return days.first { $0.day == key }
    }

    static func key(_ date: Date) -> String {
        let c = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }
    static func parts(_ key: String, hour: Int, minute: Int) -> DateComponents? {
        let n = key.split(separator: "-").compactMap { Int($0) }
        guard n.count == 3 else { return nil }
        return DateComponents(calendar: Calendar(identifier: .gregorian), year: n[0], month: n[1], day: n[2], hour: hour, minute: minute)
    }
}

/// Small files that the app and its widgets share. They are encrypted until the iPhone is unlocked once after a restart.
enum Store {
    static let group = "group.com.falconomad.yules"

    private static func file(_ key: String) -> URL? {
        let name = key.filter { $0.isLetter }
        return FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)?.appendingPathComponent(name + ".json")
    }
    static func read(_ key: String) -> Data? { file(key).flatMap { try? Data(contentsOf: $0) } }
    static func write(_ key: String, _ data: Data?) {
        guard let url = file(key) else { return }
        if let data { try? data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication]) } else { try? FileManager.default.removeItem(at: url) }
    }

    static var plan: Plan? {
        get { read("plan").flatMap { try? JSONDecoder().decode(Plan.self, from: $0) } }
        set { write("plan", newValue.flatMap { try? JSONEncoder().encode($0) }) }
    }
}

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
