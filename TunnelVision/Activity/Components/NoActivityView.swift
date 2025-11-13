import SwiftUI

struct NoActivityView: View {
    @State private var wiggleActive = false

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "bell.slash.fill")
                .font(.system(size: 24, weight: .semibold))
                .foregroundColor(.white)
                .applyWiggleSymbolEffectIfAvailable(isActive: wiggleActive)

            VStack(spacing: 0) {
                Text("No new activity")
                    .font(.title2.bold())
                    .foregroundStyle(.white)
                Text("We’ll let you know when we get news for you.")
                    .foregroundStyle(.white.opacity(0.7))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear {
            // Trigger the non-repeating wiggle once on appear (iOS 26+)
            wiggleActive = true
        }
    }
}

private extension View {
    @ViewBuilder
    func applyWiggleSymbolEffectIfAvailable(isActive: Bool) -> some View {
        if #available(iOS 26.0, *) {
            self.symbolEffect(.wiggle.counterClockwise.byLayer, options: .nonRepeating, isActive: isActive)
        } else {
            self
        }
    }
}

#Preview {
    ZStack { Color.black.ignoresSafeArea(); NoActivityView() }
        .preferredColorScheme(.dark)
}
