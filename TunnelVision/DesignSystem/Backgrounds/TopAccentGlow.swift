import SwiftUI

public struct TopAccentGlow: View {
    public let color: Color
    public var height: CGFloat = 180
    public var opacity: Double = 0.22
    public var blur: CGFloat = 44

    public init(
        color: Color,
        height: CGFloat = 180,
        opacity: Double = 0.22,
        blur: CGFloat = 44
    ) {
        self.color = color
        self.height = height
        self.opacity = opacity
        self.blur = blur
    }

    public var body: some View {
        LinearGradient(
            colors: [color.opacity(opacity), .clear],
            startPoint: .top,
            endPoint: .bottom
        )
        .frame(height: height)
        .blur(radius: blur)
        .offset(y: -12)
        .frame(maxWidth: .infinity, alignment: .top)
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}
