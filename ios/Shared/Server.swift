import CryptoKit
import Foundation

/// The one question his phone asks while the page is closed: how is she today?
enum Server {
    static let home = URL(string: "https://zxsysxgihnlxcgnanhbu.supabase.co")!
    private static let base = home.appendingPathComponent("rest/v1/rpc")
    static let key = "sb_publishable_c8yKtoC_rlskNOnyUYsvkQ_C9H5QW61"

    struct View: Decodable {
        struct Day: Decodable { var day: String; var text: String? }
        var name: String
        var mood: String?
        var from_her: Bool
        var symptoms: [String]
        var week: [Day]
        var ideas: [String]?
    }
    enum Answer { case view(View), removed, unreachable }

    private static func call(_ name: String, _ body: [String: Any]) async -> Data? {
        var request = URLRequest(url: base.appendingPathComponent(name), timeoutInterval: 15)
        request.httpMethod = "POST"
        request.setValue(key, forHTTPHeaderField: "apikey")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        guard let (data, response) = try? await URLSession.shared.data(for: request), let code = (response as? HTTPURLResponse)?.statusCode, 200..<300 ~= code else { return nil }
        return data
    }

    private static var token: String? {
        Vault.read("token").flatMap { try? JSONSerialization.jsonObject(with: $0, options: .fragmentsAllowed) as? String }
    }

    /// Tells the server where this iPhone can be reached at once.
    static func register() async {
        guard let plan = Store.plan, plan.isHis, let token, let push = Store.read("push").map({ String(decoding: $0, as: UTF8.self) }) else { return }
        #if DEBUG
        let kind = "apns-dev"       // started from Xcode
        #else
        let kind = "apns"           // TestFlight and App Store
        #endif
        // When his morning is, and where, so that the server can wake the app just before, and leaves him alone at night.
        let zone = TimeZone.current.identifier, morning = plan.morning == false ? nil : plan.hour * 60 + (plan.minute ?? 0)
        // The word "private" makes every iPhone say once more what it wants, since the server now hides the words by default.
        let line = [token, kind, push, String(plan.hidden), "private", zone, morning.map(String.init) ?? ""].joined(separator: "|").hashValueForever
        guard Store.read("pushed") != line, await call("partner_device", ["p_token": token, "p_kind": kind, "p_push": push, "p_hidden": plan.hidden, "p_zone": zone, "p_morning": morning as Any? ?? NSNull()]) != nil else { return }
        Store.write("pushed", line)
    }

    static func ask(token: String) async -> Answer {
        guard let data = await call("partner_view", ["p_token": token, "p_today": Plan.key(.now)]) else { return .unreachable }
        if String(decoding: data, as: UTF8.self) == "null" { return .removed }
        guard let view = try? JSONDecoder().decode(View.self, from: data) else { return .unreachable }
        return .view(view)
    }

    /// Asks and stores. Returns the plans before and after, or nil if nothing could be learned.
    static func renew() async -> (old: Plan, new: Plan?, fromHer: Bool)? {
        guard let old = Store.plan, old.isHis, let token else { return nil }
        switch await ask(token: token) {
        case .unreachable:
            return nil
        case .removed:
            // He may have got a new key while the answer was on its way. Then the next look will tell.
            guard self.token == token else { return nil }
            Store.plan = nil
            return (old, nil, false)
        case .view(let v):
            // He may have changed a setting or left while the answer was on its way.
            guard var plan = Store.plan, plan.isHis, self.token != nil else { return nil }
            let look = v.symptoms.contains("flirty") ? "flirty" : v.mood
            plan.name = v.name
            // The same text as `sign` in screens.js.
            plan.sign = [v.mood ?? "", String(v.from_her), v.symptoms.joined(separator: ",")].joined(separator: ",")
            let idea = plan.firstIdea(v.symptoms, v.ideas)
            plan.days = v.week.enumerated().map { Plan.Day(day: $1.day, text: $1.text, mood: $0 == 0 ? look : nil, idea: $0 == 0 ? idea : nil) }
            Store.plan = plan
            return (old, plan, v.from_her)
        }
    }
}

private extension String {
    /// Remembers what was sent without keeping the keys themselves in a file.
    var hashValueForever: Data { Data(SHA256.hash(data: Data(utf8))) }
}
