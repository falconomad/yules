import SwiftUI
import WatchKit

/// One kind thing today: Bo, a sentence and an idea.
struct HisView: View {
    @ObservedObject var phone: Phone
    @Environment(\.accessibilityReduceMotion) private var calm
    @State private var leans = false

    private var card: Card { phone.card }

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                Image("bo-" + (card.mood ?? "hello"))
                    .resizable().scaledToFit().frame(height: 84)
                    .rotationEffect(.degrees(leans ? 3 : -3), anchor: .bottom)
                    .animation(calm ? nil : .easeInOut(duration: 1.6).repeatForever(autoreverses: true), value: leans)
                    .onAppear { leans = !calm }
                    .accessibilityHidden(true)
                Group {
                    if let text = card.text { Text(text).font(.footnote).opacity(0.85) }
                    if let idea = card.idea {
                        Text(idea).font(.headline)
                        Button(card.isDone ? "Done. Lovely." : "Done") {
                            phone.done()
                            WKInterfaceDevice.current().play(.success)
                        }
                        .disabled(card.isDone)
                        .tint(Color(red: 0.07, green: 0.53, blue: 0.42))
                    } else {
                        Text("Open Yules on your iPhone for today’s idea.").font(.footnote)
                    }
                }
                // With the wrist down nobody else reads along.
                .privacySensitive()
                .multilineTextAlignment(.center)
            }
        }
    }
}
