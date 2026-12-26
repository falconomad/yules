import Foundation

/// When the privacy lock opens by itself, and when it asks. It knows nothing about iOS, so it can be tested on its own (tests/ios).
struct Lock {
    /// A quick look at another app needs no new check.
    static let grace: TimeInterval = 15

    /// She has shown who she is, and hasn't been away for long since.
    private(set) var isOpen = false
    private var left: Date?

    mutating func open() { isOpen = true; left = nil }

    /// Leaving a closed door must not count: otherwise closing the app and opening it again would be the key.
    mutating func leave(at now: Date) { if isOpen { left = left ?? now } }

    /// True: come in. False: ask first.
    mutating func enter(at now: Date, isWanted: Bool) -> Bool {
        // Without a lock she is inside, also when she switches it on a moment later.
        guard isWanted else { open(); return true }
        // A clock that was turned back doesn't open it either.
        if let left, !(0..<Self.grace ~= now.timeIntervalSince(left)) { isOpen = false }
        left = nil
        return isOpen
    }
}
