import SwiftUI

/// The opening of the app. The system launch screen is plain black (`LaunchBackground`) while the
/// app loads its first clip. Then the black clears and the two glass bangs from the icon fly in from
/// the left and right edges, slam together in the middle with a hit in the hand and a burst, and
/// shrink away over the live feed. Reduce Motion shows them in place and fades. Hit testing is off,
/// so the app underneath is live throughout.
struct Preloader: View {
    let onFinished: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var curtain = true
    @State private var arrived = false
    @State private var squash = false
    @State private var hits = 0
    @State private var gone = false

    /// The glass picture's size in points; both bangs are cut from it, so together they are the icon.
    private let side: CGFloat = 320
    /// How long the bangs take to cross from the edges to the middle.
    private let flight = 0.24

    var body: some View {
        GeometryReader { screen in
            let travel = screen.size.width / 2 + side
            ZStack {
                Color.black.opacity(curtain ? 1 : 0)

                ZStack {
                    half(.first)
                        .offset(x: arrived ? 0 : -travel)
                        .rotationEffect(.degrees(arrived ? 0 : -14))
                    half(.second)
                        .offset(x: arrived ? 0 : travel)
                        .rotationEffect(.degrees(arrived ? 0 : 14))
                }
                .scaleEffect(x: squash ? 1.16 : 1, y: squash ? 0.9 : 1)
                .bangBurst(trigger: hits, pieces: 22, reach: 230)
                .scaleEffect(gone ? 0.7 : 1)
                .opacity(gone ? 0 : 1)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task { await play() }
    }

    /// One bang, cut out of the launch picture along its own outline so the glass and gloss stay.
    private func half(_ part: BangsShape.Part) -> some View {
        Image("LaunchMark")
            .resizable()
            .frame(width: side, height: side)
            .mask {
                BangsShape(part: part, side: side)
                    .fill()
                    .overlay { BangsShape(part: part, side: side).stroke(lineWidth: 2) }
            }
    }

    private func play() async {
        Haptics.warmUp()
        await waitUntilSmooth()
        if reduceMotion {
            arrived = true
            Haptics.impact()
            withAnimation(.easeOut(duration: 0.2)) { curtain = false }
            try? await Task.sleep(for: .milliseconds(500))
            withAnimation(.easeOut(duration: 0.25)) { gone = true }
            try? await Task.sleep(for: .milliseconds(270))
            onFinished()
            return
        }
        // Flight: the bangs speed up into each other, and the black clears under them so they land
        // on the app itself. The phone swells with them.
        Haptics.flight()
        withAnimation(.easeIn(duration: flight)) { arrived = true }
        withAnimation(.easeOut(duration: flight)) { curtain = false }
        try? await Task.sleep(for: .seconds(flight))
        // Impact: the hit is played here rather than scheduled from the start, so it lands on the
        // frame they meet even if a frame ran late. They squash wide, spring back, pieces fly out.
        Haptics.impact()
        hits += 1
        withAnimation(.easeOut(duration: 0.06)) { squash = true }
        try? await Task.sleep(for: .milliseconds(60))
        withAnimation(.spring(response: 0.32, dampingFraction: 0.45)) { squash = false }
        try? await Task.sleep(for: .milliseconds(380))
        // Exit: quicker than the entrance, back into the screen.
        withAnimation(.easeIn(duration: 0.2)) { gone = true }
        try? await Task.sleep(for: .milliseconds(220))
        onFinished()
    }

    /// Holds the black while the app loads its first clip, which blocks the main thread for a moment.
    /// An animation started then would be skipped, so wait for ten quick frames in a row (or give
    /// up after two and a half seconds), and keep the black up for at least half a second.
    private func waitUntilSmooth() async {
        let start = Date.now
        var calm = 0
        while Date.now.timeIntervalSince(start) < 2.5 {
            let tick = Date.now
            try? await Task.sleep(for: .milliseconds(16))
            calm = Date.now.timeIntervalSince(tick) < 0.04 ? calm + 1 : 0
            if calm >= 10, Date.now.timeIntervalSince(start) > 0.5 { return }
        }
    }
}

/// One of the two bangs from `Docs/langbang/icon/bangs-picked-2026-12-08.svg`, in its 1024 viewBox,
/// mapped onto a `side`-point square at the centre. `LaunchMark` is drawn from the same SVG, so the
/// outline lines up with the picture exactly and works as a clean cut between the two.
private struct BangsShape: Shape {
    enum Part { case first, second }
    let part: Part
    let side: CGFloat

    private static let bang: Path = {
        var one = Path()
        one.move(to: CGPoint(x: 366, y: 250))
        one.addCurve(to: CGPoint(x: 506, y: 250), control1: CGPoint(x: 366, y: 205), control2: CGPoint(x: 506, y: 205))
        one.addLine(to: CGPoint(x: 466, y: 630))
        one.addCurve(to: CGPoint(x: 406, y: 630), control1: CGPoint(x: 462, y: 664), control2: CGPoint(x: 410, y: 664))
        one.closeSubpath()
        one.addEllipse(in: CGRect(x: 436 - 64, y: 766 - 64, width: 128, height: 128))
        return one
    }()

    private static let frame = CGAffineTransform(translationX: -512, y: -512)
        .concatenating(CGAffineTransform(scaleX: 0.92, y: 0.92))
        .concatenating(CGAffineTransform(rotationAngle: -6 * .pi / 180))
        .concatenating(CGAffineTransform(translationX: 512, y: 512))

    private static func rotation(_ degrees: CGFloat, about c: CGPoint) -> CGAffineTransform {
        CGAffineTransform(translationX: -c.x, y: -c.y)
            .concatenating(CGAffineTransform(rotationAngle: degrees * .pi / 180))
            .concatenating(CGAffineTransform(translationX: c.x, y: c.y))
    }

    func path(in rect: CGRect) -> Path {
        let lean = Self.rotation(8, about: CGPoint(x: 436, y: 512))
        let own = part == .first ? lean : lean.concatenating(Self.rotation(180, about: CGPoint(x: 512, y: 512)))
        let scale = side / 1024
        let place = CGAffineTransform(translationX: -512, y: -512)
            .concatenating(CGAffineTransform(scaleX: scale, y: scale))
            .concatenating(CGAffineTransform(translationX: rect.midX, y: rect.midY))
        return Self.bang.applying(own.concatenating(Self.frame).concatenating(place))
    }
}
