import XCTest

/// Runs the real iPhone app on a simulated iPhone: signs in, taps around at random, turns it, leaves it and comes back. See tests/phones/ios.sh.
@MainActor
final class Taps: XCTestCase {
    private let app = XCUIApplication(bundleIdentifier: "com.falconomad.yules")
    private let iOS = XCUIApplication(bundleIdentifier: "com.apple.springboard")
    private var seed: UInt64 = 7

    override func setUp() async throws {
        continueAfterFailure = false
        app.launch()
    }

    private func random() -> Double { seed = seed &* 6364136223846793005 &+ 1442695040888963407; return Double(seed >> 33) / Double(1 << 31) }
    private func picture(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
    private func tap(_ name: String, wait: Double = 15) {
        let button = app.buttons[name].firstMatch
        if !button.waitForExistence(timeout: wait) { picture("missing " + name); XCTFail("There is no “\(name)”:\n" + app.debugDescription) }
        button.tap()
    }
    private func write(_ text: String, into field: XCUIElement) {
        XCTAssert(field.waitForExistence(timeout: 10), "There is no field:\n" + app.debugDescription)
        field.tap()
        field.typeText(text)
    }
    /// iOS asks about notifications, passwords and the new icon.
    private func answerSystem() {
        for name in ["Allow", "Not Now", "OK", "Cancel"] where iOS.buttons[name].exists { iOS.buttons[name].tap() }
    }

    private func tapAround(_ times: Int, _ who: String) {
        for i in 1...times {
            if app.state != .runningForeground {
                XCTAssertNotEqual(app.state, .notRunning, "The app has crashed after \(i) taps")
                answerSystem()
                app.activate()
            }
            let place = app.coordinate(withNormalizedOffset: CGVector(dx: 0.04 + random() * 0.92, dy: 0.07 + random() * 0.87))
            switch random() {
            case ..<0.04:
                XCUIDevice.shared.press(.home)
                XCTAssertNotEqual(app.state, .notRunning, "The app has crashed after \(i) taps")
                app.activate()
            case ..<0.07: XCUIDevice.shared.orientation = [.portrait, .landscapeLeft][Int(random() * 2)]
            case ..<0.17: place.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: random(), dy: random())))
            default: place.tap()
            }
            if i % 40 == 0 { answerSystem(); picture("\(who) \(i)") }
        }
        XCUIDevice.shared.orientation = .portrait
        XCTAssertNotEqual(app.state, .notRunning, "The app has crashed")
    }

    /// Without this, tapping around on the welcome page would pass as well.
    private func inside(_ who: String) {
        for _ in 1...10 where !app.buttons["Settings"].exists { sleep(2); answerSystem() }
        picture(who)
        XCTAssert(app.buttons["Settings"].exists, "\(who) never got in:\n" + app.debugDescription)
    }

    /// Closed and opened again, something has to be there within some seconds, every time.
    private func openAgain() {
        for i in 1...6 {
            app.terminate()
            app.launch()
            if !app.webViews.buttons.firstMatch.waitForExistence(timeout: 30) { picture("empty \(i)"); XCTFail("There is no page after opening it \(i) times:\n" + app.debugDescription) }
        }
        picture("opened again")
    }

    func testHer() {
        picture("welcome")
        tap("I track my cycle", wait: 40)
        tap("I already have an account")
        write("ana@example.com", into: app.textFields.firstMatch)
        write("longenough", into: app.secureTextFields.firstMatch)
        tap("Sign in")
        for _ in 1...4 where app.buttons["Sign in"].exists { sleep(4); answerSystem(); if app.buttons["Sign in"].exists { app.buttons["Sign in"].tap() } }      // the connection is bad
        inside("her")
        tapAround(160, "her")
        openAgain()
    }

    func testHim() {
        tap("I have a secret code", wait: 40)
        write("Tom", into: app.textFields.element(boundBy: 0))
        write("ABCDE12345", into: app.textFields.element(boundBy: 1))
        for _ in 1...6 where app.buttons["Let me in"].exists { app.buttons["Let me in"].tap(); sleep(3) }    // the connection is bad, and three in ten codes are wrong
        inside("him")
        tapAround(120, "him")
        openAgain()
    }
}
