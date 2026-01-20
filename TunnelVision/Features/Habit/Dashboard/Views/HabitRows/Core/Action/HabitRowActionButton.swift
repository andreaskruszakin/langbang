import SwiftUI

struct HabitRowActionButton: View {
    let style: HabitRowActionStyle
    let size: CGFloat
    let symbolSize: CGFloat
    let accessibilityLabel: String
    let onTap: () -> Void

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
        .contentShape(Circle())
        .onTapGesture(perform: onTap)
        .accessibilityLabel(accessibilityLabel)
    }
}
