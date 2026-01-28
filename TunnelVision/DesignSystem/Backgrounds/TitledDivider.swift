import SwiftUI

/// Horizontal divider with centered text (e.g. "or").
/// Replaces generic AuthDivider.
public struct TitledDivider: View {
    public var text: String = "or"
    public var lineColor: Color = .white
    /// How quickly to fade from transparent to solid near the center (0…1).
    public var fadeStop: CGFloat = 0.85
    
    public init(
        text: String = "or",
        lineColor: Color = .white,
        fadeStop: CGFloat = 0.85
    ) {
        self.text = text
        self.lineColor = lineColor
        self.fadeStop = fadeStop
    }
    
    public var body: some View {
        HStack(spacing: 12) {
            leftGradientLine
            
            Text(text)
                .font(DSTypography.body)
                .foregroundStyle(.white)
            
            rightGradientLine
        }
    }
    
    // Left line should fade from transparent at far left → solid near the middle
    private var leftGradientLine: some View {
        LinearGradient(
            colors: [
                lineColor.opacity(0.0),
                lineColor.opacity(1.0)
            ],
            startPoint: .leading,
            endPoint: .trailing
        )
        .mask(Rectangle().frame(height: 1))
        .frame(height: 1)
        .opacity(1.0)
        .padding(.leading, 0)
        .padding(.trailing, 0)
        .modifier(GradientStopsModifier(fadeStop: fadeStop, isLeft: true))
    }
    
    // Right line should fade from solid near the middle → transparent at far right
    private var rightGradientLine: some View {
        LinearGradient(
            colors: [
                lineColor.opacity(1.0),
                lineColor.opacity(0.0)
            ],
            startPoint: .leading,
            endPoint: .trailing
        )
        .mask(Rectangle().frame(height: 1))
        .frame(height: 1)
        .opacity(1.0)
        .padding(.leading, 0)
        .padding(.trailing, 0)
        .modifier(GradientStopsModifier(fadeStop: fadeStop, isLeft: false))
    }
}

/// Applies custom gradient stops by masking with a gradient that has stops positioned near the center.
private struct GradientStopsModifier: ViewModifier {
    let fadeStop: CGFloat
    let isLeft: Bool
    
    func body(content: Content) -> some View {
        content
            .overlay(
                GeometryReader { proxy in
                    let width = proxy.size.width
                    let fadeWidth = max(1, width * (1 - fadeStop))
                    
                    ZStack(alignment: isLeft ? .trailing : .leading) {
                        Rectangle().fill(Color.clear)
                        LinearGradient(
                            gradient: Gradient(stops: [
                                .init(color: .white, location: 0.0),
                                .init(color: .white, location: 1.0)
                            ]),
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                        .frame(width: fadeWidth)
                        .blendMode(.destinationOut)
                    }
                }
            )
            .compositingGroup()
    }
}

#Preview {
    VStack(spacing: 24) {
        TitledDivider()
        TitledDivider(text: "or", lineColor: .white, fadeStop: 0.8)
        TitledDivider(text: "or", lineColor: .white.opacity(0.9), fadeStop: 0.9)
    }
    .padding()
    .background(Color.black)
}
