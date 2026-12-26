import SwiftUI
import WidgetKit

@main
struct YulesWidgets: WidgetBundle {
    var body: some Widget { MoodWidget() }
}

struct MoodWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "mood", provider: Provider()) { MoodView(entry: $0) }
            .configurationDisplayName("Today’s mood")
            .description("Pip on her phone, Bo on his.")
            .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline])
            .contentMarginsDisabled()
    }
}

struct Entry: TimelineEntry {
    var date: Date
    var isHis = false
    var name = "Yules"
    var mood: String?
    var text: String?
    /// Start of the twenty second round.
    var clock = Date.distantPast
    var isLive = false
    /// She hasn't said yet how she is.
    var asks = false
    /// She has just tapped a face and can still take it back.
    var canUndo = false

    var look: Look { Look.all[mood ?? ""] ?? Look.hello }
    var picture: String { (isHis ? "bo-" : "pip-") + (Look.all[mood ?? ""] == nil ? "hello" : mood!) }
}

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> Entry { Entry(date: .now, name: "Ana", mood: "happy", text: "Main character energy.") }

    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
        var one = context.isPreview && Store.plan == nil ? placeholder(in: context) : entry(Store.plan, .now)
        if context.isPreview { one.isLive = false }     // the gallery shows a still picture
        completion(one)
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        Task {
            // His widget looks for news by itself. iOS may stretch the time between. Whoever finds the news first tells him.
            if Store.plan?.isHis == true, let change = await Server.renew(), let plan = change.new { await News.tellHim(plan, after: change.old) }
            let plan = Store.plan, calendar = Calendar.current, today = calendar.startOfDay(for: .now)
            var entries = [entry(plan, .now)]
            // Not more than needed, because a widget has little memory.
            for n in 1..<3 {
                if let morning = calendar.date(byAdding: .day, value: n, to: today) { entries.append(entry(plan, morning)) }
            }
            // "Undo" goes away by itself.
            if let held = plan?.held.map({ Date(timeIntervalSince1970: Double($0) / 1000) }), held > .now { entries.insert(entry(plan, held), at: 1) }
            completion(Timeline(entries: entries, policy: .after(.now.addingTimeInterval(pause(plan)))))
        }
    }

    /// iOS allows about 40 to 70 updates a day. So he hears more by day and less at night.
    private func pause(_ plan: Plan?) -> TimeInterval {
        guard plan?.isHis == true else { return 6 * 3600 }
        let hour = Calendar.current.component(.hour, from: .now)
        return hour < 7 ? 90 * 60 : 15 * 60
    }

    private func entry(_ plan: Plan?, _ date: Date) -> Entry {
        // Rounds begin at full twenty seconds. After a tap the next round begins at once.
        var clock = Date(timeIntervalSince1970: (date.timeIntervalSince1970 / 20).rounded(.down) * 20 - 600)
        if abs(date.timeIntervalSince1970 - UserDefaults.standard.double(forKey: "tickled")) < 6 { clock = date + 0.7 - 600 }
        let isLive = !ProcessInfo.processInfo.isLowPowerModeEnabled
        guard let plan else { return Entry(date: date, clock: clock, isLive: isLive) }
        let day = plan.on(date)
        return Entry(date: date, isHis: plan.isHis, name: plan.name, mood: day?.mood, text: plan.isBare ? nil : day?.idea ?? day?.text, clock: clock, isLive: isLive,
                     asks: plan.asks(day), canUndo: !plan.isHis && Double(plan.held ?? 0) / 1000 > date.timeIntervalSince1970)
    }
}

/// The same colours as in engine.js.
struct Look {
    var name: String, her: (top: UInt32, ink: UInt32), him: (top: UInt32, ink: UInt32)

    static let hello = Look(name: "Hello", her: (0xFFC4D5, 0x8A0F45), him: (0xC0EFDF, 0x0F4A3C))
    static let all: [String: Look] = [
        "happy": Look(name: "Happy", her: (0xFFB5CB, 0x8A0F45), him: (0xBDEED6, 0x0F4A3C)),
        "energetic": Look(name: "Buzzing", her: (0xFF94BD, 0x7D0A40), him: (0xFFE08F, 0x57380A)),
        "calm": Look(name: "Mellow", her: (0xF8CBDC, 0x743257), him: (0xCDEBBB, 0x2C4A1C)),
        "sensitive": Look(name: "Tender", her: (0xEAC3F0, 0x66286B), him: (0xBFD9FF, 0x1C3A6B)),
        "irritated": Look(name: "Grumpy", her: (0xF77F9C, 0x6D0522), him: (0xFFCB9E, 0x5C2C08)),
        "tired": Look(name: "Tired", her: (0xD6B2D0, 0x592450), him: (0xCFCDF6, 0x322E66)),
        "flirty": Look(name: "Flirty", her: (0xFF6D9E, 0x7D0033), him: (0xFFB5CB, 0x6D0A35)),
    ]
}

