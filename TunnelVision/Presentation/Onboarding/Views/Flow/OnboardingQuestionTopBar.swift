import SwiftUI

/// Top chrome for onboarding question screens (back + progress).
struct OnboardingQuestionTopBar: View {
    let progress: CGFloat
    let onBack: () -> Void

    var body: some View {
        HStack(spacing: 16) {
            CircleIconButton(icon: "chevron.left", action: onBack)

            Capsule()
                .fill(Color.white.opacity(0.14))
                .frame(height: 8)
                .overlay(alignment: .leading) {
                    Capsule()
                        .fill(Color.white.opacity(0.88))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .mask(
                            GeometryReader { proxy in
                                Capsule()
                                    .frame(
                                        width: max(0, min(1, progress)) * proxy.size.width,
                                        height: proxy.size.height
                                    )
                            }
                        )
                }
        }
        .safeAreaPadding(.top, 8)
    }
}

private struct CircleIconButton: View {
    let icon: String
    let action: () -> Void

    var body: some View {
        Group {
            if #available(iOS 26.0, *) {
                Button(action: action) {
                    Image(systemName: icon)
                        .font(.headline)
                        .fontWeight(.bold)
                        .foregroundStyle(Color.white.opacity(0.78))
                        .padding(.vertical, 6)
                        .padding(.horizontal, 4)
                }
                .buttonStyle(.glass)
            } else {
                Button(action: action) {
                    ZStack {
                        Circle()
                            .fill(Color.white.opacity(0.09))

                        Image(systemName: icon)
                            .font(.headline)
                            .fontWeight(.bold)
                            .foregroundStyle(Color.white.opacity(0.66))
                    }
                }
                .frame(width: 48, height: 48)
                .buttonStyle(.plain)
            }
        }
        .contentShape(Circle())
        .accessibilityLabel("Go back")
    }
}

