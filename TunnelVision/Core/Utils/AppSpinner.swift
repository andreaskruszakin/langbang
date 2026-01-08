import SwiftUI

/// Reusable tunnelvision spinner that mimics the familiar circular loader.
/// - Usage:
///   - Direct: `AppSpinner(size: 22, lineWidth: 3)`
///   - As ProgressView: `ProgressView().progressViewStyle(AppSpinnerStyle(size: 18))`
public struct AppSpinner: View {
    public var size: CGFloat = 22
    public var lineWidth: CGFloat = 3
    public var trackColor: Color = Color.white.opacity(0.25)
    public var highlightColor: Color = .white
    public var segment: CGFloat = 0.28 // visible arc portion (0-1)
    public var duration: Double = 0.9   // one full rotation

    @State private var isAnimating: Bool = false

    public init(
        size: CGFloat = 22,
        lineWidth: CGFloat = 3,
        trackColor: Color = Color.white.opacity(0.25),
        highlightColor: Color = .white,
        segment: CGFloat = 0.28,
        duration: Double = 0.9
    ) {
        self.size = size
        self.lineWidth = lineWidth
        self.trackColor = trackColor
        self.highlightColor = highlightColor
        self.segment = segment
        self.duration = duration
    }

    public var body: some View {
        ZStack {
            Circle()
                .stroke(trackColor, lineWidth: lineWidth)

            Circle()
                .trim(from: 0, to: max(0.01, min(1, segment)))
                .stroke(highlightColor, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(isAnimating ? 360 : 0))
                .animation(.linear(duration: duration).repeatForever(autoreverses: false), value: isAnimating)
        }
        .frame(width: size, height: size)
        .onAppear { isAnimating = true }
    }
}

/// ProgressViewStyle wrapper for easy drop-in replacements of ProgressView.
public struct AppSpinnerStyle: ProgressViewStyle {
    public var size: CGFloat
    public var lineWidth: CGFloat
    public var trackColor: Color
    public var highlightColor: Color
    public var segment: CGFloat
    public var duration: Double

    public init(
        size: CGFloat = 22,
        lineWidth: CGFloat = 3,
        trackColor: Color = Color.white.opacity(0.25),
        highlightColor: Color = .white,
        segment: CGFloat = 0.28,
        duration: Double = 0.9
    ) {
        self.size = size
        self.lineWidth = lineWidth
        self.trackColor = trackColor
        self.highlightColor = highlightColor
        self.segment = segment
        self.duration = duration
    }

    public func makeBody(configuration: Configuration) -> some View {
        AppSpinner(
            size: size,
            lineWidth: lineWidth,
            trackColor: trackColor,
            highlightColor: highlightColor,
            segment: segment,
            duration: duration
        )
    }
}

public extension View {
    /// Convenience to apply the spinner style to all ProgressViews within a scope.
    func appSpinnerStyle(
        size: CGFloat = 22,
        lineWidth: CGFloat = 3,
        trackColor: Color = Color.white.opacity(0.25),
        highlightColor: Color = .white,
        segment: CGFloat = 0.28,
        duration: Double = 0.9
    ) -> some View {
        self.progressViewStyle(
            AppSpinnerStyle(
                size: size,
                lineWidth: lineWidth,
                trackColor: trackColor,
                highlightColor: highlightColor,
                segment: segment,
                duration: duration
            )
        )
    }
}

#Preview {
    ZStack { Color.black.ignoresSafeArea() }
        .overlay(
            VStack(spacing: 20) {
                AppSpinner()
                ProgressView().appSpinnerStyle()
                AppSpinner(size: 34, lineWidth: 4)
            }
        )
        .preferredColorScheme(.dark)
}


