import SwiftUI

/// Top chrome for onboarding question screens (back + progress).
struct OnboardingQuestionTopBar: View {
    let progress: CGFloat
    var showsBackButton: Bool = true
    let onBack: () -> Void

    private let buttonSlotSize: CGFloat = 56

    var body: some View {
        HStack(spacing: 16) {
            if showsBackButton {
                CircleIconButton(icon: "chevron.left", action: onBack)
                    .frame(width: buttonSlotSize, height: buttonSlotSize)
            } else {
                Color.clear
                    .frame(width: buttonSlotSize, height: buttonSlotSize)
            }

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
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 8)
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
                .frame(maxWidth: .infinity, maxHeight: .infinity)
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
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .buttonStyle(.plain)
            }
        }
        .contentShape(Circle())
        .accessibilityLabel("Go back")
    }
}
