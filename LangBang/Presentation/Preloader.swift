import SwiftUI

/// The opening of the app. The system launch screen shows the glass ¡! from the icon on black
/// (`LaunchMark`, rendered by scripts/render-icon.mjs); this view starts on the very same picture,
/// so the hand-off is invisible. Once the app has finished loading its first clip, the bangs turn
/// into a cut-out and grow until the app shows through them: TunnelVision's portal, with a wind-up,
/// a spring and a haptic swell, over a dark centre that lifts once they have opened. Reduce Motion fades instead. Hit testing is off, so the app underneath is live throughout.
struct Preloader: View {
    let onFinished: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var windUp = false
    @State private var portal = false
    @State private var lit = true
    @State private var gone = false
    @State private var shaded = true

    /// The launch image's size in points. The launch screen centres it on the full screen.
    private let side: CGFloat = 200

    var body: some View {
        ZStack {
            // A dark centre over the app, so the first look through the bangs is dim and close,
            // and the feed brightens from the middle out once they have opened.
            RadialGradient(colors: [.black.opacity(0.7), .black.opacity(0.35), .clear],
                           center: .center, startRadius: 0, endRadius: 520)
                .opacity(shaded ? 1 : 0)

            ZStack {
                // Black with the bangs cut out of it. The hole is the icon's own vector path, drawn
                // at full size every frame, so its edges stay sharp at thirty times the size.
                Color.black
                    .mask {
                        Rectangle()
                            .overlay {
                                BangsShape(zoom: portal ? 1 : 0, rest: windUp ? 0.9 : 1, tilt: tilt, side: side)
                                    .opacity(portal ? 1 : 0)
                                    .blendMode(.destinationOut)
                            }
                            .compositingGroup()
                    }

                // The lit bangs grow with the hole and fade fast, so the red becomes the window.
                mark
                    .modifier(Zoom(progress: portal ? 1 : 0, rest: windUp ? 0.9 : 1))
                    .rotationEffect(.degrees(tilt))
                    .opacity(lit ? 1 : 0)
            }
            .opacity(gone ? 0 : 1)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task { await play() }
    }

    private var tilt: Double { portal ? 0 : (windUp ? 4 : 0) }

    private var mark: some View {
        Image("LaunchMark")
            .resizable()
            .frame(width: side, height: side)
    }

    private func play() async {
        await waitUntilSmooth()
        if reduceMotion {
            Haptics.open()
            withAnimation(.easeOut(duration: 0.3)) { gone = true; shaded = false }
            try? await Task.sleep(for: .milliseconds(320))
            onFinished()
            return
        }
        // Wind up: the bangs pull in and lean back for a beat, and the phone starts to swell.
        Haptics.open()
        withAnimation(.easeInOut(duration: 0.14)) { windUp = true }
        try? await Task.sleep(for: .milliseconds(140))
        // Burst: a spring carries the growth, so it starts fast and settles on its own rather than
        // on a fixed curve. The red hands over to the cut-out within a fifth of a second, and the
        // black clears while the bangs are still growing, so nothing dark hangs about.
        withAnimation(.spring(response: 0.62, dampingFraction: 0.92)) { portal = true }
        withAnimation(.easeOut(duration: 0.2)) { lit = false }
        withAnimation(.easeOut(duration: 0.45).delay(0.16)) { gone = true }
        withAnimation(.easeOut(duration: 0.6).delay(0.4)) { shaded = false }
        try? await Task.sleep(for: .milliseconds(1000))
        onFinished()
    }

    /// Holds the mark while the app loads its first clip, which blocks the main thread for a moment.
    /// An animation started then would be skipped, so wait for three quick frames in a row (or give
    /// up after two and a half seconds), and keep the mark up for at least a third of a second.
    private func waitUntilSmooth() async {
        let start = Date.now
        var calm = 0
        while Date.now.timeIntervalSince(start) < 2.5 {
            let tick = Date.now
            try? await Task.sleep(for: .milliseconds(16))
            calm = Date.now.timeIntervalSince(tick) < 0.04 ? calm + 1 : 0
            if calm >= 3, Date.now.timeIntervalSince(start) > 0.35 { return }
        }
    }
}

/// Grows a view the way a camera zooms: the same ratio every frame, `rest` times 30 to the power
/// of `progress`. A straight 1-to-30 scale spends nearly all its visible change in the first frames
/// and then crawls; this one reads as one even push from start to end.
private struct Zoom: ViewModifier, Animatable {
    var progress: Double
    var rest: CGFloat

    var animatableData: AnimatablePair<Double, CGFloat> {
        get { AnimatablePair(progress, rest) }
        set { progress = newValue.first; rest = newValue.second }
    }

    func body(content: Content) -> some View {
        content.scaleEffect(rest * pow(30, progress))
    }
}

/// The two bangs from `Docs/langbang/icon/bangs-picked-2026-12-08.svg`, in its 1024 viewBox, mapped
/// onto a `side`-point square at the centre and grown like `Zoom`. Animating the path rather than
/// scaling a picture keeps the cut-out crisp however large it gets.
private struct BangsShape: Shape {
    var zoom: Double
    var rest: CGFloat
    var tilt: Double
    let side: CGFloat

    var animatableData: AnimatablePair<AnimatablePair<Double, CGFloat>, Double> {
        get { AnimatablePair(AnimatablePair(zoom, rest), tilt) }
        set { zoom = newValue.first.first; rest = newValue.first.second; tilt = newValue.second }
    }

    private static let bangs: Path = {
        var one = Path()
        one.move(to: CGPoint(x: 366, y: 250))
        one.addCurve(to: CGPoint(x: 506, y: 250), control1: CGPoint(x: 366, y: 205), control2: CGPoint(x: 506, y: 205))
        one.addLine(to: CGPoint(x: 466, y: 630))
        one.addCurve(to: CGPoint(x: 406, y: 630), control1: CGPoint(x: 462, y: 664), control2: CGPoint(x: 410, y: 664))
        one.closeSubpath()
        one.addEllipse(in: CGRect(x: 436 - 64, y: 766 - 64, width: 128, height: 128))

        let lean = rotation(8, about: CGPoint(x: 436, y: 512))
        let flip = rotation(180, about: CGPoint(x: 512, y: 512))
        let frame = CGAffineTransform(translationX: -512, y: -512)
            .concatenating(CGAffineTransform(scaleX: 0.92, y: 0.92))
            .concatenating(CGAffineTransform(rotationAngle: -6 * .pi / 180))
            .concatenating(CGAffineTransform(translationX: 512, y: 512))

        var both = Path()
        both.addPath(one, transform: lean.concatenating(frame))
        both.addPath(one, transform: lean.concatenating(flip).concatenating(frame))
        return both
    }()

    private static func rotation(_ degrees: CGFloat, about c: CGPoint) -> CGAffineTransform {
        CGAffineTransform(translationX: -c.x, y: -c.y)
            .concatenating(CGAffineTransform(rotationAngle: degrees * .pi / 180))
            .concatenating(CGAffineTransform(translationX: c.x, y: c.y))
    }

    func path(in rect: CGRect) -> Path {
        let scale = side / 1024 * rest * pow(30, zoom)
        let place = CGAffineTransform(translationX: -512, y: -512)
            .concatenating(CGAffineTransform(scaleX: scale, y: scale))
            .concatenating(CGAffineTransform(rotationAngle: tilt * .pi / 180))
            .concatenating(CGAffineTransform(translationX: rect.midX, y: rect.midY))
        return Self.bangs.applying(place)
    }
}
