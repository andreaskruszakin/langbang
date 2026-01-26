import SwiftUI

// MARK: - Glow Recipe

public enum CornerSpec: Equatable { case device, custom(CGFloat) }

public enum GlowRecipe { case figma1, figma2, figma3, figma4
    var baseAngle: Double { 180 }
    var stops: [Gradient.Stop] {
        switch self {
        case .figma1: return [
            .init(color: Color(hex:"C686FF"), location: 0.00),
            .init(color: Color(hex:"BC82F3"), location: 0.20),
            .init(color: Color(hex:"F5B9EA"), location: 0.25),
            .init(color: Color(hex:"8D99FF"), location: 0.34),
            .init(color: Color(hex:"AA6EEE"), location: 0.53),
            .init(color: Color(hex:"FF6778"), location: 0.62),
            .init(color: Color(hex:"FFBA71"), location: 0.71),
            .init(color: Color(hex:"C686FF"), location: 0.80),
            .init(color: Color(hex:"BC82F3"), location: 1.00),
        ]
        case .figma2: return [
            .init(color: Color(hex:"FF6778"), location: 0.00),
            .init(color: Color(hex:"AA6EEE"), location: 0.28),
            .init(color: Color(hex:"8D99FF"), location: 0.32),
            .init(color: Color(hex:"F5B9EA"), location: 0.41),
            .init(color: Color(hex:"FFBA71"), location: 0.44),
            .init(color: Color(hex:"BC82F3"), location: 0.46),
            .init(color: Color(hex:"C686FF"), location: 0.52),
            .init(color: Color(hex:"FF6778"), location: 0.72),
            .init(color: Color(hex:"AA6EEE"), location: 1.00),
        ]
        case .figma3: return [
            .init(color: Color(hex:"8D99FF"), location: 0.00),
            .init(color: Color(hex:"C686FF"), location: 0.25),
            .init(color: Color(hex:"F5B9EA"), location: 0.31),
            .init(color: Color(hex:"FFBA71"), location: 0.40),
            .init(color: Color(hex:"AA6EEE"), location: 0.43),
            .init(color: Color(hex:"FF6778"), location: 0.50),
            .init(color: Color(hex:"BC82F3"), location: 0.62),
            .init(color: Color(hex:"8D99FF"), location: 0.75),
            .init(color: Color(hex:"C686FF"), location: 1.00),
        ]
        case .figma4: return [
            .init(color: Color(hex:"BC82F3"), location: 0.00),
            .init(color: Color(hex:"C686FF"), location: 0.20),
            .init(color: Color(hex:"FFBA71"), location: 0.29),
            .init(color: Color(hex:"FF6778"), location: 0.38),
            .init(color: Color(hex:"AA6EEE"), location: 0.47),
            .init(color: Color(hex:"8D99FF"), location: 0.65),
            .init(color: Color(hex:"F5B9EA"), location: 0.74),
            .init(color: Color(hex:"BC82F3"), location: 0.80),
            .init(color: Color(hex:"C686FF"), location: 1.00),
        ]
        }
    }
}

private extension Color {
    init(hex: String) {
        let s = hex.trimmingCharacters(in: .alphanumerics.inverted)
        var v: UInt64 = 0
        Scanner(string: s).scanHexInt64(&v)
        self.init(.sRGB,
                  red: Double((v >> 16) & 0xFF) / 255,
                  green: Double((v >>  8) & 0xFF) / 255,
                  blue: Double((v >>  0) & 0xFF) / 255,
                  opacity: 1)
    }
}

// MARK: - Breathing Screen Edges

/// Bright, rotating border with inner-only emission and breathing.
public struct BreathingScreenEdges: View {
    public var edgeThickness: CGFloat = 10
    public var featherWidth: CGFloat = 8
    public var featherBlur: CGFloat = 12
    public var corner: CornerSpec = .device
    public var recipe: GlowRecipe = .figma1
    public var rotationPeriod: Double = 4.5
    public var breathePeriod: Double = 2.4
    public var minOpacity: Double = 0.90
    public var maxOpacity: Double = 1.00
    public var isFullScreen: Bool = false

    public init(
        edgeThickness: CGFloat = 10,
        featherWidth: CGFloat = 8,
        featherBlur: CGFloat = 12,
        corner: CornerSpec = .device,
        recipe: GlowRecipe = .figma1,
        rotationPeriod: Double = 4.5,
        breathePeriod: Double = 2.4,
        minOpacity: Double = 0.90,
        maxOpacity: Double = 1.00,
        isFullScreen: Bool = false
    ) {
        self.edgeThickness = edgeThickness
        self.featherWidth = featherWidth
        self.featherBlur = featherBlur
        self.corner = corner
        self.recipe = recipe
        self.rotationPeriod = rotationPeriod
        self.breathePeriod = breathePeriod
        self.minOpacity = minOpacity
        self.maxOpacity = maxOpacity
        self.isFullScreen = isFullScreen
    }

    public var body: some View {
        TimelineView(.animation) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            let phase = 0.5 + 0.5 * sin(2 * .pi * (t / breathePeriod))
            let opacity = minOpacity + (maxOpacity - minOpacity) * phase
            let angle = (t.truncatingRemainder(dividingBy: rotationPeriod) / rotationPeriod) * 360
            let gradient = AngularGradient(
                gradient: Gradient(stops: recipe.stops),
                center: .center,
                angle: .degrees(recipe.baseAngle + angle)
            )

            Group {
                switch corner {
                case .device:
                    renderEdges(shape: ContainerRelativeShape(), gradient: gradient, opacity: opacity)
                case .custom(let radius):
                    renderEdges(shape: RoundedRectangle(cornerRadius: radius, style: .continuous),
                                gradient: gradient,
                                opacity: opacity)
                }
            }
            .if(isFullScreen) { view in
                view.ignoresSafeArea(.container, edges: .all).ignoresSafeArea()
            }
        }
    }

    private func renderEdges<S: InsettableShape>(
        shape: S,
        gradient: AngularGradient,
        opacity: Double
    ) -> some View {
        let core = shape
            .inset(by: edgeThickness / 2)
            .stroke(gradient, lineWidth: edgeThickness)

        let innerClip = shape.inset(by: edgeThickness)
        let inner = shape
            .inset(by: edgeThickness)
            .stroke(gradient, lineWidth: featherWidth)
            .blur(radius: featherBlur)
            .blendMode(.plusLighter)
            .clipShape(innerClip)

        return ZStack { core; inner }
            .opacity(opacity)
            .clipShape(shape)
            .compositingGroup()
            .allowsHitTesting(false)
    }
}

private extension View {
    @ViewBuilder
    func `if`(_ condition: Bool, transform: (Self) -> some View) -> some View {
        if condition { transform(self) } else { self }
    }
}
