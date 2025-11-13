import SwiftUI

/// Background progress fill for the Now card. Solid `.quaternary` when idle,
/// solid white while dragging. Masked to the card shape and animated smoothly.
struct HabitRowNowProgressBackground: View {
    let progress: CGFloat
    let isDragging: Bool

    var body: some View {
        GeometryReader { geo in
            let p = max(0, min(1, progress))
            let width = min(geo.size.width + 2, p * geo.size.width + 2)
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(isDragging ? AnyShapeStyle(Color.white) : AnyShapeStyle(.quaternary))
                .frame(width: geo.size.width, height: geo.size.height)
                .mask(
                    HStack(spacing: 0) {
                        Rectangle().frame(width: width)
                        Spacer(minLength: 0)
                    }
                )
                .animation(.interactiveSpring(response: 0.35, dampingFraction: 0.85), value: progress)
                .animation(.easeInOut(duration: 0.12), value: isDragging)
                .drawingGroup()
                .allowsHitTesting(false)
        }
    }
}

#Preview {
    ZStack {
        Color.black.ignoresSafeArea()
        HabitRowNowProgressBackground(progress: 0.6, isDragging: false)
            .frame(width: 320, height: 80)
            .padding()
    }
    .preferredColorScheme(.dark)
}


