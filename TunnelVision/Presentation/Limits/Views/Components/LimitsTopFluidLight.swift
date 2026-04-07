import SwiftUI

struct LimitsTopFluidLight: View {
    var body: some View {
        ZStack(alignment: .top) {
            LinearGradient(
                stops: [
                    .init(color: Color(red: 0.82, green: 0.94, blue: 1), location: 0),
                    .init(color: Color(red: 0.38, green: 0.43, blue: 0.45).opacity(0), location: 1)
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
