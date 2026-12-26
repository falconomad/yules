import Foundation

// Tests ios/Link/Card.swift without a Watch: tests/ios/run.sh
func ok(_ truth: Bool, _ what: String) { if !truth { print("FAIL  card.swift: \(what)"); exit(1) } }

let words = "Ana is tired today. A quiet evening might be welcome."
func plan(_ role: String = "him", mood: String? = "tired", bare: Bool = false) -> Plan {
    Plan(role: role, name: "Ana", hour: 9, minute: 0, morning: true, hidden: true, bare: bare, sign: "", days: [.init(day: "2026-12-26", text: words, mood: mood, idea: role == "him" ? "Bring her some tea." : nil), .init(day: "2026-12-27", text: "x", mood: nil)], extra: [])
}
let today = "2026-12-26", card = Card(plan(), done: nil, day: today)
ok(card.role == .him && card.text == words && card.idea == "Bring her some tea." && !card.isDone, "his card is wrong")
ok(Card(plan(bare: true), done: nil, day: today).text == nil, "the words show although he hides them")

// Yules closed: the first idea is the one on the page
var closed = plan()
ok(closed.firstIdea(["cramps"], ["Tea."]) == "Tea.", "a plan from an older page has no idea")
closed.tips = ["cramps": "A warm water bottle?"]
ok(closed.firstIdea(["flirty", "cramps"], ["Tea."]) == "A warm water bottle?" && closed.firstIdea(["flirty"], ["Tea."]) == "Tea." && closed.firstIdea([], nil) == nil, "widget and page name different ideas")

// The watch face: the same picture whatever she says, and none of her words
for mood in ["happy", "tired", "irritated", "flirty", nil] { ok(Card(plan(mood: mood), done: nil, day: today).face == "bo-hello", "the watch face gives her mood away") }
ok(Card(plan("her"), done: nil, day: today).face == "pip-hello", "hers shows Bo")

// Removed or signed out: nothing is left
let gone = card.replaced(by: Card(nil, done: nil, day: today), isPending: true)
ok(gone == Card() && gone.shown(on: today) == Card(), "something stays after a removal")

// Away from the iPhone for days: no old mood, no old words, still one idea
let later = card.shown(on: "2026-12-29")
ok(later.mood == nil && later.text == nil && later.idea == Card.neutral && later.day == "2026-12-29" && !later.isDone, "an old card is shown as today's")
ok(card.shown(on: today) == card, "today's card is hidden")
ok(Card(plan("her"), done: nil, day: today).shown(on: "2026-12-29").mood == nil, "her old mood is shown as today's")

// Done on the Watch: it reaches the page once, and an older card doesn't undo it
var mine = card
mine.isDone = true
ok(mine.replaced(by: card, isPending: true).isDone && !mine.replaced(by: card, isPending: false).isDone, "done is forgotten or can't be taken back")
var other = card
other.idea = "Another one."
ok(!mine.replaced(by: other, isPending: true).isDone, "a new idea is done already")
let message = ["done": today, "idea": "Bring her some tea."]
let done = Done.adding(message, to: Done(day: "2026-12-25", tips: ["old"]), today: today)
ok(done == Done(day: today, tips: ["Bring her some tea."]), "done doesn't arrive")
ok(Done.adding(message, to: done, today: today) == nil && Done.adding(message, to: nil, today: "2026-12-27") == nil && Done.adding([:], to: nil, today: today) == nil, "a repeated, old or broken message changes something")
ok(Card(plan(), done: done, day: today).isDone, "the iPhone forgets it")

ok(Card(message: card.message) == card && Card(message: ["card": Data("x".utf8)]) == nil, "it changes on the way")
print("ok    card.swift")

// MARK: Her Watch

