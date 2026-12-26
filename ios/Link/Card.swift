import Foundation

/// All the Watch ever gets from its iPhone. It has no login and no key, so it can only show this.
/// It knows nothing about iOS or watchOS, so it can be tested on its own (tests/ios).
struct Card: Codable, Equatable {
    enum Role: String, Codable { case none, him, her }

    var role = Role.none
    /// The day it was made for.
    var day = ""
    /// Her name, on both sides.
    var name = ""
    var mood: String?
    var text: String?
    var idea: String?
    var isDone = false
    /// Hers only: she may answer here, whom it reaches, and whether "Period started" makes sense.
    var mayAnswer = false
    var to: String?
    var mayStart = false
    var account = ""
    /// What has arrived on the iPhone from her Watch.
    var got: [String] = []

    init() {}

    /// Nil: nobody is signed in or connected any more, and the Watch forgets everything.
    init(_ plan: Plan?, done: Done?, day: String, account: String = "", got: [String] = []) {
        guard let plan else { return }
        role = plan.isHis ? .him : .her
        name = plan.name
        self.day = day
        let today = plan.days.first { $0.day == day }
        mood = today?.mood
        guard plan.isHis else {
            mayAnswer = plan.quick != nil && !account.isEmpty
            to = plan.quick?.to
            mayStart = mayAnswer && plan.quick?.period == true
            self.account = account
            self.got = got
            return
        }
        text = plan.isBare ? nil : today?.text
        idea = today?.idea
        isDone = idea.map { done?.day == day && done?.tips.contains($0) == true } ?? false
    }

    /// What may be shown on `today`. The iPhone may have been away for days, and yesterday's mood says nothing about today.
    func shown(on today: String) -> Card {
        guard role != .none, day != today else { return self }
        var fresh = Card()
        fresh.role = role
        fresh.name = name
        fresh.day = today
        if role == .him { fresh.idea = Self.neutral }
        (fresh.mayAnswer, fresh.to, fresh.mayStart, fresh.account, fresh.got) = (mayAnswer, to, mayStart, account, got)
        return fresh
    }
    static let neutral = "Ask about the best part of her day, and then one more question."

    /// A newer card arrives. If he has just marked the idea as done and the iPhone doesn't know yet, it stays done.
    func replaced(by new: Card, isPending: Bool) -> Card {
        var next = new
        if isPending, isDone, new.role == role, new.day == day, new.idea == idea { next.isDone = true }
        return next
    }

    /// The only thing the watch face shows. Never a mood: its outfit alone would give it away.
    var face: String { role == .him ? "bo-hello" : "pip-hello" }

    // MARK: On the way between iPhone and Watch

    var message: [String: Any] { ["card": (try? JSONEncoder().encode(self)) ?? Data()] }
    init?(message: [String: Any]) {
        guard let data = message["card"] as? Data, let card = try? JSONDecoder().decode(Card.self, from: data) else { return nil }
        self = card
    }
}

/// The ideas he has done today. The page keeps the same under "done".
struct Done: Codable, Equatable {
    var day: String
    var tips: [String]

    /// The Watch says that he has done one. An old message about another day changes nothing.
    static func adding(_ message: [String: Any], to old: Done?, today: String) -> Done? {
        guard let day = message["done"] as? String, let idea = message["idea"] as? String, day == today else { return nil }
        var next = old?.day == today ? old! : Done(day: today, tips: [])
        guard !next.tips.contains(idea) else { return nil }
        next.tips.append(idea)
        return next
    }
}
