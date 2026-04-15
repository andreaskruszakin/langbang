import SwiftUI

// MARK: - CTA Dock

struct AuthPaywallCTADock: View {
    let title: String
    let subtitle: String?
    let trialNoticeText: String?
    let trialNoticeIcon: String
    let isLoading: Bool
    let isDisabled: Bool
    let errorMessage: String?
    let onTap: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            content
                .padding(.horizontal, 24)
                .padding(.top, 20)
                .padding(.bottom, 10)
        }
        .frame(maxWidth: .infinity)
        .background {
            LinearGradient(
                colors: [
                    Color.black.opacity(0),
                    Color.black.opacity(0.85),
                    Color.black,
                    Color.black
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea(edges: .bottom)
        }
    }

    private var content: some View {
        VStack(spacing: 10) {
            ActionButton(
                title: title,
                style: .blue,
                isLoading: isLoading,
                isDisabled: isDisabled,
                enableHaptics: false,
                tintColor: .blue,
                foregroundColor: .white
            ) {
                onTap()
            }

            if let trialNoticeText {
                HStack(spacing: 6) {
                    Image(systemName: trialNoticeIcon)
                        .font(.footnote.weight(.semibold))
                    Text(trialNoticeText)
                        .font(.footnote.weight(.semibold))
                }
                .foregroundStyle(.white.opacity(0.55))
                .frame(maxWidth: .infinity)
            }

            if let errorMessage {
                Text(errorMessage)
                    .font(.caption)
                    .foregroundStyle(.orange)
                    .multilineTextAlignment(.center)
            }
        }
    }
}
