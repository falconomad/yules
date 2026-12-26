import Foundation

/// Something she tapped on her Watch. It stays there until the iPhone has said that it has it.
struct Wish: Codable, Equatable {
    var id: String
    /// Whose it is. Not her login, only a mark to compare.
    var account: String
    var day: String
    /// Milliseconds. `hold`: until when she can take it back.
    var at: Int
    var hold: Int
    /// A mood, or nil if her period has started.
    var mood: String?
    /// What was written down before.
    var was: String?
    /// When she took it back, and the ID for undoing it if it has already been sent.
    var undoneAt: Int?
    var undoID: String

    var state: String { id + (undoneAt == nil ? "+" : "-") }
}

/// Everything that waits on her Watch. The whole list travels each time, so nothing can get lost or arrive in the wrong order.
/// It knows nothing about watchOS, so it can be tested on its own (tests/ios).
struct Wrist: Codable, Equatable {
    static let grace = 10_000

    var list: [Wish] = []

    /// Nil: a double tap. Another face in time changes the answer.
    mutating func tap(_ mood: String?, card: Card, day: String, now: Int) -> Wish? {
        let mine = list.last { $0.day == day && $0.undoneAt == nil && ($0.mood == nil) == (mood == nil) }
        if mood == nil ? mine != nil : (mine?.mood ?? card.mood) == mood { return nil }
        let wish = Wish(id: UUID().uuidString.lowercased(), account: card.account, day: day, at: max(now, (list.map(\.at).max() ?? 0) + 1), hold: now + Self.grace,
                        mood: mood, was: mine?.mood ?? card.mood, undoID: UUID().uuidString.lowercased())
        list.append(wish)
        return wish
    }

    func open(_ now: Int) -> Wish? { list.last.flatMap { $0.undoneAt == nil && $0.hold > now && $0.hold - now <= Self.grace ? $0 : nil } }

    /// Takes back the last tap, and with it every tap she had changed within the same ten seconds.
    mutating func undo(_ now: Int) -> Bool {
        guard let last = open(now) else { return false }
        let all = list.indices.filter { list[$0].undoneAt == nil && list[$0].hold > now && list[$0].day == last.day && (list[$0].mood == nil) == (last.mood == nil) }
        let was = list[all[0]].was          // what was there before the first of them
        for i in all { list[i].undoneAt = max(now, last.at + 1); list[i].was = was }
        return true
    }

    /// The iPhone has these. A tap stays here as long as it can be taken back.
    mutating func forget(_ got: [String], now: Int) { list.removeAll { got.contains($0.state) && ($0.undoneAt != nil || $0.hold <= now || $0.hold - now > Self.grace) } }

    /// Her card, with what the iPhone doesn't know yet.
    func added(to card: Card, now: Int) -> Card {
        var next = card
        if let undone = list.last(where: { $0.day == card.day && $0.mood != nil && $0.undoneAt != nil }) { next.mood = undone.was }
        if let mine = list.last(where: { $0.day == card.day && $0.mood != nil && $0.undoneAt == nil }) { next.mood = mine.mood }
        if list.contains(where: { $0.mood == nil && $0.undoneAt == nil }) { next.mayStart = false }
        return next
    }

    /// `version` lets the iPhone skip an older list that arrives late.
    func message(version: Int) -> [String: Any] { ["wrist": (try? JSONEncoder().encode(self)) ?? Data(), "version": version] }
    init() {}
    init?(message: [String: Any]) {
        guard let data = message["wrist"] as? Data, let wrist = try? JSONDecoder().decode(Wrist.self, from: data) else { return nil }
        self = wrist
    }
}