/// Her iPhone: its list, what it has taken over, and a server that applies every ID once, the latest edit winning.
final class Home {
    var kept: [String: Any] = ["session": ["access": "a", "refresh": "r", "until": 9_000_000_000_000_000, "id": "u1"]]
    var clock = 1_000_000, isFull = false, isOnline = true
    var got: [String] = [], account = "A", shows: String?
    var ids: Set<String> = [], day: [String: (mood: String?, at: Int)] = [:], periods: Set<String> = [], told = 0
    lazy var outbox = Outbox(load: { self.kept[$0] }, save: { key, value in if self.isFull { return false }; self.kept[key] = value; return true }, post: { path, _, body in
        if !self.isOnline { return nil }
        if path.contains("tell") { self.told += 1; return (200, ["state": "sent"]) }
        let all = body["p_changes"] as! [[String: Any]]
        for c in all where self.ids.insert(c["id"] as! String).inserted {
            if c["do"] as! String == "log" {
                let d = c["day"] as! String, at = c["at"] as! Int
                if at >= self.day[d]?.at ?? 0 { self.day[d] = ((c["set"] as! [String: Any])["mood"] as? String, at) }
            } else if c["do"] as! String == "period" { self.periods.insert(c["start"] as! String) } else { self.periods.remove(c["start"] as! String) }
        }
        return (200, all.map { ["id": $0["id"]!, "state": "ok"] })
    }, now: { self.clock }, today: { "2026-12-26" })
    var box: [[String: Any]] { kept["outbox"] as? [[String: Any]] ?? [] }
    /// The list arrives, and the answer goes back.
    func hears(_ wrist: Wrist) async -> [String] {
        let on = Wrist(message: wrist.message(version: 1))!
        if let all = await outbox.take(on, account: account, got: got, tell: true) {
            var new = on
            new.list.removeAll { got.contains($0.state) }
            shows = new.added(to: { var c = Card(); c.day = "2026-12-26"; c.mood = shows; return c }(), now: clock).mood
            got = all
        }
        return got
    }
}
var hers = Card(plan("her", mood: nil), done: nil, day: today, account: "A")
hers.mayAnswer = true

