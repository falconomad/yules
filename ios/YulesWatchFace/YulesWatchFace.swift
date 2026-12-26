import SwiftUI
import WidgetKit

/// Bo or Pip on the watch face, and nothing else: no name, no mood, no words.
@main
struct YulesWatchFace: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "face", provider: Provider()) { FaceView(picture: $0.picture) }
            .configurationDisplayName("Yules")
            .description("Opens Yules.")
            .supportedFamilies([.accessoryCircular, .accessoryCorner, .accessoryRectangular, .accessoryInline])
    }
}

struct Entry: TimelineEntry { var date: Date; var picture: String }

struct Provider: TimelineProvider {
    private var now: Entry {
        let card = Store.read("card").flatMap { try? JSONDecoder().decode(Card.self, from: $0) } ?? Card()
        return Entry(date: .now, picture: card.face)
    }
    func placeholder(in context: Context) -> Entry { Entry(date: .now, picture: Card().face) }
    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) { completion(now) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) { completion(Timeline(entries: [now], policy: .never)) }
}

struct FaceView: View {
    @Environment(\.widgetFamily) private var family
    var picture: String

    var body: some View {
        Group {
            if family == .accessoryInline { Text("Yules") } else {
                ZStack {
                    if family == .accessoryCircular { AccessoryWidgetBackground() }
                    Image(picture).resizable().widgetAccentedRenderingMode(.fullColor).scaledToFit().padding(2)
                }
            }
        }
        .accessibilityLabel("Yules")
        .containerBackground(.clear, for: .widget)
    }
}
