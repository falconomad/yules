import UIKit

/// Connects the `Outbox` to this iPhone, so that what she wrote down is also sent while Yules is closed.
enum Sync {
    static let outbox = Outbox(
        load: { key in Bridge.load(key) },
        save: { key, value in Bridge.save(key, value) },
        post: post,
        now: { Int(Date.now.timeIntervalSince1970 * 1000) },
        today: { Plan.key(.now) }
    )

    /// Is there something of hers that the server doesn't have yet?
    static var isWaiting: Bool {
        guard let list = Bridge.load("outbox") as? [[String: Any]] else { return false }
        return list.contains { $0["id"] is String && $0["no"] == nil }
    }

    /// iOS gives an app about half a minute more after it was closed. That is enough to finish a round.
    @MainActor
    static func send() async -> [String: Any] {
        var more = UIBackgroundTaskIdentifier.invalid
        more = UIApplication.shared.beginBackgroundTask(withName: "sync") {
            UIApplication.shared.endBackgroundTask(more)
            more = .invalid
        }
        let result = await outbox.sync()
        if more != .invalid { UIApplication.shared.endBackgroundTask(more) }
        return result
    }

    private static func post(_ path: String, _ token: String?, _ body: [String: Any]) async -> (status: Int, data: Any?)? {
        guard let url = URL(string: path, relativeTo: Server.home) else { return nil }
        var request = URLRequest(url: url, timeoutInterval: 15)
        request.httpMethod = "POST"
        request.setValue(Server.key, forHTTPHeaderField: "apikey")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let token { request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization") }
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        guard let (data, response) = try? await URLSession.shared.data(for: request), let status = (response as? HTTPURLResponse)?.statusCode else { return nil }
        return (status, try? JSONSerialization.jsonObject(with: data, options: .fragmentsAllowed))
    }
}
