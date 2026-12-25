import Foundation

// Tests ios/Yules/Outbox.swift without an iPhone: tests/ios/run.sh. The same stories as in tests/web and in OutboxTest.kt.
typealias Json = [String: Any]

func text(_ value: Any) -> String { String(decoding: try! JSONSerialization.data(withJSONObject: value, options: [.fragmentsAllowed, .sortedKeys]), as: UTF8.self) }
func ok(_ truth: Bool, _ what: String) { if !truth { print("FAIL  outbox.swift: \(what)"); exit(1) } }

/// Stands for everything that happens one after the other: the phone's storage and the server's table.
let turn = NSRecursiveLock()
func inTurn<T>(_ how: () -> T) -> T { turn.lock(); defer { turn.unlock() }; return how() }

/// A phone's storage. A closed app can no longer write to it.
final class Disk {
    private var kept: [String: String] = [:]
    var isFull = false
    func load(_ key: String) -> Any? { inTurn { kept[key] }.flatMap { try? JSONSerialization.jsonObject(with: Data($0.utf8), options: .fragmentsAllowed) } }
    func save(_ key: String, _ value: Any?) -> Bool {
        if isFull { return false }
        inTurn { kept[key] = value.map(text) }
        return true
    }
    var box: [Json] { load("outbox") as? [Json] ?? [] }
}
final class Life { var isOn = true; func end() { inTurn { isOn = false } } }

/// A server that applies every ID once.
final class Desk {
    var arrived: [String: Int] = [:]
    func apply(_ body: Json) -> [Json] { inTurn {
        (body["p_changes"] as! [Json]).map { change in
            let id = change["id"] as! String
            if arrived[id] == nil { arrived[id] = 1 }
            return ["id": id, "state": "ok"]
        }
    } }
}

let session: Json = ["access": "a", "refresh": "r", "until": 9_000_000_000_000_000, "id": "u1"]
func entry(_ id: String, _ more: Json = [:]) -> Json { (["id": id, "do": "log", "at": 1, "day": "2026-12-25", "who": "u1", "set": ["note": "“my words” 👋", "weight": 61.5, "mood": NSNull()]] as Json).merging(more) { $1 } }
func open(_ disk: Disk, _ life: Life = Life(), _ post: @escaping Outbox.Post) -> Outbox {
    Outbox(load: { disk.load($0) }, save: { key, value in inTurn { life.isOn && disk.save(key, value) } }, post: post, now: { 1000 }, today: { "2026-12-25" })
}
func fresh(_ box: [Json] = [entry("1")], _ session: Json? = session) -> Disk { let d = Disk(); _ = d.save("session", session); _ = d.save("outbox", box); return d }

