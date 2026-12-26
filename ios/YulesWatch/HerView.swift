import SwiftUI
import WatchKit

/// "How are you today?" Six faces, and one tap is the whole answer.
struct HerView: View {
    @ObservedObject var phone: Phone
    @State private var isChanging = false
    @State private var asksPeriod = false

    private static let faces = [("happy", "Happy"), ("energetic", "Buzzing"), ("calm", "Mellow"), ("sensitive", "Tender"), ("irritated", "Grumpy"), ("tired", "Tired")]
    private var card: Card { phone.card }

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                if !card.mayAnswer {
                    Image("pip-hello").resizable().scaledToFit().frame(height: 90).accessibilityHidden(true)
                    Text("Open Yules on your iPhone first.").font(.footnote).multilineTextAlignment(.center)
                } else if card.mood != nil && !isChanging {
                    told
                } else {
                    question
                }
                if card.mayAnswer { period }
            }
        }
        .confirmationDialog("Did your period start today?", isPresented: $asksPeriod, titleVisibility: .visible) {
            Button("Yes, today") { if phone.answer(nil) { WKInterfaceDevice.current().play(.success) } }
            Button("No", role: .cancel) {}
        }
    }

    private var question: some View {
        VStack(spacing: 4) {
            Text("How are you?").font(.headline)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 2), count: 3), spacing: 4) {
                ForEach(Self.faces, id: \.0) { mood, name in
                    Button {
                        if phone.answer(mood) { WKInterfaceDevice.current().play(.success) }
                        isChanging = false
                    } label: {
                        VStack(spacing: 0) {
                            Image("pip-" + mood).resizable().scaledToFit().frame(height: 44)
                            Text(name).font(.system(size: 11, weight: .semibold, design: .rounded)).lineLimit(1).minimumScaleFactor(0.7)
                        }
                        .frame(maxWidth: .infinity)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(name)
                }
            }
        }
    }

    private var told: some View {
        VStack(spacing: 4) {
            Group {
                Image("pip-" + (card.mood ?? "hello")).resizable().scaledToFit().frame(height: 84).accessibilityHidden(true)
                Text(Self.faces.first { $0.0 == card.mood }?.1 ?? "Flirty").font(.headline)
            }
            // With the wrist down nobody else reads along.
            .privacySensitive()
            if phone.open?.mood != nil {
                Text(card.to.map { "\($0) sees it in ten seconds." } ?? "Only you can see it.").font(.caption2).multilineTextAlignment(.center)
                Button("Undo") { phone.undo() }
            } else {
                Button("Change") { isChanging = true }
            }
        }
    }

    @ViewBuilder private var period: some View {
        if let open = phone.open, open.mood == nil {
            Text("Period started today. Saved.").font(.caption2).privacySensitive()
            Button("Undo") { phone.undo() }
        } else if card.mayStart {
            Button("Period started") { asksPeriod = true }.font(.footnote)
        }
    }
}
