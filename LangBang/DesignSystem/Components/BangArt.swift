import SwiftUI

/// The real mark, two bangs, as vector paths: the same numbers as
/// `Docs/langbang/icon/bangs-picked-2026-12-08.svg` and the onboarding mock's `bangSvg`. One bang is
/// a tapered bar under a dome with a round dot; the second is the first turned upside down; each
/// leans 8 degrees, and the pair sits in the icon's frame (turned -6 degrees, at 92%).
///
/// `BangMark` draws it flat in one colour, where the text "¡!" used to be. `BangFigure` draws it
/// in the icon's frosted colours, and can part the two bangs (Bang talking).
enum BangArt {
    /// One bang's bar, in the SVG's 1024 space before any placement.
    static let bar: Path = {
        var path = Path()
        path.move(to: CGPoint(x: 366, y: 250))
        path.addCurve(to: CGPoint(x: 506, y: 250), control1: CGPoint(x: 366, y: 205), control2: CGPoint(x: 506, y: 205))
        path.addLine(to: CGPoint(x: 466, y: 630))
        path.addCurve(to: CGPoint(x: 406, y: 630), control1: CGPoint(x: 462, y: 664), control2: CGPoint(x: 410, y: 664))
        path.closeSubpath()
        return path
    }()

    static let dot = Path(ellipseIn: CGRect(x: 436 - 64, y: 766 - 64, width: 128, height: 128))

    /// The icon's frame: `translate(512 512) rotate(-6) scale(0.92) translate(-512 -512)`.
    static let frame = CGAffineTransform(translationX: -512, y: -512)
        .concatenating(CGAffineTransform(scaleX: 0.92, y: 0.92))
        .concatenating(CGAffineTransform(rotationAngle: -6 * .pi / 180))
        .concatenating(CGAffineTransform(translationX: 512, y: 512))

    /// Where bang `index` (0 or 1) sits inside the frame: leaning 8 degrees, the second turned over.
    static func lean(_ index: Int) -> CGAffineTransform {
        let lean = rotation(8, about: CGPoint(x: 436, y: 512))
        return index == 0 ? lean : lean.concatenating(rotation(180, about: CGPoint(x: 512, y: 512)))
    }

    /// The middle of bang `index` after its lean, which is the point it turns about when it claps.
    static let centres: [CGPoint] = (0..<2).map { index in
        let box = bar.applying(lean(index)).boundingRect.union(dot.applying(lean(index)).boundingRect)
        return CGPoint(x: box.midX, y: box.midY)
    }

    /// The square the glossy figure is drawn in, with room round the mark for its moves.
    static let figureBox = CGRect(x: 170, y: 170, width: 684, height: 684)
    /// The tight box of the flat mark.
    static let markBox = CGRect(x: 250, y: 170, width: 524, height: 684)

    /// Maps the SVG's 1024 space into a view of `size` showing `box`.
    static func fit(_ box: CGRect, in size: CGSize) -> CGAffineTransform {
        let scale = min(size.width / box.width, size.height / box.height)
        let inset = CGPoint(x: (size.width - box.width * scale) / 2, y: (size.height - box.height * scale) / 2)
        return CGAffineTransform(translationX: -box.minX, y: -box.minY)
            .concatenating(CGAffineTransform(scaleX: scale, y: scale))
            .concatenating(CGAffineTransform(translationX: inset.x, y: inset.y))
    }

    static func rotation(_ degrees: CGFloat, about centre: CGPoint) -> CGAffineTransform {
        CGAffineTransform(translationX: -centre.x, y: -centre.y)
            .concatenating(CGAffineTransform(rotationAngle: degrees * .pi / 180))
            .concatenating(CGAffineTransform(translationX: centre.x, y: centre.y))
    }

    /// A pale centre keeps the silhouette legible on small stamps.
    static let frost = Gradient(stops: [
        .init(color: LBColor.spillRed, location: 0),
        .init(color: .white, location: 0.26),
        .init(color: Color(white: 0.82), location: 0.55),
        .init(color: .white, location: 0.68),
        .init(color: LBColor.spillBlue, location: 1),
    ])
}

/// The mark, flat, in one colour: the LangBang wordmark, the card backs on Ready.
struct BangMark: View {
    /// The mark's height; its width follows.
    let height: CGFloat
    var color = LBColor.accent

    var body: some View {
        Canvas { context, size in
            let place = BangArt.frame.concatenating(BangArt.fit(BangArt.markBox, in: size))
            for index in 0..<2 {
                let toView = BangArt.lean(index).concatenating(place)
                context.fill(BangArt.bar.applying(toView), with: .color(color))
                context.fill(BangArt.dot.applying(toView), with: .color(color))
            }
        }
        .frame(width: height * BangArt.markBox.width / BangArt.markBox.height, height: height)
        .accessibilityHidden(true)
    }
}

/// The mark as Bang, the character: each bar and dot glossy with its own gradient. `clap` (0...1)
/// pushes the two bangs apart and turns them out, the way he talks; 0 is the mark at rest.
struct BangFigure: View {
    var clap: Double = 0
    var shine: CGFloat = 1

    var body: some View {
        Canvas { context, size in
            let place = BangArt.frame.concatenating(BangArt.fit(BangArt.figureBox, in: size))
            for index in 0..<2 {
                // Apart by 34 units and turned 12 degrees at a full clap, each about its own middle.
                let side: CGFloat = index == 0 ? -1 : 1
                let part = BangArt.rotation(side * 12 * clap, about: BangArt.centres[index])
                    .concatenating(CGAffineTransform(translationX: side * 34 * clap, y: 0))
                let toView = BangArt.lean(index).concatenating(part).concatenating(place)
                for piece in [BangArt.bar, BangArt.dot] {
                    let box = piece.boundingRect
                    context.drawLayer { layer in
                        layer.concatenate(toView)
                        layer.clip(to: piece)
                        layer.concatenate(CGAffineTransform(a: box.width, b: 0, c: 0, d: box.height, tx: box.minX, ty: box.minY))
                        layer.fill(Path(CGRect(x: 0, y: 0, width: 1, height: 1)),
                                   with: .linearGradient(BangArt.frost, startPoint: CGPoint(x: CGFloat(index), y: 0.5),
                                                         endPoint: CGPoint(x: CGFloat(1 - index), y: 0.5)))
                    }
                    if shine > 0 && shine < 1 {
                        let x = size.width * shine
                        let radius = size.width * 0.1
                        context.fill(piece.applying(toView), with: .linearGradient(
                            Gradient(colors: FrostSweep.colors),
                            startPoint: CGPoint(x: x - radius, y: size.height * 0.48),
                            endPoint: CGPoint(x: x + radius, y: size.height * 0.52)))
                    }
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// The reminder thumbnail uses the same frosted Bangs as the App Store artwork.
struct AppIconArt: View {
    let size: CGFloat

    var body: some View {
        Image("AppIconArt")
            .resizable()
            .interpolation(.high)
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: size * 0.2237, style: .continuous))
            .accessibilityHidden(true)
    }
}
