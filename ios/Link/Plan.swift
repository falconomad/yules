import Foundation

/// What the page worked out for the coming days. Notifications and widgets are made from it.
struct Plan: Codable, Equatable {
    struct Day: Codable, Equatable {
        var day: String
        var text: String?
        var mood: String?
        /// One small idea for him, only for today.
        var idea: String?
    }
    struct Extra: Codable, Equatable {
        var day: String
        var hour: Int
        var minute: Int?
        var text: String
    }
    /// Comes back every day at the same time, even if the app is never opened.
    struct Daily: Codable, Equatable {
        var id: String
        var hour: Int
        var minute: Int
        var text: String
    }
    /// She can answer with one tap. `to`: who sees it. `period`: a new one could have started.
    struct Ask: Codable, Equatable { var to: String?; var period: Bool? }
    /// "her" or "him"
    var role: String
    /// Her name, on both phones.
    var name: String
    var hour: Int
    var minute: Int?
    /// False: no message in the morning. The widget still shows it.
    var morning: Bool?
    /// Keeps the words out of notifications. On until the person wants them there.
    var hidden: Bool
    /// Keeps the words out of widgets too. Only if the person asked for it. Plans from before this existed don't have it.
    var bare: Bool?
    /// Changes whenever her mood does. Only used on his phone.
    var sign: String
    var days: [Day]
    var extra: [Extra]
    var daily: [Daily]?
    var quick: Ask?
    /// Until when her tap can be taken back, in milliseconds. Written by the phone, never by the page.
    var held: Int?
    /// His phone only: what may help with each body sign. From the page, so that the words are kept in one place.
    var tips: [String: String]?

    /// Today's first idea, the same as on the page: a sign she shares comes before the ideas from the server.
    func firstIdea(_ symptoms: [String], _ ideas: [String]?) -> String? { symptoms.lazy.compactMap { tips?[$0] }.first ?? ideas?.first }
    var isHis: Bool { role == "him" }
    var isBare: Bool { bare ?? hidden }
    /// She can be asked how she is.
    func asks(_ day: Day?) -> Bool { !isHis && quick != nil && day?.mood == nil }
    var today: Day? { on(.now) }
    func on(_ date: Date) -> Day? {
        let key = Self.key(date)
        return days.first { $0.day == key }
    }

    static func key(_ date: Date) -> String {
        let c = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }
    static func parts(_ key: String, hour: Int, minute: Int) -> DateComponents? {
        let n = key.split(separator: "-").compactMap { Int($0) }
        guard n.count == 3 else { return nil }
        return DateComponents(calendar: Calendar(identifier: .gregorian), year: n[0], month: n[1], day: n[2], hour: hour, minute: minute)
    }
}
