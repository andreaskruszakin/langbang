import SwiftUI

struct HabitRowActionButton: View {
    let style: HabitRowActionStyle
    let size: CGFloat
    let symbolSize: CGFloat
    let accessibilityLabel: String
    let onPressDown: (() -> Void)?
    let onTap: () -> Void

    @State private var isPressed = false
    @State private var animateBounce = false
    @State private var impactFeedbackTrigger = false
    @State private var successFeedbackTrigger = false
    @State private var pressDownFeedbackTrigger = false
    @State private var didTriggerPressDown = false

    init(
        style: HabitRowActionStyle,
        size: CGFloat = HabitRowTokens.actionSize,
        symbolSize: CGFloat = HabitRowTokens.actionSymbolSize,
        accessibilityLabel: String,
        onPressDown: (() -> Void)? = nil,
        onTap: @escaping () -> Void
    ) {
        self.style = style
        self.size = size
        self.symbolSize = symbolSize
        self.accessibilityLabel = accessibilityLabel
        self.onPressDown = onPressDown
        self.onTap = onTap
    }

    /// Whether this action completes a habit (uses special celebration feedback)
    private var isCompletionAction: Bool {
        switch style {
        case .complete, .progressComplete:
            return true
        case .add, .progressAdd, .start:
            return false
        }
    }

    var body: some View {
        Button(action: performAction) {
            HabitRowActionRing(
                size: size,
                baseRingStyle: style.baseRingStyle,
                progress: style.progress
            ) {
                symbolView
            }
        }
        .buttonStyle(.plain)
        .scaleEffect(isPressed ? 0.85 : 1.0)
        .opacity(isPressed ? 0.9 : 1.0)
        .animation(.spring(response: 0.25, dampingFraction: 0.6), value: isPressed)
        .sensoryFeedback(.selection, trigger: pressDownFeedbackTrigger)
        .sensoryFeedback(.impact(weight: .medium), trigger: impactFeedbackTrigger)
        .sensoryFeedback(.success, trigger: successFeedbackTrigger)
        .contentShape(Circle())
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    guard !didTriggerPressDown else { return }
                    didTriggerPressDown = true
                    pressDownFeedbackTrigger.toggle()
                    onPressDown?()
                }
                .onEnded { _ in
                    didTriggerPressDown = false
                }
        )
        .onLongPressGesture(minimumDuration: 0.01, maximumDistance: 12, pressing: { pressing in
            isPressed = pressing
        }, perform: {})
        .onDisappear {
            didTriggerPressDown = false
        }
        .accessibilityLabel(accessibilityLabel)
    }

    @ViewBuilder
    private var symbolView: some View {
        if #available(iOS 17.0, *) {
            Image(systemName: style.symbolName)
                .font(.system(size: symbolSize, weight: .heavy))
                .foregroundStyle(.white)
                .symbolEffect(.bounce, value: animateBounce)
                .contentTransition(.symbolEffect(.replace))
        } else {
            Image(systemName: style.symbolName)
                .font(.system(size: symbolSize, weight: .heavy))
                .foregroundStyle(.white)
        }
    }

    private func performAction() {
        if isCompletionAction {
            // Trigger bounce animation for completion
            animateBounce.toggle()
            successFeedbackTrigger.toggle()
        } else {
            impactFeedbackTrigger.toggle()
        }
        onTap()
    }
}
