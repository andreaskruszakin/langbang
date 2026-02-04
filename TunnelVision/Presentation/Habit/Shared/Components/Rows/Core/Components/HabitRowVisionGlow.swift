import SwiftUI

struct HabitRowVisionGlow: View {
    let color: Color
    var intensity: Double = 1.0

    private var effectiveOpacity: Double {
        min(0.35, 0.18 * intensity)
    }

    var body: some View {
        RoundedRectangle(cornerRadius: HabitRowTokens.cornerRadius, style: .continuous)
            .fill(
                RadialGradient(
                    gradient: Gradient(colors: [color.opacity(effectiveOpacity), .clear]),
                    center: UnitPoint(x: 0.08, y: 0.92),
                    startRadius: 0,
                    endRadius: 120
                )
            )
            .blur(radius: 14)
            .offset(y: 4)
            .mask(
                RoundedRectangle(cornerRadius: HabitRowTokens.cornerRadius, style: .continuous)
            )
            .allowsHitTesting(false)
    }
}
