import SwiftUI

/// What sits behind a card that has the stage: a blur of what is behind it with the colour pushed up a
/// little, never a flat dark layer (CARDS.md, "Foil and blur"). Over a clip it blurs a still of the
/// paused frame, since no effect can read the player; Reduce Transparency gets an opaque ground.
struct ClipBlurBackdrop: View {
    let url: URL?
    let seconds: Double
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        // The ground sets the size; a filled frame inside a stack would make the stack as wide as the
        // frame and push the card and its button off the screen.
        LBColor.ink
            .overlay {
                if !reduceTransparency {
                    ClipFrame(url: url, seconds: seconds)
                        .blur(radius: LBCard.blurOverClip, opaque: true)
                        .saturation(1.35)
                        .overlay { LBColor.ink.opacity(LBCard.tintOverClip) }
                }
            }
            .clipped()
            .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

extension View {
    /// Steps a light page back behind a card dealt up over it: the page blurs and a paper tint comes
    /// over it. Reduce Transparency covers it with paper instead.
    func paperBlur(_ on: Bool, reduceTransparency: Bool) -> some View {
        blur(radius: on && !reduceTransparency ? LBCard.blurOverPaper : 0)
            .saturation(on && !reduceTransparency ? 1.2 : 1)
            .overlay {
                LBColor.paper.opacity(on ? (reduceTransparency ? 0.94 : LBCard.tintOverPaper) : 0)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
            }
            .animation(LBMotion.backdrop, value: on)
    }

    /// The same over a clip that is already on screen as SwiftUI, such as the round end's.
    func clipBlur(_ on: Bool, reduceTransparency: Bool) -> some View {
        blur(radius: on && !reduceTransparency ? LBCard.blurOverClip : 0)
            .saturation(on && !reduceTransparency ? 1.35 : 1)
            .overlay {
                LBColor.ink.opacity(on ? (reduceTransparency ? 0.9 : LBCard.tintOverClip) : 0)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
            }
            .animation(LBMotion.backdrop, value: on)
    }
}