extension Color {
    init(hex: UInt32) { self.init(red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255) }
}

struct MoodView: View {
    @Environment(\.widgetFamily) private var family
    var entry: Entry

    private var title: String { entry.mood == nil ? (entry.isHis ? "Good morning" : "Yules") : entry.look.name }
    private var colours: (top: UInt32, ink: UInt32) { entry.isHis ? entry.look.him : entry.look.her }
    /// Tapping the character tickles it. Everywhere else the app opens.
    private var alive: some View {
        Button(intent: TickleIntent()) { LiveCharacter(name: entry.picture, clock: entry.clock, isLive: entry.isLive) }
            .buttonStyle(.plain)
            .accessibilityLabel(entry.isHis ? "Ask how she is" : "Tickle Pip")
    }
    private var picture: some View { Image(entry.picture).resizable().scaledToFit().accessibilityHidden(true) }

    var body: some View {
        content
            .containerBackground(for: .widget) {
                LinearGradient(colors: [Color(hex: colours.top), Color(hex: 0xFFFAFC)], startPoint: .top, endPoint: .bottom)
            }
    }

    /// Six faces. One tap is the whole answer. Drawn still, because six moving characters are too much for a widget.
    private func faces(_ side: CGFloat) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 2), count: 3), spacing: 4) {
            ForEach(Quick.moods, id: \.self) { mood in
                Button(intent: AnswerIntent(mood)) {
                    VStack(spacing: 0) {
                        Image("pip-" + mood).resizable().widgetAccentedRenderingMode(.fullColor).scaledToFit().frame(height: side)
                        Text(Quick.names[mood] ?? mood).font(.system(size: 11, weight: .semibold, design: .rounded)).lineLimit(1).minimumScaleFactor(0.7)
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Quick.names[mood] ?? mood)
            }
        }
    }
    private var undo: some View {
        Button(intent: AnswerIntent(Quick.undo)) { Text("Undo").font(.footnote.weight(.bold)).padding(.horizontal, 14).padding(.vertical, 5).background(.white.opacity(0.75), in: .capsule) }
            .buttonStyle(.plain)
    }

    @ViewBuilder
    private var content: some View {
        switch family {
        case .systemMedium where entry.asks:
            VStack(spacing: 4) {
                Text("How are you today?").font(.headline).fontDesign(.rounded)
                faces(42)
            }
            .padding(.horizontal, 12)
            .foregroundStyle(Color(hex: colours.ink))
        case .systemSmall where entry.asks:
            VStack(spacing: 4) {
                Text("How are you?").font(.subheadline.weight(.bold)).fontDesign(.rounded).lineLimit(1)
                faces(38)
            }
            .padding(.horizontal, 6)
            .foregroundStyle(Color(hex: colours.ink))
        case .systemMedium:
            HStack(spacing: 4) {
                alive.frame(width: 140).padding(.leading, 8)
                VStack(alignment: .leading, spacing: 3) {
                    if entry.isHis { Text(entry.name).font(.subheadline.weight(.semibold)).opacity(0.75) }
                    Text(title).font(.title.weight(.bold)).minimumScaleFactor(0.7).lineLimit(1)
                    if let text = entry.text { Text(text).font(.footnote.weight(.medium)).lineLimit(entry.canUndo ? 2 : 4).minimumScaleFactor(0.85) }
                    if entry.canUndo { undo.padding(.top, 4) }
                }
                .fontDesign(.rounded)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.trailing, 16)
            }
            .foregroundStyle(Color(hex: colours.ink))
        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                picture.padding(3)
            }
            .accessibilityLabel(title)
        case .accessoryRectangular:
            HStack(spacing: 6) {
                picture.frame(width: 46)
                VStack(alignment: .leading, spacing: 0) {
                    Text(entry.isHis ? entry.name : "Today").font(.caption)
                    Text(title).font(.headline)
                }
                .fontDesign(.rounded)
                Spacer(minLength: 0)
            }
        case .accessoryInline:
            Text(entry.isHis && entry.mood != nil ? "\(entry.name): \(title)" : title)
        default:
            VStack(spacing: 0) {
                alive.frame(maxHeight: .infinity)
                Group {
                    Text(title).font(.title3.weight(.bold)).lineLimit(1).minimumScaleFactor(0.7)
                    if entry.isHis { Text(entry.name).font(.caption.weight(.semibold)).opacity(0.75) }
                    if entry.canUndo { undo }
                }
                .fontDesign(.rounded)
            }
            .padding(.top, 6).padding(.bottom, 12).padding(.horizontal, 8)
            .foregroundStyle(Color(hex: colours.ink))
        }
    }
}
