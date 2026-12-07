import SwiftUI

// MARK: - Social Proof

struct AuthPaywallSocialProofSection: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            Text("Join 200,000 people getting their focus back with TunnelVision")
                .font(.title2.weight(.bold))
                .foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)

            VStack(spacing: 14) {
                Text("★★★★★")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(Color(red: 1.0, green: 0.72, blue: 0.2))

                Text("Probably the best I’ve seen on the App Store")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)

                Text("I’ve been testing out a few screen time apps and TunnelVision is by far the best.  My girlfriend has to approve it, and she keeps me accountable on my habits too. This app deserves so much more cred than it’s getting.")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.white.opacity(0.82))
                    .multilineTextAlignment(.center)

                Text("Mateo Beal (App Store)")
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(.white.opacity(0.5))
                    .padding(.top, 2)
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 22)
            .padding(.vertical, 24)
            .background(
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(Color.black.opacity(0.85))
            )
            .rotationEffect(.degrees(-3))

            laurelStat(
                top: "4.9/5",
                middle: "worldwide rating",
                bottom: "App Store"
            )
            .frame(maxWidth: .infinity)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 28)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(red: 0.16, green: 0.38, blue: 0.96))
    }

    private func laurelStat(top: String, middle: String, bottom: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "laurel.leading")
                .font(.system(size: 44, weight: .light))
                .foregroundStyle(.white)

            VStack(spacing: 2) {
                Text(top)
                    .font(.headline.weight(.bold))
                    .foregroundStyle(.white)
                Text(middle)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                HStack(spacing: 4) {
                    Image(systemName: "apple.logo")
                        .font(.caption2.weight(.semibold))
                    Text(bottom)
                        .font(.caption2.weight(.semibold))
                }
                .foregroundStyle(.white)
            }

            Image(systemName: "laurel.trailing")
                .font(.system(size: 44, weight: .light))
                .foregroundStyle(.white)
        }
        .frame(maxWidth: .infinity)
    }
}