// Faults keep the entry, exactly as it was
for status in [400, 404, 408, 425, 429, 500, 503] {
    let disk = fresh(), desk = Desk()
    var isIll = true
    let outbox = open(disk) { _, _, body in isIll ? (status, nil) : (200, desk.apply(body)) }
    var r = await outbox.sync()
    ok(r["state"] as? String == "offline" && text(disk.box) == text([entry("1")]), "an entry is lost or changed after \(status)")
    isIll = false
    r = await outbox.sync()
    ok(r["state"] as? String == "ok" && disk.box.isEmpty && desk.arrived["1"] == 1, "it is not sent later")
}
// A refused one stays, is left alone, and may try again
do {
    let disk = fresh([entry("1"), entry("2"), entry("3", ["who": "u2"]), ["do": "log", "who": "u1"]])
    var isStrict = true, calls = 0
    let outbox = open(disk) { _, _, body in calls += 1; return (200, (body["p_changes"] as! [Json]).map { ["id": $0["id"]!, "state": isStrict && $0["id"] as? String == "1" ? "rejected" : "ok"] }) }
    _ = await outbox.sync(); _ = await outbox.sync()
    ok(calls == 1 && disk.box.count == 3 && disk.box[0]["no"] as? Bool == true, "a refused entry is lost or sent again: \(text(disk.box))")
    isStrict = false
    _ = await outbox.queue(["again": ["1"]]); _ = await outbox.sync()
    ok(disk.box.count == 2, "it can't try again")
    _ = await outbox.queue(["drop": "old", "add": [entry("4")]])
    ok(disk.box.compactMap { $0["id"] as? String } == ["3", "4"], "old entries stay")
    _ = await outbox.queue(["drop": ["4"]]); ok(disk.box.count == 1, "one can't be dropped")
    _ = await outbox.queue(["drop": "all"]); ok(disk.box.isEmpty, "all can't be dropped")
    disk.isFull = true
    let full = await outbox.queue(["add": [entry("5")]]); ok(full == nil, "a full phone says it was saved")
}
// Her login
do {
    let next: Json = ["access_token": "new", "refresh_token": "r2", "expires_in": 3600]
    var status = 503, renewed = 0
    let old = session.merging(["until": 0]) { $1 }, disk = fresh([entry("1", ["tell": true])], old)
    var outbox = open(disk) { path, token, body in
        if path.contains("refresh_token") { renewed += 1; return (status, status == 200 ? next : nil) }
        if path.contains("tell-partner") { return (200, ["state": "sent"]) }
        return token == "new" ? (200, Desk().apply(body)) : (401, nil)
    }
    var r = await outbox.sync()
    ok(r["state"] as? String == "offline" && disk.load("session") != nil, "a fault signs her out")
    status = 200
    let phone = outbox
    async let one = phone.token(nil), two = phone.token(nil)
    let keys = await [one, two]
    ok(renewed == 2 && keys.allSatisfy { $0["access"] as? String == "new" }, "her login is renewed twice at once")
    r = await outbox.sync()
    ok(r["told"] as? String == "sent" && disk.box.isEmpty, "his phone is not told")
    // the key is refused although it looks good
    _ = disk.save("session", session); _ = disk.save("outbox", [entry("2")])
    r = await outbox.sync(); ok(r["state"] as? String == "ok", "a key that ran out early is not renewed")
    status = 400
    _ = disk.save("session", old); _ = disk.save("outbox", [entry("3")])
    r = await outbox.sync()
    ok(r["state"] as? String == "signedout" && disk.load("session") == nil && disk.box.count == 1, "the end of her login is handled wrongly")
    // she signs out while it is renewed
    _ = disk.save("session", old)
    outbox = open(disk) { _, _, _ in _ = disk.save("session", nil); return (200, next) }
    r = await outbox.token(nil); ok(r["state"] as? String == "signedout" && disk.load("session") == nil, "she is signed in again by herself")
}
// 1,000 bad connections, with the app closed halfway
var entries = 0, closed = 0
for run in 1...1000 {
    let disk = fresh([]), desk = Desk()
    var isGood = false, ids: [String] = [], life = Life()
    let post: Outbox.Post = { _, _, body in
        await Task.yield()
        let luck = isGood ? 1 : Double.random(in: 0..<1)
        if luck < 0.25 { return nil }
        if luck < 0.35 { return (503, nil) }
        let answer = desk.apply(body)
        await Task.yield()
        return luck < 0.6 ? nil : (200, answer)
    }
    var outbox = open(disk, life, post)
    for _ in 0..<Int.random(in: 2...8) {
        let id = UUID().uuidString.lowercased()
        ids.append(id); entries += 1
        let box = await outbox.queue(["add": [entry(id)]])
        ok(box?.contains { $0["id"] as? String == id } == true, "an entry was not saved")
        if Bool.random() {
            let now = outbox, round = Task { await now.sync() }
            if Bool.random() {
                for _ in 0..<Int.random(in: 0...6) { await Task.yield() }
                life.end(); life = Life(); closed += 1
                outbox = open(disk, life, post)
            } else if Bool.random() { _ = await round.value }
        }
    }
    isGood = true
    _ = await outbox.sync(); _ = await outbox.sync()
    ok(disk.box.isEmpty && Set(desk.arrived.keys) == Set(ids), "run \(run): \(ids.count) written, \(desk.arrived.count) arrived, \(disk.box.count) waiting")
}
print("ok    outbox.swift (1000 runs, \(entries) entries, app closed \(closed) times)")
