import Foundation

// Tests ios/Link/Lock.swift, the rule of the privacy lock.
func ok(_ truth: Bool, _ what: String) { if !truth { print("FAIL  lock.swift: \(what)"); exit(1) } }
let start = Date(timeIntervalSince1970: 1_800_000_000)
func at(_ seconds: Double) -> Date { start + seconds }

var lock = Lock()
ok(!lock.enter(at: at(0), isWanted: true), "it opens without asking")
lock.leave(at: at(1))
ok(!lock.enter(at: at(2), isWanted: true), "leaving a shut lock and coming back opens it")
lock.open()
lock.leave(at: at(10))
ok(lock.enter(at: at(20), isWanted: true), "a quick look elsewhere asks again")
lock.leave(at: at(30))
ok(!lock.enter(at: at(45), isWanted: true), "it stays open after 15 seconds")
lock.leave(at: at(46))
ok(!lock.enter(at: at(47), isWanted: true), "it opens although the answer never came")
lock.open()
lock.leave(at: at(100))
ok(!lock.enter(at: at(50), isWanted: true), "a clock turned back opens it")
ok(lock.enter(at: at(60), isWanted: false), "it asks although she has no lock")
ok(lock.enter(at: at(61), isWanted: true), "switching the lock on shuts her out")
lock.leave(at: at(62))
lock.leave(at: at(70))
ok(!lock.enter(at: at(78), isWanted: true), "leaving twice makes the time longer")
print("ok    lock.swift")
