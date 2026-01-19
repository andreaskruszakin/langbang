import SwiftUI

/// Trailing card that shows a checkmark or a live count while dragging.
struct HabitRowNowTrailingCard: View {
    let isTrackType: Bool
    let isDragging: Bool
    let liveTrackCountText: String
    let mainCardHeight: CGFloat
    let onTap: () -> Void
    let accessibilityLabel: String

    /// Match the main card height (fallback to 72 on first render).
    private var cardSize: CGFloat {
        max(mainCardHeight, 72)
    }
    private let symbolSize: CGFloat = 18

    var body: some View {
        ZStack {
            if isTrackType {
                Text(liveTrackCountText)
                    .font(.system(size: 14, weight: .bold))
                    .monospacedDigit()
                    .opacity(isDragging ? 0.9 : 0.0)
                    .transition(.opacity)
            }
            Image(systemName: "checkmark")
                .font(.system(size: symbolSize, weight: .semibold))
                .opacity(isTrackType && isDragging ? 0.0 : 0.9)
                .transition(.opacity)
        }
        .frame(width: cardSize, height: cardSize, alignment: .center)
        .glassCardInteractive()
        .contentShape(.rect(cornerRadius: 16))
        .animation(.easeInOut(duration: 0.15), value: isDragging)
        .onTapGesture(perform: onTap)
        .accessibilityLabel(accessibilityLabel)
    }
}

#Preview {
    ZStack {
        AppBackground()
        HabitRowNowTrailingCard(
            isTrackType: true,
            isDragging: true,
            liveTrackCountText: "5/8",
            mainCardHeight: 100,
            onTap: {},
            accessibilityLabel: "Complete habit"
        )
        .padding()
    }
    .preferredColorScheme(.dark)
}

