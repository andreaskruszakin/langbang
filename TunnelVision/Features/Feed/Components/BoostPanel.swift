import SwiftUI

struct BoostPanel: View {
    let isBoosted: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: {
            guard !isBoosted else { return }
            onTap()
        }) {
            VStack(spacing: 8) {
                Image(systemName: isBoosted ? "bolt.fill" : "bolt")
                    .font(.system(size: 64, weight: .light))
                    .frame(width: 64, height: 64)
                    .foregroundStyle(isBoosted ? Color.yellow : Color.white)
                    .contentTransition(.symbolEffect(.replace.magic(fallback: .upUp.byLayer), options: .nonRepeating))
                VStack(spacing: 4) {
                    Text("Tap to Boost")
                        .font(.system(.headline, weight: .medium))
                        .foregroundStyle(.white)
                    Text("Boosts keep friends on track")
                        .font(.system(.footnote))
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.white.opacity(0.9))
                }
            }
            .frame(width: 190, height: 250)
            .modifier(GlassCard(cornerRadius: 8))
        }
        .buttonStyle(.plain)
        .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .accessibilityLabel("Boost this vision")
    }
}

#if canImport(SwiftUI)
private struct GlassCard: ViewModifier {
    let cornerRadius: CGFloat
    func body(content: Content) -> some View {
        // Provide a subtle dark tint behind the glass so it doesn't turn white
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)

        // The warm radial tint we want to apply over the glass
        let warmTint = RadialGradient(
            colors: [
                Color(red: 1.0, green: 0.8234, blue: 0.0, opacity: 0.10),
                Color(red: 1.0, green: 0.8234, blue: 0.0, opacity: 0.00)
            ],
            center: .center,
            startRadius: 00.0,
            endRadius: 140.0
        )

        Group {
            if #available(iOS 26.0, *) {
                content
                    .glassEffect(
                        .regular.tint(.black.opacity(0.20)),
                        in: .rect(cornerRadius: cornerRadius)
                    )
                    // Overlay the gradient on top of the glass and blend it so it tints
                    .overlay(
                        shape
                            .fill(warmTint)
                            .blendMode(.plusLighter) // try .screen if you prefer
                    )
            } else {
                content
                    .background(shape.fill(.ultraThinMaterial))
                    .background(shape.fill(Color.black.opacity(0.45)))
                    .overlay(shape.stroke(Color.white.opacity(0.06)))
                    // Apply the same tint overlay for pre-iOS 26 to match the look
                    .overlay(
                        shape
                            .fill(warmTint)
                            .blendMode(.plusLighter)
                    )
                    .clipShape(shape)
            }
        }
    }
}
#endif


#Preview("BoostPanel") {
    VStack(spacing: 24) {
        BoostPanel(isBoosted: false) { }
        BoostPanel(isBoosted: true) { }
    }
        .padding()
        .background(Color.black)
        .environment(\.colorScheme, .dark)
}


