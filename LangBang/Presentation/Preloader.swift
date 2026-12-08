import SwiftUI

/// The opening of the app. The system launch screen shows the glass ¡! from the icon on black
/// (`LaunchMark`, rendered by scripts/render-icon.mjs); this view starts on the very same picture,
/// so the hand-off is invisible. Once the app has finished loading its first clip, the bangs turn
/// into a cut-out and grow until the app shows through them: TunnelVision's portal, with a wind-up,
/// a spring and a haptic swell. Reduce Motion fades instead. Hit testing is off, so the app underneath is live throughout.
struct Preloader: View {
    let onFinished: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var windUp = false
    @State private var portal = false
    @State private var lit = true
    @State private var gone = false

    /// The launch image's size in points. The launch screen centres it on the full screen.
    private let side: CGFloat = 200

    var body: some View {
        ZStack {
            // Black with the bangs cut out of it. The hole appears as the lit bangs hand over to it.
            Color.black
                .mask {
                    Rectangle()
                        .overlay {
                            mark
                                .modifier(Zoom(progress: portal ? 1 : 0, rest: windUp ? 0.9 : 1))
                                .rotationEffect(.degrees(tilt))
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
            withAnimation(.easeOut(duration: 0.3)) { gone = true }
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
        try? await Task.sleep(for: .milliseconds(650))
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
