import SwiftUI

struct HerView: View {
    @ObservedObject var phone: Phone

    var body: some View {
        VStack(spacing: 6) {
            Image("pip-" + (phone.card.mood ?? "hello")).resizable().scaledToFit().privacySensitive().accessibilityHidden(true)
            Text("How are you today? Tell Pip on your iPhone.").font(.footnote).multilineTextAlignment(.center)
        }
    }
}
