import SwiftUI

/// Horizontal divider with centered "or" text.
struct AuthDivider: View {
    var text: String = "or"
    var lineColor: Color = .white
    /// How quickly to fade from transparent to solid near the center (0…1).
    /// Smaller values keep more of the line transparent; larger values keep more solid color near the center.
    var fadeStop: CGFloat = 0.85
    
    var body: some View {
        HStack(spacing: 12) {
            leftGradientLine
            
            Text(text)
                .font(AuthStyles.bodyFont)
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
/// This works around LinearGradient lacking explicit stop positions in SwiftUI prior to iOS 17’s Gradient.Stop API.
/// We simulate stops by overlaying a gradient with a fixed width that compresses the fade into the desired region.
private struct GradientStopsModifier: ViewModifier {
    let fadeStop: CGFloat
    let isLeft: Bool
    
    func body(content: Content) -> some View {
        content
            .overlay(
                GeometryReader { proxy in
                    let width = proxy.size.width
                    // We compress the fade into the last (left) or first (right) portion so it appears to concentrate near the text.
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
                        .blendMode(.destinationOut) // punches transparency into the ends
                    }
                }
            )
            .compositingGroup()
    }
}

#Preview {
    VStack(spacing: 24) {
        AuthDivider()
        AuthDivider(text: "or", lineColor: .white, fadeStop: 0.8)
        AuthDivider(text: "or", lineColor: .white.opacity(0.9), fadeStop: 0.9)
    }
    .padding()
    .authBackground()
}
