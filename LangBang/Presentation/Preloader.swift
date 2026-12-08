import SwiftUI

/// The opening of the app. The system launch screen shows the glass ¡! from the icon on black
/// (`LaunchMark`, rendered by scripts/render-icon.mjs); this view starts on the very same picture,
/// so the hand-off is invisible. Once the app has finished loading its first clip, the bangs turn
/// into a cut-out and grow until the app shows through them: TunnelVision's portal, on one ease-out
/// curve. Reduce Motion fades instead. Hit testing is off, so the app underneath is live throughout.
struct Preloader: View {
    let onFinished: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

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
                                .scaleEffect(portal ? 30 : 1)
                                .opacity(portal ? 1 : 0)
                                .blendMode(.destinationOut)
                        }
                        .compositingGroup()
                }

            // The lit bangs grow with the hole and fade fast, so the red becomes the window.
            mark
                .scaleEffect(portal ? 30 : 1)
                .opacity(lit ? 1 : 0)
        }
        .opacity(gone ? 0 : 1)
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task { await play() }
    }

    private var mark: some View {
        Image("LaunchMark")
            .resizable()
            .frame(width: side, height: side)
    }

    private func play() async {
        await waitUntilSmooth()
        if reduceMotion {
            withAnimation(.easeOut(duration: 0.3)) { gone = true }
            try? await Task.sleep(for: .milliseconds(320))
            onFinished()
            return
        }
        // One long ease-out: fast at the start so it reads as a push, slow at the end so it lands.
        withAnimation(.timingCurve(0.22, 1, 0.36, 1, duration: 0.9)) { portal = true }
        withAnimation(.easeOut(duration: 0.22)) { lit = false }
        try? await Task.sleep(for: .milliseconds(480))
        withAnimation(.easeOut(duration: 0.32)) { gone = true }
        try? await Task.sleep(for: .milliseconds(340))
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
