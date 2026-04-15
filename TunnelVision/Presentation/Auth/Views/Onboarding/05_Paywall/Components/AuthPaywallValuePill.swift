import SwiftUI

// MARK: - Value Pill

struct AuthPaywallValuePill: View {
    let text: String
    let usesCoffeeAsset: Bool

    var body: some View {
        ZStack {
            HStack(spacing: 8) {
                icon
                    .frame(width: 30, height: 30)

                Text(text)
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(.white)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(
                ZStack {
                    Capsule(style: .continuous)
                        .fill(Color(red: 0.09, green: 0.09, blue: 0.1))

                    Capsule(style: .continuous)
                        .fill(Color.white.opacity(0.18))
                        .shimmer(speed: 2.3, delay: 0, isolated: true)
                        .opacity(0.55)

                    Capsule(style: .continuous)
                        .strokeBorder(Color.white.opacity(0.08), lineWidth: 1.25)
                }
            )
            .overlay(
                HStack(spacing: 8) {
                    icon
                        .frame(width: 30, height: 30)

                    Text(text)
                        .font(.headline.weight(.semibold))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .shimmer(speed: 2.6, delay: 0, isolated: true)
            )
        }
        .id(text)
    }

    @ViewBuilder
    private var icon: some View {
        if usesCoffeeAsset {
            Image("paywall_coffee")
                .interpolation(.high)
                .resizable()
                .scaledToFit()
        } else {
            Text("🥪")
                .font(.system(size: 24))
        }
    }
}
