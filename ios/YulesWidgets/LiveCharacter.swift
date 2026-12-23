import AppIntents
import SwiftUI
import UIKit
import WidgetKit

// How Pip and Bo move in a widget, the same way as the characters of [k]Weather
//
// A widget is a still picture. Only one thing in it lives by itself: a clock (`Text(date, style: .timer)`), which iOS
// redraws every second. So here the clocks have special fonts, in which some digits are a full square and all others are
// nothing. Such a clock is a shutter that opens and closes on time, without waking up the app.
//
//   once in 20 seconds   a tiny sway of about one degree that takes two seconds
//   once in 10 seconds   a blink. Whoever has the eyes closed peeks instead, once in 20
//
// There is one picture of each character. The sway shows the same one again, which costs no memory, and a blink adds a
// small picture of the eyes. iOS doesn't move all clocks at exactly the same moment, so every picture stays until the
// next one has surely arrived.

private let overlap = 0.012

/// Made together with the pictures, by the shader in web/index.html.
private enum Eyes {
    static let stage = 480.0
    static let place: [String: CGRect] = [
        "pip-hello": CGRect(x: 193, y: 254, width: 103, height: 43),
        "pip-happy": CGRect(x: 193, y: 254, width: 103, height: 43),
        "pip-energetic": CGRect(x: 193, y: 254, width: 103, height: 43),
        "pip-calm": CGRect(x: 193, y: 254, width: 103, height: 43),
        "pip-sensitive": CGRect(x: 194, y: 252, width: 103, height: 47),
        "pip-irritated": CGRect(x: 193, y: 254, width: 103, height: 43),
        "pip-tired": CGRect(x: 193, y: 254, width: 103, height: 43),
        "pip-flirty": CGRect(x: 130, y: 212, width: 215, height: 154),
        "bo-hello": CGRect(x: 200, y: 236, width: 90, height: 42),
        "bo-happy": CGRect(x: 197, y: 236, width: 96, height: 42),
        "bo-energetic": CGRect(x: 200, y: 236, width: 90, height: 42),
        "bo-calm": CGRect(x: 200, y: 236, width: 90, height: 42),
        "bo-sensitive": CGRect(x: 200, y: 236, width: 90, height: 42),
        "bo-irritated": CGRect(x: 198, y: 234, width: 93, height: 46),
        "bo-tired": CGRect(x: 200, y: 236, width: 90, height: 42),
        "bo-flirty": CGRect(x: 197, y: 236, width: 96, height: 42),
    ]
    /// Laughing, asleep or behind sunglasses: they open the eyes for a moment.
    static let peeks: Set<String> = ["pip-happy", "pip-tired", "pip-flirty", "bo-happy", "bo-flirty"]
}

private enum Sway {
    static let levels = 3, degrees = 1.1, length = 2.0

    private static func smooth(_ a: Double, _ b: Double, _ t: Double) -> Double {
        let x = min(1, max(0, (t - a) / (b - a)))
        return x * x * (3 - 2 * x)
    }

    /// How far it leans, from -1 to 1. It starts and stops softly, and the way back is a little smaller.
    static func pose(_ t: Double) -> Double {
        if t < 0.60 { return smooth(0, 0.60, t) }
        if t < 1.30 { return 1 - 1.67 * smooth(0.60, 1.30, t) }
        return -0.67 * (1 - smooth(1.30, 2.0, t))
    }

    struct Moment: Identifiable {
        var id: Int, level: Int, start: Double, lasts: Double
        var angle: Double { Sway.degrees * Double(level) / Double(Sway.levels) }
    }

    static let moments: [Moment] = {
        var found: [Moment] = [], start = 0.0, level = 0
        let ticks = 1000
        for i in 1...ticks {
            let t = length * Double(i) / Double(ticks), now = i == ticks ? Int.max : Int((pose(t) * Double(levels)).rounded())
            if now != level {
                // The very last one waits a little longer, until the still picture is back.
                found.append(Moment(id: found.count, level: level, start: start, lasts: t - start + (i == ticks ? overlap : 0)))
                start = t
                level = now
            }
        }
        return found
    }()
}

private enum Shutter: String {
    case once = "KWShutterOnce-Regular"      // open for one second in ten
    case rest = "KWShutterRest-Regular"      // open from two to nine
    case even = "KWShutterEven-Regular"      // open at 0, 2, 4, 6 and 8

