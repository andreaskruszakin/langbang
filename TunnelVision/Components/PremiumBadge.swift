import SwiftUI

struct PremiumBadge: View {
    var body: some View {
        ZStack {
            // 1. Base Content (Layout Driver) with Background
            HStack(spacing: 3) {
                Image(systemName: "bolt.fill")
                    .font(.system(.caption, weight: .bold))
                Text("Get PRO")
                    .font(.system(.caption, weight: .bold))
            }
            .foregroundStyle(.black)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(
                ZStack {
                    // Gradient Background
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color(red: 0.85, green: 0.88, blue: 0.98), // Light Periwinkle
                                    Color(red: 0.65, green: 0.92, blue: 0.98)  // Light Cyan
                                ],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                    
                    // Border Shimmer
                    Capsule()
                        .strokeBorder(.white, lineWidth: 1.5)
                        .shimmer(speed: 3.5, delay: 2.5, isolated: true)
                }
            )
            .overlay(
                // 2. Text Shimmer (Isolated White)
                HStack(spacing: 3) {
                    Image(systemName: "bolt.fill")
                        .font(.system(.caption, weight: .bold))
                    Text("Get PRO")
                        .font(.system(.caption, weight: .bold))
                }
                .foregroundStyle(.white) // White shine
                .shimmer(speed: 4.5, delay: 4.5, isolated: true)
            )
        }
        .fixedSize()
    }
}

// MARK: - Shimmer Effect (Duplicated for component independence)

fileprivate struct ShimmerEffect: ViewModifier {
    @State private var moveTo: CGFloat = -1.5
    let speed: Double
    let delay: Double
    let isolated: Bool
    
    init(speed: Double = 3.5, delay: Double = 2.5, isolated: Bool = false) {
        self.speed = speed
        self.delay = delay
        self.isolated = isolated
    }
    
    func body(content: Content) -> some View {
        if isolated {
            // Render ONLY the moving shine, hiding the base content
            Color.clear
                .mask(content)
                .overlay(shimmerOverlay(content: content))
        } else {
            // Render content WITH the moving shine on top
            content
                .mask(content)
                .overlay(shimmerOverlay(content: content))
        }
    }
    
    private func shimmerOverlay(content: Content) -> some View {
        GeometryReader { geometry in
            LinearGradient(
                colors: [
                    .clear,
                    .white.opacity(0.1),
                    .white.opacity(1.0),
                    .white.opacity(0.1),
                    .clear
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
            .frame(width: geometry.size.width * 1.5)
            .offset(x: geometry.size.width * moveTo)
            .onAppear {
                moveTo = -1.5
                withAnimation(
                    .linear(duration: speed)
                    .delay(delay)
                    .repeatForever(autoreverses: false)
                ) {
                    moveTo = 1.5
                }
            }
        }
        .mask(content)
    }
}

fileprivate extension View {
    func shimmer(speed: Double = 3.5, delay: Double = 2.5, isolated: Bool = false) -> some View {
        self.modifier(ShimmerEffect(speed: speed, delay: delay, isolated: isolated))
    }
}

#Preview {
    ZStack {
        Color.black.ignoresSafeArea()
        PremiumBadge()
    }
}
