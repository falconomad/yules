import Foundation

/// The changes that wait for the server, and her login. `web/outbox.js` does the same in a browser and explains the rules; keep the two alike.
/// It knows nothing about iOS, so it can be tested on its own (tests/ios). `Sync` connects it to the phone.
actor Outbox {
    typealias Json = [String: Any]
    /// The status and the answer, or nil if there is no connection.
    typealias Post = (_ path: String, _ token: String?, _ body: Json) async -> (status: Int, data: Any?)?

    private let load: (String) -> Any?
    private let save: (String, Any?) -> Bool
    private let post: Post
    private let now: () -> Int
    private let today: () -> String
    private var sending: Task<Json, Never>?
    private var renewing: Task<Json, Never>?

    init(load: @escaping (String) -> Any?, save: @escaping (String, Any?) -> Bool, post: @escaping Post, now: @escaping () -> Int, today: @escaping () -> String) {
        self.load = load
        self.save = save
        self.post = post
        self.now = now
        self.today = today
    }

    private var box: [Json] { load("outbox") as? [Json] ?? [] }
    private var session: Json? { load("session") as? Json }

    /// Nil: the phone couldn't save it. Then the page says so.
    func queue(_ order: Json) -> [Json]? {
        let add = order["add"] as? [Json] ?? [], drop = order["drop"] as? [String] ?? [], again = order["again"] as? [String] ?? []
        let how = order["drop"] as? String
        var next = how == "all" ? [] : box.filter { how == "old" ? $0["id"] is String : !drop.contains($0["id"] as? String ?? "") }
        for i in next.indices where again.contains(next[i]["id"] as? String ?? "") { next[i]["no"] = nil }
        next += add
        return save("outbox", next) ? next : nil
    }

    // MARK: One tap on a face

    /// How long she can take a tap back before anything is sent.
    static let grace = 10_000
    private func isHeld(_ change: Json) -> Bool { (change["hold"] as? NSNumber).map { 1...60_000 ~= $0.intValue - now() } ?? false }

    /// Writes down one mood for today and holds it back for a moment. Nil: there is nothing new, or the phone couldn't save it.
    /// Another tap in time changes the answer. `known`: what is already written down for today. `tell`: he is told once it is sent.
    func tap(_ mood: String, known: String?, tell: Bool) -> Json? {
        guard let who = session?["id"] as? String else { return nil }
        let old = box.first { $0["quick"] != nil && $0["who"] as? String == who && isHeld($0) }
        guard mood != ((old?["set"] as? Json)?["mood"] as? String ?? known) else { return nil }
        let rest = box.filter { old == nil || $0["id"] as? String != old?["id"] as? String }
        let at = max(now(), (rest.compactMap { ($0["at"] as? NSNumber)?.intValue }.max() ?? 0) + 1)
        var change: Json = ["id": UUID().uuidString.lowercased(), "do": "log", "who": who, "at": at, "day": today(), "set": ["mood": mood], "tell": tell, "hold": now() + Self.grace, "quick": true]
        change["was"] = old == nil ? known : old?["was"]
        return save("outbox", rest + [change]) ? change : nil
    }

    /// Takes the tap back, as long as it is held. Nil: too late.
    func untap() -> Json? {
        guard let held = box.first(where: { $0["quick"] != nil && isHeld($0) }) else { return nil }
        return save("outbox", box.filter { $0["id"] as? String != held["id"] as? String }) ? held : nil
    }

    // MARK: Her Watch

    /// Takes over what she tapped on her Watch. `account` marks who is signed in here: anything of somebody else is left out.
    /// `got`: what was taken over before. Nil: the phone couldn't save it, so the Watch keeps it.
    func take(_ wrist: Wrist, account: String, got: [String], tell: Bool) -> [String]? {
        guard let who = session?["id"] as? String else { return got }
        var next = box, all = got
        for wish in wrist.list where wish.account == account && !all.contains(wish.state) {
            let wasHere = all.contains(wish.id + "+")
            if let undoneAt = wish.undoneAt {
                if let i = next.firstIndex(where: { $0["id"] as? String == wish.id }), isHeld(next[i]) {
                    next.remove(at: i)
                } else if wasHere {
                    // It may have arrived already, so it is put right afterwards.
                    var back: Json = ["id": wish.undoID, "who": who, "at": undoneAt]
                    if wish.mood == nil { back["do"] = "unperiod"; back["start"] = wish.day } else { back["do"] = "log"; back["day"] = wish.day; back["set"] = ["mood": wish.was as Any? ?? NSNull()] }
                    next.append(back)
                }
            } else if !all.contains(wish.id + "-") {
                var change: Json = ["id": wish.id, "who": who, "at": wish.at, "hold": wish.hold]
                if let mood = wish.mood {
                    change["do"] = "log"; change["day"] = wish.day; change["set"] = ["mood": mood]
                    change["tell"] = tell && wish.day == today()
                } else { change["do"] = "period"; change["start"] = wish.day }
                next.append(change)
            }
            all.append(wish.state)
        }
        guard all != got else { return got }
        return save("outbox", next) ? Array(all.suffix(300)) : nil
    }

    /// Sends what is waiting. Something only leaves the list after the server has said "ok" to it.
    func sync() async -> Json {
        if let sending { return await sending.value }
        let task = Task { await send() }
        sending = task
        return await task.value
    }

    private func send() async -> Json {
        defer { sending = nil }
        var told: String?, stale: String?
        func end(_ state: String) -> Json { ["state": state, "told": told ?? NSNull(), "box": box] }
        while true {
            guard let who = session?["id"] as? String else { return end("signedout") }
            // What she may still take back is held, and everything after it waits too, so that the order stays.
            let list = Array(box.filter { $0["id"] is String && $0["who"] as? String == who && $0["no"] == nil }.prefix { !isHeld($0) }.prefix(50))
            if list.isEmpty { return end("ok") }
            let key = await token(stale)
            guard key["state"] as? String == "ok", let access = key["access"] as? String else { return end(key["state"] as? String ?? "offline") }
            if key["id"] as? String != who { continue }
            let answer = await post("/rest/v1/rpc/apply_changes", access, ["p_changes": list, "p_now": now()])
            if answer?.status == 401, stale == nil { stale = access; continue }      // the key ran out early, for example because the clock is wrong
            stale = nil
            var said: [String: String] = [:]
            if let answer, 200..<300 ~= answer.status, let all = answer.data as? [Json] {
                for one in all { if let id = one["id"] as? String { said[id] = one["state"] as? String } }
            }
            let ids = list.compactMap { $0["id"] as? String }
            guard ids.contains(where: { said[$0] != nil }) else { return end("offline") }
            // The list may have grown meanwhile, so it is read again.
            let next: [Json] = box.compactMap { change in
                guard let id = change["id"] as? String, let state = said[id] else { return change }
                if state == "ok" { return nil }
                return state == "rejected" ? change.merging(["no": true]) { $1 } : change
            }
            guard save("outbox", next) else { return end("offline") }
            let day = today()
            if list.contains(where: { $0["tell"] as? Bool == true && $0["day"] as? String == day && said[$0["id"] as? String ?? ""] == "ok" }) {
                told = ((await post("/functions/v1/tell-partner", access, ["today": day]))?.data as? Json)?["state"] as? String ?? "failed"
            }
        }
    }

    /// Hands out her key, and renews it when needed. Only here, because each refresh key works once. `stale`: a key the server has just refused.
    func token(_ stale: String?) async -> Json {
        if let renewing { return await renewing.value }
        let task = Task { await renew(stale) }
        renewing = task
        return await task.value
    }

    private func renew(_ stale: String?) async -> Json {
        defer { renewing = nil }
        guard let s = session, let access = s["access"] as? String, let refresh = s["refresh"] as? String, let id = s["id"] as? String else { return ["state": "signedout"] }
        if access != stale, (s["until"] as? NSNumber)?.doubleValue ?? 0 > Double(now() + 60_000) { return ["state": "ok", "access": access, "id": id] }
        let answer = await post("/auth/v1/token?grant_type=refresh_token", nil, ["refresh_token": refresh])
        let isSame = session?["refresh"] as? String == refresh       // she may have signed out meanwhile
        guard let answer, answer.status < 500, ![408, 425, 429].contains(answer.status) else { return ["state": "offline"] }
        if 200..<300 ~= answer.status {
            guard let a = answer.data as? Json, let fresh = a["access_token"] as? String, let next = a["refresh_token"] as? String else { return ["state": "offline"] }
            guard isSame else { return ["state": "signedout"] }
            let life = (a["expires_in"] as? NSNumber)?.intValue ?? 3600
            _ = save("session", ["access": fresh, "refresh": next, "until": now() + life * 1000, "id": id])
            return ["state": "ok", "access": fresh, "id": id]
        }
        if isSame { _ = save("session", nil) }
        return ["state": "signedout"]
    }
}