// A day offline: everything waits, and arrives once however often it is sent
do {
    let home = Home()
    var wrist = Wrist()
    ok(wrist.tap("tired", card: hers, day: today, now: home.clock) != nil && wrist.tap("tired", card: hers, day: today, now: home.clock + 200) == nil, "a double tap counts twice")
    ok(wrist.tap(nil, card: hers, day: today, now: home.clock + 300) != nil && wrist.tap(nil, card: hers, day: today, now: home.clock + 400) == nil, "the period starts twice")
    ok(wrist.added(to: hers, now: home.clock).mood == "tired", "the Watch forgets her answer while it waits")
    home.clock += 86_400_000
    wrist = try! JSONDecoder().decode(Wrist.self, from: JSONEncoder().encode(wrist))      // the Watch was restarted
    wrist.forget([], now: home.clock)
    ok(wrist.list.count == 2, "something is lost before the iPhone has it")
    for _ in 1...3 { _ = await home.hears(wrist) }
    _ = await home.outbox.sync()
    _ = await home.hears(wrist)
    _ = await home.outbox.sync()
    ok(home.ids.count == 2 && home.day[today]?.mood == "tired" && home.periods == [today] && home.box.isEmpty && home.told == 1, "it doesn't arrive exactly once")
    wrist.forget(home.got, now: home.clock)
    ok(wrist.list.isEmpty, "the Watch never lets go of it")
    // A new iPhone doesn't know what the old one had taken over. The server does.
    var again = Wrist()
    _ = again.tap("happy", card: hers, day: today, now: home.clock + 1)
    _ = await home.hears(again); home.clock += 20_000; _ = await home.outbox.sync()
    home.got = []
    _ = await home.hears(again); _ = await home.outbox.sync()
    ok(home.ids.count == 3 && home.day[today]?.mood == "happy", "a new iPhone applies it twice")
}
// Taken back: before it is sent, after it is sent, and before the iPhone heard of it at all
for how in ["before", "after", "never"] {
    let home = Home()
    var wrist = Wrist()
    _ = wrist.tap("happy", card: hers, day: today, now: home.clock)
    _ = wrist.tap("tired", card: hers, day: today, now: home.clock + 1000)
    if how != "never" { _ = await home.hears(wrist) }
    _ = await home.outbox.sync()
    ok(home.ids.isEmpty, "it is sent before she could take it back")
    ok(wrist.undo(home.clock + 5000) && wrist.added(to: hers, now: home.clock).mood == nil && !wrist.undo(home.clock + 5001), how + ": it can't be taken back")
    if how == "after" { home.clock += 11_000; _ = await home.outbox.sync(); ok(home.day[today]?.mood == "tired", "it isn't sent") }
    _ = await home.hears(wrist); _ = await home.hears(wrist)
    home.clock += 11_000
    _ = await home.outbox.sync()
    ok(home.day[today]?.mood == nil && home.box.isEmpty, how + ": what she took back stays")
    ok(home.ids.count == (how == "after" ? 4 : 0), how + ": wrong number of changes \(home.ids.count)")
    wrist.forget(home.got, now: home.clock)
    ok(wrist.list.isEmpty, how + ": the Watch keeps it")
}
do {
    let home = Home()
    var wrist = Wrist()
    _ = wrist.tap(nil, card: hers, day: today, now: home.clock)
    _ = await home.hears(wrist)
    home.clock += 10_001
    ok(!wrist.undo(home.clock) && wrist.open(home.clock) == nil, "undo is offered too long")
    // Full phone: the Watch keeps it. Somebody else signed in: it isn't theirs.
    let full = Home(); full.isFull = true
    ok(await full.hears(wrist).isEmpty, "a full iPhone says it has it")
    let other = Home(); other.account = "B"
    ok(await other.hears(wrist).isEmpty && other.box.isEmpty, "her answer lands in another account")
    let out = Home(); out.kept["session"] = nil
    ok(await out.hears(wrist).isEmpty && out.box.isEmpty, "it is taken over after signing out")
}
// The first answer has gone out, the second is taken back late: the first one comes back, not the one before it.
do {
    let home = Home()
    var wrist = Wrist()
    _ = wrist.tap("happy", card: hers, day: today, now: home.clock)
    _ = wrist.tap("tired", card: hers, day: today, now: home.clock + 9000)
    _ = await home.hears(wrist)
    _ = wrist.undo(home.clock + 12_000)
    home.clock += 30_000
    _ = await home.outbox.sync()
    _ = await home.hears(wrist); _ = await home.outbox.sync()
    ok(home.day[today]?.mood == "happy", "taking back a change loses the answer before it")
}
// 1,000 days of a Watch that comes and goes
for _ in 1...1000 {
    let home = Home()
    var wrist = Wrist(), want: String?, late: [Wrist] = []
    for _ in 0..<Int.random(in: 1...6) {
        let mood = ["happy", "tired", "calm"].randomElement()!
        if wrist.tap(mood, card: wrist.added(to: { var c = hers; c.mood = home.shows; return c }(), now: home.clock), day: today, now: home.clock) != nil {
            let before = want
            want = mood
            if Bool.random() { _ = await home.hears(wrist) }
            home.clock += Int.random(in: 0...12_000)
            if Bool.random(), wrist.undo(home.clock) { want = before }
        }
        home.isOnline = Bool.random()
        late.append(wrist)
        if Bool.random() { wrist.forget(await home.hears(wrist), now: home.clock) }
        _ = await home.outbox.sync()
        home.clock += Int.random(in: 10_001...60_000)
    }
    home.isOnline = true
    _ = await home.hears(wrist); _ = await home.outbox.sync()
    wrist.forget(home.got, now: home.clock)
    ok(home.day[today]?.mood == want && home.shows == want && wrist.list.isEmpty && home.box.isEmpty, "a day ends with \(home.day[today]?.mood ?? "nothing") instead of \(want ?? "nothing")")
}
print("ok    wrist.swift (1000 days)")
