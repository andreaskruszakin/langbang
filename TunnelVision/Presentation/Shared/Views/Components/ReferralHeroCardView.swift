import SwiftUI
import FluidGradient

struct ReferralHeroCardView: View {
    let inviterName: String
    let displayName: String
    let avatarURL: String?
    var height: CGFloat = 180
    var isInteractive: Bool = true

    @State private var dragTranslation: CGSize = .zero
    @State private var isDragging = false
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The Profile tab stays alive behind other tabs. A speed of zero stops the gradient's
    /// timers there, and it picks up again when the card is back on screen.
    @State private var isVisible = false

    private var gradientSpeed: CGFloat {
        isVisible && scenePhase == .active && !reduceMotion ? 0.85 : 0
    }

    var body: some View {
        ZStack {
            FluidGradient(
                blobs: [
                    .red,
                    .green,
                    .blue,
                    .yellow,
                    .orange,
                    .purple
                ],
                highlights: [
                    Color.white.opacity(0.25)
                ],
                speed: gradientSpeed,
                blur: 0.75
            )
            .onAppear { isVisible = true }
            .onDisappear { isVisible = false }

            shineOverlay

            Image("logo")
                .resizable()
                .renderingMode(.template)
                .scaledToFit()
                .scaleEffect(1.3)
                .foregroundStyle(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.0),
                            Color.white.opacity(0.4),
                            Color.white.opacity(0.2)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .opacity(0.1)
                .padding(24)
                .accessibilityHidden(true)

            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.5),
                            Color.white.opacity(0.2),
                            Color.white.opacity(0.3)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 2
                )

            VStack(spacing: 12) {
                Text("The flow company")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.2),
                                Color.white.opacity(0.6),
                                Color.white.opacity(0.1)
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .shadow(color: Color.black.opacity(0.35), radius: 4, x: 0, y: 2)

                Text(displayName)
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(.white)
                    .shadow(color: Color.black.opacity(0.4), radius: 6, x: 0, y: 3)

                AvatarView(
                    url: avatarURL,
                    size: .sm,
                    accessibilityLabel: "inviter-avatar"
                )
                .shadow(color: Color.black.opacity(0.35), radius: 6, x: 0, y: 4)

                Text("Invite by \(inviterName)")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.white)
                    .shadow(color: Color.black.opacity(0.35), radius: 4, x: 0, y: 2)
            }
            .offset(x: effectiveTranslation.width / 16, y: effectiveTranslation.height / 16)
            .padding(.vertical, 32)
        }
        .clipShape(.rect(cornerRadius: 28, style: .continuous))
        .shadow(color: Color.black.opacity(0.25), radius: 12, x: 0, y: 8)
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .modifier(
            ReferralHeroInteractivityModifier(
                isInteractive: isInteractive,
                isDragging: isDragging,
                dragTranslation: dragTranslation,
                onChanged: { value in
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) {
                        dragTranslation = value.translation
                        isDragging = true
                    }
                },
                onEnded: {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                        dragTranslation = .zero
                        isDragging = false
                    }
                }
            )
        )
    }

    private var effectiveTranslation: CGSize {
        isInteractive ? dragTranslation : .zero
    }

    private var shineOverlay: some View {
        Rectangle()
            .fill(Color.white.opacity(0.55))
            .frame(width: 260, height: 110)
            .blur(radius: 60)
            .offset(x: -effectiveTranslation.width / 1.1, y: -effectiveTranslation.height / 1.1)
            .blendMode(.screen)
    }
}

private struct ReferralHeroInteractivityModifier: ViewModifier {
    let isInteractive: Bool
    let isDragging: Bool
    let dragTranslation: CGSize
    let onChanged: (DragGesture.Value) -> Void
    let onEnded: () -> Void

    func body(content: Content) -> some View {
        if isInteractive {
            content
                .contentShape(.rect(cornerRadius: 28, style: .continuous))
                .rotation3DEffect(
                    .degrees(isDragging ? 20 : 0),
                    axis: (x: -dragTranslation.height, y: dragTranslation.width, z: 0.0)
                )
                .gesture(
                    DragGesture()
                        .onChanged(onChanged)
                        .onEnded { _ in onEnded() }
                )
        } else {
            content
        }
    }
}
