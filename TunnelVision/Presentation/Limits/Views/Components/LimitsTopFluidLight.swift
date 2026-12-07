import SwiftUI

struct LimitsTopFluidLight: View {
    var body: some View {
        ZStack(alignment: .top) {
            LinearGradient(
                stops: [
                    .init(color: DSColors.auroraIce, location: 0),
                    .init(color: DSColors.auroraSlate.opacity(0), location: 1)
                ],
                startPoint: UnitPoint(x: 0.5, y: 0),
                endPoint: UnitPoint(x: 0.5, y: 1)
            )
            .frame(maxWidth: .infinity)
            .frame(height: 268)
            .blur(radius: 72.45)
            .opacity(0.26)

            LinearGradient(
                colors: [
                    .clear,
                    .black.opacity(0.45),
                    .black.opacity(0.92),
                    .black
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(maxWidth: .infinity)
            .frame(height: 320)
        }
        .mask(
            LinearGradient(
                colors: [
                    .white,
                    .white.opacity(0.9),
                    .clear
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        )
        .frame(height: 320)
        .ignoresSafeArea(edges: .top)
        .allowsHitTesting(false)
    }
}
