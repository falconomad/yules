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
