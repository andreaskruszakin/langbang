import SwiftUI

struct HabitRowActionButton: View {
    let style: HabitRowActionStyle
    let size: CGFloat
    let symbolSize: CGFloat
    let accessibilityLabel: String
    let onTap: () -> Void

    @State private var isPressed = false

    init(
        style: HabitRowActionStyle,
        size: CGFloat = HabitRowTokens.actionSize,
        symbolSize: CGFloat = HabitRowTokens.actionSymbolSize,
        accessibilityLabel: String,
        onTap: @escaping () -> Void
    ) {
        self.style = style
        self.size = size
        self.symbolSize = symbolSize
        self.accessibilityLabel = accessibilityLabel
        self.onTap = onTap
    }

    var body: some View {
        HabitRowActionRing(
            size: size,
            baseRingStyle: style.baseRingStyle,
            progress: style.progress
        ) {
            Image(systemName: style.symbolName)
                .font(.system(size: symbolSize, weight: .heavy))
                .foregroundStyle(.white)
        }
        .scaleEffect(isPressed ? 0.85 : 1.0)
        .opacity(isPressed ? 0.9 : 1.0)
        .animation(.spring(response: 0.25, dampingFraction: 0.6), value: isPressed)
        .contentShape(Circle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    if !isPressed {
                        isPressed = true
                    }
                }
                .onEnded { _ in
                    isPressed = false
                    triggerHaptic()
                    onTap()
                }
        )
        .accessibilityLabel(accessibilityLabel)
        .accessibilityAddTraits(.isButton)
    }

    private func triggerHaptic() {
        let generator = UIImpactFeedbackGenerator(style: .medium)
        generator.impactOccurred()
    }
}
