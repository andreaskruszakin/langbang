import SwiftUI

// MARK: - Intelligence Glow Modifier

private let intelligenceGlowColors: [Color] = [
    .blue, .purple, .red, .orange, .yellow, .cyan, .blue, .purple
]

struct IntelligenceGlowModifier<S: Shape>: ViewModifier {
    @State private var offset: CGFloat = 0

    let shape: S
    let spread: CGFloat
    let blur: CGFloat
    let opacity: Double

    func body(content: Content) -> some View {
        content
            .background {
                shape
                  .fill(
                        LinearGradient(
                            colors: intelligenceGlowColors,
                            startPoint: UnitPoint(x: offset, y: 0),
                            endPoint: UnitPoint(x: CGFloat(intelligenceGlowColors.count) + offset, y: 0)
                        )
                    )
                    .padding(-spread)
                    .blur(radius: blur)
                    .opacity(opacity)
                    .onAppear {
                        withAnimation(.linear(duration: 10).repeatForever(autoreverses: false)) {
                            offset = -CGFloat(intelligenceGlowColors.count - 1)
                        }
                    }
            }
    }
}

// MARK: - View Extension

extension View {
    /// Adds an Apple Intelligence-style animated glow around a shape.
    func intelligenceGlow<S: Shape>(
        spread: CGFloat = 0,
        blur: CGFloat = 8,
        opacity: Double = 1,
        shape: S
    ) -> some View {
        modifier(IntelligenceGlowModifier(shape: shape, spread: spread, blur: blur, opacity: opacity))
    }
}
