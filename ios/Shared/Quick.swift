import AppIntents
import UserNotifications

/// The answers she can give with one tap, in the order of the page.
enum Quick {
    static let moods = ["happy", "energetic", "calm", "sensitive", "irritated", "tired"]
    static let names = ["happy": "Happy", "energetic": "Buzzing", "calm": "Mellow", "sensitive": "Tender", "irritated": "Grumpy", "tired": "Tired", "flirty": "Flirty"]
    static let undo = "undo"

    /// Set by the app when it starts, also in the background: a mood or `undo`, and whether it came from a notification.
    /// Only the app writes things down. Two programs with one login and one list would get in each other's way.
    nonisolated(unsafe) static var answer: ((_ what: String, _ fromNews: Bool) async -> Void)?

    /// What a notification offers. With Yules locked, iOS asks for her face or code first.
    static func prepare(isLocked: Bool) {
        let how: UNNotificationActionOptions = isLocked ? .authenticationRequired : []
        UNUserNotificationCenter.current().setNotificationCategories([
            UNNotificationCategory(identifier: "ask", actions: moods.map { UNNotificationAction(identifier: $0, title: names[$0] ?? $0, options: how) }, intentIdentifiers: []),
            UNNotificationCategory(identifier: "saved", actions: [UNNotificationAction(identifier: undo, title: "Undo", options: how)], intentIdentifiers: []),
        ])
    }
}

/// A tap on a face, or on "Undo", in the widget. iOS runs intents of this kind inside the app, without opening it.
struct AnswerIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "How are you today?"
    static let isDiscoverable = false

    @Parameter(title: "Answer") var what: String

    init() {}
    init(_ what: String) { self.what = what }

    func perform() async throws -> some IntentResult {
        await Quick.answer?(what, false)
        return .result()
    }
}