    /// Without these fonts iOS would show real digits. Then the characters hold still instead.
    static let areReady = [Shutter.once, .rest, .even].allSatisfy { UIFont(name: $0.rawValue, size: 12)?.fontName == $0.rawValue }
}

/// One clock as a shutter. It counts from `start`, which must be in the past.
private struct Blade: View {
    var shutter: Shutter
    var start: Date
    /// Looks at the tens of the seconds and not at the last digit.
    var readsTens = false

    var body: some View {
        GeometryReader { box in
            let side = max(box.size.width, box.size.height)
            // Room for eight digits, pushed to the side so that only the wanted one covers the picture.
            Text(start, style: .timer)
                .font(.custom(shutter.rawValue, fixedSize: side))
                // Nothing from outside may touch this font: a rounded design or a weight would replace it.
                .fontDesign(nil)
                .fontWeight(nil)
                .dynamicTypeSize(.large)
                .lineLimit(1)
                .multilineTextAlignment(.trailing)
                .frame(width: side * 8, height: side, alignment: .trailing)
                .offset(x: -side * (readsTens ? 6 : 7))
        }
        .clipped()
    }
}

private extension View {
    /// Visible for less than a second, `at` seconds after the clock began, and again every ten seconds.
    func flash(_ clock: Date, at: Double, lasts: Double) -> some View {
        mask { Blade(shutter: .once, start: clock + at) }
            .mask { Blade(shutter: .once, start: clock + at + lasts + overlap - 1) }
    }

    /// Visible in every other round of ten seconds.
    func everyOtherTime(_ clock: Date) -> some View { mask { Blade(shutter: .even, start: clock, readsTens: true) } }
}

struct LiveCharacter: View {
    @Environment(\.isLuminanceReduced) private var isDimmed
    @Environment(\.accessibilityReduceMotion) private var calm
    /// Like "bo-happy".
    var name: String
    /// When the round of twenty seconds began. It has to be in the past.
    var clock: Date
    var isLive: Bool

    var body: some View {
        // Everything is square, so that the shutters fit exactly.
        ZStack {
            if isLive && !isDimmed && !calm && Shutter.areReady {
                ZStack {
                    picture
                    if Eyes.peeks.contains(name) { blink(lid: 0.12, hold: 0.75).everyOtherTime(clock - 10) } else { blink(lid: 0.06, hold: 0.10) }
                }
                // Hidden during the first two of twenty seconds. It leaves a little late, when the sway has begun.
                .mask {
                    ZStack {
                        Blade(shutter: .rest, start: clock + overlap)
                        Blade(shutter: .even, start: clock + overlap - 10, readsTens: true)
                    }
                }
                ZStack {
                    ForEach(Sway.moments) { m in
                        picture.rotationEffect(.degrees(m.angle), anchor: UnitPoint(x: 0.5, y: 0.9)).flash(clock, at: m.start, lasts: m.lasts)
                    }
                }
                .everyOtherTime(clock)
            } else {
                picture
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .unredacted()
        .accessibilityHidden(true)
    }

    private var picture: some View { Image(name).resizable().widgetAccentedRenderingMode(.fullColor).aspectRatio(1, contentMode: .fit) }

    private func blink(lid: Double, hold: Double) -> some View {
        let start = 5.3
        return ZStack {
            eyes("-half", at: start, lasts: lid)
            eyes("-shut", at: start + lid, lasts: hold)
            eyes("-half", at: start + lid + hold, lasts: lid)
        }
    }

    private func eyes(_ state: String, at start: Double, lasts: Double) -> some View {
        GeometryReader { stage in
            let unit = stage.size.width / Eyes.stage, box = Eyes.place[name] ?? .zero
            Image(name + state)
                .resizable()
                .widgetAccentedRenderingMode(.fullColor)
                .frame(width: box.width * unit, height: box.height * unit)
                .flash(clock, at: start, lasts: lasts)
                .position(x: box.midX * unit, y: box.midY * unit)
        }
    }
}

/// A tap on the character: it wiggles at once, and the widget asks how she is right now. The app stays closed.
struct TickleIntent: AppIntent {
    static let title: LocalizedStringResource = "Tickle"
    static let isDiscoverable: Bool = false

    func perform() async throws -> some IntentResult {
        UserDefaults.standard.set(Date.now.timeIntervalSince1970, forKey: "tickled")
        return .result()
    }
}
