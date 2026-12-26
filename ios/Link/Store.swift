import Foundation

/// Small files that an app and its widgets share, on the iPhone and on the Watch. They are encrypted until it is unlocked once after a restart.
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
