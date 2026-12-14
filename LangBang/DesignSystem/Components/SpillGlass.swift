import SwiftUI

/// The feed's glass, for its buttons and the new word's chip, so nothing in the feed is a flat red
/// fill: a blur of what is behind, faint vertical ribs, a top highlight, and a thin inner edge that
/// is red on the left and blue on the right at `LBFeed.tint`. `on` (pressed, or Banger switched on)
/// widens the edges to 3pt and lightens the glass. The label gets `spillSplit()` separately.
///
/// ```swift
/// Text("Play the clip").spillSplit().frame(height: 54).spillGlass(Capsule())
/// ```
struct SpillGlass<S: InsettableShape>: ViewModifier {
    let shape: S
    var on = false

    func body(content: Content) -> some View {
        let edge: CGFloat = on ? 3 : 1.5
        content
            .foregroundStyle(.white)
            .background {
                ZStack {
                    shape.fill(.ultraThinMaterial)
                    shape.fill(LinearGradient(stops: [.init(color: .white.opacity(0.16), location: 0),
                                                      .init(color: .white.opacity(0.04), location: 0.55),
                                                      .init(color: .white.opacity(0.09), location: 1)],
                                              startPoint: .top, endPoint: .bottom))
                    shape.fill(.white.opacity(on ? 0.14 : 0))
                    Ribs().clipShape(shape)
                    InnerEdge(shape: shape, color: LBFeed.red, offset: CGSize(width: edge, height: 0))
                    InnerEdge(shape: shape, color: LBFeed.blue, offset: CGSize(width: -edge, height: 0))
                    InnerEdge(shape: shape, color: .white.opacity(0.4), offset: CGSize(width: 0, height: 0.5))
                }
                .shadow(color: LBFeed.red.opacity(0.5), radius: 8, x: -4)
                .shadow(color: LBFeed.blue.opacity(0.5), radius: 8, x: 4)
            }
            .contentShape(shape)
            .animation(.timingCurve(0.22, 1, 0.36, 1, duration: 0.32), value: on)
    }
}

/// The ribs of reeded glass: a 1pt light line and a 2pt shadow every 8pt.
private struct Ribs: View {
    var body: some View {
        Canvas { context, size in
            var x: CGFloat = 0
            while x < size.width {
                context.fill(Path(CGRect(x: x, y: 0, width: 1, height: size.height)), with: .color(.white.opacity(0.11)))
                context.fill(Path(CGRect(x: x + 6, y: 0, width: 2, height: size.height)), with: .color(.black.opacity(0.2)))
                x += 8
            }
        }
        .allowsHitTesting(false)
    }
}

/// An inset edge, as CSS draws `box-shadow: inset`: the shape, less itself moved by `offset`, so a
/// crescent of colour shows on the side the offset points away from.
private struct InnerEdge<S: InsettableShape>: View {
    let shape: S
    let color: Color
    let offset: CGSize

    var body: some View {
        shape.fill(color)
            .mask {
                ZStack {
                    shape.fill(.black)
                    shape.fill(.black).offset(offset).blendMode(.destinationOut)
                }
                .compositingGroup()
            }
            .allowsHitTesting(false)
    }
}

extension View {
    func spillGlass<S: InsettableShape>(_ shape: S, on: Bool = false) -> some View {
        modifier(SpillGlass(shape: shape, on: on))
    }

    /// White type with a sub-pixel red and blue split: red a hair left, blue a hair right.
    func spillSplit(_ amount: CGFloat = 0.75) -> some View {
        shadow(color: LBFeed.red, radius: 0, x: -amount)
            .shadow(color: LBFeed.blue, radius: 0, x: amount)
    }
}

/// The feed's main button: "Play the clip", "Next word", "Keep going". Glass, 54pt, full width.
struct SpillGlassButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 17, weight: .bold))
            .spillSplit()
            .frame(maxWidth: .infinity)
            .frame(height: 54)
            .spillGlass(Capsule(), on: configuration.isPressed)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(LBMotion.press, value: configuration.isPressed)
    }
}
