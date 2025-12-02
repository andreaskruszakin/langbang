import SwiftUI

/// Trailing card that shows a checkmark or a live count while dragging.
struct HabitRowNowTrailingCard: View {
    let isTrackType: Bool
    let isDragging: Bool
    let liveTrackCountText: String
    let mainCardHeight: CGFloat
    let onTap: () -> Void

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
                .font(.system(size: 14, weight: .bold))
                .opacity(isTrackType && isDragging ? 0.0 : 0.9)
                .transition(.opacity)
        }
        .frame(width: mainCardHeight, height: mainCardHeight)
        .modifier(TrailingCardGlass())
        .contentShape(.rect(cornerRadius: 16))
        .animation(.easeInOut(duration: 0.15), value: isDragging)
        .onTapGesture(perform: onTap)
    }
}

#Preview {
    ZStack {
        Color.black.ignoresSafeArea()
        HabitRowNowTrailingCard(
            isTrackType: true,
            isDragging: true,
            liveTrackCountText: "5/8",
            mainCardHeight: 100,
            onTap: {}
        )
        .padding()
    }
    .preferredColorScheme(.dark)
}


