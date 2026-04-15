import SwiftUI

struct AuthFoundersFeedbackView: View {
    @Environment(AuthFlowManager.self) private var authManager

    private var displayName: String? {
        let trimmed = authManager.sessionData.username?.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let trimmed, !trimmed.isEmpty else { return nil }
        return trimmed.prefix(1).uppercased() + trimmed.dropFirst()
    }

    var body: some View {
        NavigationStack {
            ZStack {
                FluidAuroraBackground()

                VStack(spacing: 0) {
                    Spacer(minLength: 28)

                    foundersPhotoCollage

                    Spacer(minLength: 28)

                    copyBlock

                    Spacer()

                    reactionButtons
                        .padding(.horizontal, 24)
                        .padding(.bottom, 34)
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private var foundersPhotoCollage: some View {
        ZStack {
            collageImage(
                named: "founders_feedback_street",
                size: 124,
                rotation: .degrees(-6)
            )
            .offset(x: -60, y: 8)

            collageImage(
                named: "founders_feedback_desk",
                size: 124,
                rotation: .degrees(5)
            )
            .offset(x: 60, y: -22)

            collageImage(
                named: "founders_feedback_photo",
                size: 124,
                rotation: .degrees(-3)
            )
            .offset(x: 0, y: 66)
        }
        .frame(height: 250)
        .frame(maxWidth: .infinity)
    }

    private func collageImage(
        named imageName: String,
        size: CGFloat,
        rotation: Angle
    ) -> some View {
        Image(imageName)
            .resizable()
            .scaledToFill()
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
            .rotationEffect(rotation)
            .shadow(color: .black.opacity(0.28), radius: 18, x: 0, y: 12)
    }

    private var copyBlock: some View {
        VStack(spacing: 20) {
            Text(titleText)
                .font(.title.weight(.bold))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 28)

            Text("Just the 2 of us, building it for the past 1 year. We tried everything and nothing worked, so we made the app we needed. We hope it'll help you just as much.")
                .font(.body.weight(.semibold))
                .foregroundStyle(.white.opacity(0.76))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 32)
        }
    }

    private var reactionButtons: some View {
        HStack(spacing: 14) {
            reactionButton(
                title: "👎",
                accessibilityLabel: "Not really",
                requestsReview: false
            )
            reactionButton(
                title: "👍",
                accessibilityLabel: "Yes, I like it",
                requestsReview: true
            )
        }
    }

    @ViewBuilder
    private func reactionButton(
        title: String,
        accessibilityLabel: String,
        requestsReview: Bool
    ) -> some View {
        let isPrimary = requestsReview
        let label = Text(title)
            .font(.title3)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)

        let action = {
            authManager.sessionData.shouldRequestReviewAfterFoundersFeedback = requestsReview
            authManager.continueOnboarding()
        }

        if #available(iOS 26.0, *) {
            if isPrimary {
                Button(action: action) {
                    label
                }
                .buttonStyle(.glassProminent)
                .tint(.white)
                .foregroundStyle(.black)
                .accessibilityLabel(accessibilityLabel)
            } else {
                Button(action: action) {
                    label
                }
                .buttonStyle(.glass)
                .foregroundStyle(.white)
                .accessibilityLabel(accessibilityLabel)
            }
        } else {
            Button(action: action) {
                label
                    .background(buttonBackground(isPrimary: isPrimary))
                    .overlay(
                        Capsule(style: .continuous)
                            .strokeBorder(
                                isPrimary ? Color.white.opacity(0.02) : Color.white.opacity(0.12),
                                lineWidth: 1
                            )
                    )
                    .clipShape(Capsule(style: .continuous))
                    .foregroundStyle(isPrimary ? .black : .white)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(accessibilityLabel)
        }
    }

    @ViewBuilder
    private func buttonBackground(isPrimary: Bool) -> some View {
        if isPrimary {
            Capsule(style: .continuous)
                .fill(Color.white)
        } else {
            Capsule(style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.12),
                            Color.white.opacity(0.06)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        }
    }

    private var titleText: String {
        if let displayName {
            return "\(displayName), do you like the approach so far?"
        }

        return "Do you like the\napproach so far?"
    }
}

#Preview {
    let deps = MockAppContainer()
    deps.observableAuthFlowManager.sessionData.username = "David"

    return AuthFoundersFeedbackView()
        .withAppContainer(deps)
}
