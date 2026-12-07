import SwiftUI

struct InspirationLoadingView: View {
    enum SiriState {
        case none
        case thinking
    }

    @State private var state: SiriState = .thinking
    @State private var startDate = Date.now
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// How far the mesh moves per second. The old loop added 0.03 every 10 ms.
    private let speed: Float = 3.0

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                // The clock drives the mesh here, inside the overlay. The parent screen used to
                // own the timer and re-ran its whole body a hundred times a second.
                TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: reduceMotion)) { context in
                    MeshGradientView(maskTimer: Float(context.date.timeIntervalSince(startDate)) * speed)
                }
                    .scaleEffect(1.3)
                    .opacity(containerOpacity)
                    .blendMode(.screen)
                    .mask(
                        RoundedRectangle(cornerRadius: 52, style: .continuous)
                            .stroke(style: StrokeStyle(lineWidth: 26, lineCap: .round, lineJoin: .round))
                            .frame(width: geometry.size.width, height: geometry.size.height)
                            .blur(radius: 22)
                    )

                if state == .thinking {
                    RoundedRectangle(cornerRadius: 52, style: .continuous)
                        .stroke(Color.white, style: .init(lineWidth: 4))
                        .frame(width: geometry.size.width, height: geometry.size.height)
                        .blur(radius: 4)
                }

                Image(systemName: "wand.and.sparkles")
                    .font(.system(size: 96, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.2))
                    .symbolEffect(.wiggle.byLayer, options: .repeat(.continuous))
                    .zIndex(-1)
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    private var containerOpacity: CGFloat {
        switch state {
        case .none: return 0
        case .thinking: return 1.0
        }
    }
}

// MARK: - Mesh Gradient View

private struct MeshGradientView: View {
    let maskTimer: Float

    var body: some View {
        MeshGradient(width: 3, height: 3, points: [
            .init(0, 0), .init(0.0, 0), .init(1, 0),

            [sinInRange(-0.8...(-0.2), offset: 0.439, timeScale: 0.342, t: maskTimer),
             sinInRange(0.3...0.7, offset: 3.42, timeScale: 0.984, t: maskTimer)],
            [sinInRange(0.1...0.8, offset: 0.239, timeScale: 0.084, t: maskTimer),
             sinInRange(0.2...0.8, offset: 5.21, timeScale: 0.242, t: maskTimer)],
            [sinInRange(1.0...1.5, offset: 0.939, timeScale: 0.084, t: maskTimer),
             sinInRange(0.4...0.8, offset: 0.25, timeScale: 0.642, t: maskTimer)],
            [sinInRange(-0.8...0.0, offset: 1.439, timeScale: 0.442, t: maskTimer),
             sinInRange(1.4...1.9, offset: 3.42, timeScale: 0.984, t: maskTimer)],
            [sinInRange(0.3...0.6, offset: 0.339, timeScale: 0.784, t: maskTimer),
             sinInRange(1.0...1.2, offset: 1.22, timeScale: 0.772, t: maskTimer)],
            [sinInRange(1.0...1.5, offset: 0.939, timeScale: 0.056, t: maskTimer),
             sinInRange(1.3...1.7, offset: 0.47, timeScale: 0.342, t: maskTimer)]
        ], colors: [
            .yellow, .purple, .indigo,
            .orange, .red, .blue,
            .indigo, .green, .mint
        ])
    }

    private func sinInRange(_ range: ClosedRange<Float>, offset: Float, timeScale: Float, t: Float) -> Float {
        let amplitude = (range.upperBound - range.lowerBound) / 2
        let midPoint = (range.upperBound + range.lowerBound) / 2
        return midPoint + amplitude * sin(timeScale * t + offset)
    }
}

// MARK: - Animated Rectangle Mask

struct InspirationAnimatedRectangle: Shape {
    var size: CGSize
    var padding: Double = 8.0
    var cornerRadius: CGFloat
    var t: CGFloat

    var animatableData: CGFloat {
        get { t }
        set { t = newValue }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let width = size.width
        let height = size.height
        let radius = cornerRadius

        let initialPoints = [
            CGPoint(x: padding + radius, y: padding),
            CGPoint(x: width * 0.25 + padding, y: padding),
            CGPoint(x: width * 0.75 + padding, y: padding),
            CGPoint(x: width - padding - radius, y: padding),
            CGPoint(x: width - padding, y: padding + radius),
            CGPoint(x: width - padding, y: height * 0.25 - padding),
            CGPoint(x: width - padding, y: height * 0.75 - padding),
            CGPoint(x: width - padding, y: height - padding - radius),
            CGPoint(x: width - padding - radius, y: height - padding),
            CGPoint(x: width * 0.75 - padding, y: height - padding),
            CGPoint(x: width * 0.25 - padding, y: height - padding),
            CGPoint(x: padding + radius, y: height - padding),
            CGPoint(x: padding, y: height - padding - radius),
            CGPoint(x: padding, y: height * 0.75 - padding),
            CGPoint(x: padding, y: height * 0.25 - padding),
            CGPoint(x: padding, y: padding + radius)
        ]

        let points = initialPoints.map { point in
            CGPoint(
                x: point.x + 10 * sin(t + point.y * 0.1),
                y: point.y + 10 * sin(t + point.x * 0.1)
            )
        }

        path.move(to: CGPoint(x: padding, y: padding + radius))
        for point in points[0...2] { path.addLine(to: point) }
        for point in points[4...7] { path.addLine(to: point) }
        for point in points[8...10] { path.addLine(to: point) }
        for point in points[11...14] { path.addLine(to: point) }
        path.closeSubpath()

        return path
    }
}

private struct InspirationLoadingPreview: View {
    var body: some View {
        InspirationLoadingView()
            .preferredColorScheme(.dark)
    }
}

#Preview {
    InspirationLoadingPreview()
}
