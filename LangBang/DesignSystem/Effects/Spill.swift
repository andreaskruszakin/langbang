import SwiftUI

/// The values behind B v5's spill: the reeded glass the cut between clips runs through, and the
/// word's red and blue streaks. `.feed` is the set picked in the web prototype
/// (`Docs/langbang/feed-v2/picker.html`, B v5's defaults); the feed reads it, the lab tunes it.
nonisolated struct SpillStyle: Equatable, Sendable {
    /// Vertical glass ribs across the picture.
    var ribs: Double = 22
    /// How far, in points, each rib bends what is behind it at full smear.
    var refract: CGFloat = 12
    /// The motion blur along y at full smear, in points.
    var blur: CGFloat = 40
    /// How far red and blue part in the glass at full smear, in points, before `tint`.
    var disperse: CGFloat = 8
    /// The light on each rib's edge, 0...1.
    var sheen: Double = 0.1
    /// Every red and blue in the smear and the spill is scaled by this. Kept at half: subtle.
    var tint: Double = 0.5
    var red = Color(red: 1, green: 0x4a / 255, blue: 0x1c / 255)
    var blue = Color(red: 0x2f / 255, green: 0x7d / 255, blue: 1)
    /// Uneven drips: how much a streak's length dips from column to column.
    var drip: Double = 0.5
    /// The row of the word the streaks are pulled from, as a fraction of its height.
    var row: Double = 0.78

    static let feed = SpillStyle()
    static let swipe = SpillStyle(ribs: 16, refract: 22, blur: 66, disperse: 14, sheen: 0.06, tint: 0.68)

    /// The furthest any smear sample lands from its pixel, so SwiftUI draws enough around the layer.
    var smearReach: CGSize {
        CGSize(width: refract * 0.6 + 1, height: blur + disperse * 1.5 + 1)
    }
}

extension View {
    /// Smears the view as if seen through moving reeded glass. `progress` 0 leaves it untouched (no
    /// shader runs), 1 is the full smear. Under Reduce Motion there is no smear: the view fades out
    /// as progress rises, so a cut between clips becomes a cross-fade.
    ///
    /// SwiftUI shaders can't read a playing `AVPlayerLayer`, so the feed runs this on a still from
    /// `FrameGrab` while the next clip comes in under it.
    func glassSmear(progress: Double, style: SpillStyle = .feed) -> some View {
        modifier(GlassSmear(progress: progress, style: style))
    }

    /// Runs the word's red and blue streaks `length` points down below the view, fading as they go.
    /// The streaks draw outside the view's frame and take no layout room. `run` (0...1) animates
    /// how far of `length` they have reached; Reduce Motion shows them at full length at once.
    func spill(length: CGFloat, run: Double = 1, style: SpillStyle = .feed) -> some View {
        modifier(WordSpill(length: length, run: run, style: style))
    }
}

private struct GlassSmear: ViewModifier, Animatable {
    var progress: Double
    let style: SpillStyle
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    func body(content: Content) -> some View {
        let p = min(max(progress, 0), 1)
        if systemReduceMotion || LaunchOptions.current.reduceMotion {
            content.opacity(1 - p)
        } else {
            content.visualEffect { [style] view, proxy in
                view.layerEffect(
                    ShaderLibrary.glassSmear(
                        .float2(proxy.size),
                        .float(p),
                        .float(style.ribs),
                        .float(style.refract),
                        .float(style.blur),
                        .float(style.disperse),
                        .float(style.sheen),
                        .float(style.tint)),
                    maxSampleOffset: style.smearReach,
                    isEnabled: p > 0)
            }
        }
    }
}

private struct WordSpill: ViewModifier, Animatable {
    let length: CGFloat
    var run: Double
    let style: SpillStyle
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion

    var animatableData: Double {
        get { run }
        set { run = newValue }
    }

    func body(content: Content) -> some View {
        let still = systemReduceMotion || LaunchOptions.current.reduceMotion
        let reach = still ? 1 : min(max(run, 0), 1)
        // The layer grows by `length` below the word so the streaks have pixels to land in, and the
        // negative padding gives that room back to the layout.
        content
            .padding(.bottom, length)
            .visualEffect { [style, length] view, proxy in
                view.layerEffect(
                    ShaderLibrary.wordSpill(
                        .float(proxy.size.height - length),
                        .float(length),
                        .float(reach),
                        .float(style.row),
                        .float(style.drip),
                        .float(1.3),
                        .float(style.tint),
                        .color(style.red),
                        .color(style.blue)),
                    maxSampleOffset: CGSize(width: 11, height: length + (proxy.size.height - length) * (1 - style.row) + 4))
            }
            .padding(.bottom, -length)
    }
}

enum Spill {
    /// Compiles both shaders off the first frame that needs them, as `CardFinish.warmUp` does.
    static func warmUp() async {
        let zero = Shader.Argument.float(0)
        let smear = ShaderLibrary.glassSmear(.float2(1, 1), zero, zero, zero, zero, zero, zero, zero)
        let word = ShaderLibrary.wordSpill(zero, zero, zero, zero, zero, zero, zero, .color(.clear), .color(.clear))
        try? await smear.compile(as: .layerEffect)
        try? await word.compile(as: .layerEffect)
    }
}
