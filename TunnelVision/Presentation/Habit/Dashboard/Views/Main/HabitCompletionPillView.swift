import SwiftUI

struct HabitCompletionPillView: View {
    let celebration: HabitsViewModel.MainCompletionCelebration
    let onDismiss: () -> Void
    let onTap: (() -> Void)?

    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor

    @State private var dragOffsetY: CGFloat = 0

    private let swipeDismissThreshold: CGFloat = 48
    private let maxSwipeTravel: CGFloat = 120

    var body: some View {
        HStack(spacing: 12) {
            Text(verbatim: celebration.icon)
                .font(.system(size: 26))

            VStack(alignment: .leading, spacing: 2) {
                Text(celebration.title)
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)

                if let subtitle = celebration.subtitle {
                    Text(subtitle)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 8)

            if differentiateWithoutColor {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.green)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity)
        .glassCard(
            cornerRadius: 999,
            tint: Color(red: 0.47, green: 0.47, blue: 0.5).opacity(0.16),
            style: .interactive
        )
        .contentShape(Capsule())
        .offset(y: dragOffsetY)
        .opacity(pillOpacity)
        .onTapGesture {
            onTap?()
        }
        .accessibilityAddTraits(.isButton)
        .gesture(swipeToDismissGesture)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityHint(accessibilityHint)
    }

    private var pillOpacity: Double {
        let progress = min(max(dragOffsetY / maxSwipeTravel, 0), 1)
        return 1 - (progress * 0.35)
    }

    private var swipeToDismissGesture: some Gesture {
        DragGesture(minimumDistance: 10, coordinateSpace: .local)
            .onChanged { value in
                let downwardTranslation = max(value.translation.height, 0)
                guard downwardTranslation > 0 else { return }
                dragOffsetY = min(downwardTranslation, maxSwipeTravel)
            }
            .onEnded { value in
                let projectedTranslation = max(value.predictedEndTranslation.height, value.translation.height)
                let shouldDismiss =
                    value.translation.height >= swipeDismissThreshold
                    || projectedTranslation >= (swipeDismissThreshold * 1.35)

                if shouldDismiss {
                    withAnimation(.interactiveSpring(response: 0.22, dampingFraction: 0.9)) {
                        dragOffsetY = maxSwipeTravel
                    }
                    onDismiss()
                } else {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
                        dragOffsetY = 0
                    }
                }
            }
    }

    private var accessibilityLabel: String {
        if let subtitle = celebration.subtitle {
            return "\(celebration.title). \(subtitle)"
        }
        return celebration.title
    }

    private var accessibilityHint: String {
        if celebration.showsReflectionCTA {
            return "Double-tap to open reflections. Swipe down to dismiss."
        }
        return "Swipe down to dismiss."
    }
}

#Preview {
    ZStack {
        AppBackground()

        VStack {
            Spacer()

            HabitCompletionPillView(
                celebration: .init(
                    id: UUID(),
                    habitId: UUID(),
                    icon: "🎉",
                    title: "Great start!",
                    subtitle: "Tap to reflect",
                    showsReflectionCTA: true
                ),
                onDismiss: {},
                onTap: {}
            )
            .padding(.horizontal, 16)
            .padding(.bottom, 12)
        }
    }
    .preferredColorScheme(.dark)
}
