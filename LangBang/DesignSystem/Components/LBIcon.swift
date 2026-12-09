import SwiftUI

/// LangBang's own icons, drawn from the ¡! mark's tapered stroke and round dot (direction A,
/// picked 08-12-2026). The art is template SVG in `Assets.xcassets/Icons`, exported by
/// `Docs/langbang/icons/build.mjs`, so a view tints it with `foregroundStyle`.
/// A selected state reads by tint and colour, never by swapping to another icon.
enum LBIcon: String {
    case watch, saved, talk, replay, slow, subtitles, line, share, caught, streak, hear, settings
    /// The study flow's eight, added 09-12-2026: the like button, Report, autoplay, EXP, words seen,
    /// the test, a word moving up a level, and More.
    case banger, report, auto, level, seen, test, levelup, more
    /// Onboarding's eleven, added 09-12-2026: one to four bangs for Level, the five reasons on Why
    /// (the fifth is `streak`), and the three daily goals.
    case lv1, lv2, lv3, lv4, trip, anime, crush, work, quick, session, night
    /// Word cards' seven, added 09-12-2026: three kinds of word (the other four reuse onboarding's
    /// heart, bolt, sparkle and clock) and the four statuses, token, gem, star and crown. A word's own
    /// drawing is looked up by the content's `art` key instead, so a newly exported one needs no case.
    case food, place, thing, st1, st2, st3, st4

    /// The asset name, for APIs that take one, such as `Tab`.
    var name: String { "icon-\(rawValue)" }

    /// The icon in a square of `size` points. Decorative: the control around it carries the label.
    func image(_ size: CGFloat) -> some View {
        Image(name)
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }

    /// The one move this icon makes when its control is pressed, at its peak.
    fileprivate var pressPeak: IconPose {
        switch self {
        case .replay: IconPose(turn: -55)
        case .share: IconPose(x: 3, y: -1)
        case .slow: IconPose(x: -2)
        case .line, .saved: IconPose(y: 2)
        case .auto: IconPose(x: 3)
        case .levelup: IconPose(y: -3)
        case .banger: IconPose(turn: 22.5, scale: 1.18)
        default: IconPose(scale: 1.14)
        }
    }
}

private struct IconPose {
    var turn: Double = 0
    var x: CGFloat = 0
    var y: CGFloat = 0
    var scale: CGFloat = 1
}

extension View {
    /// Plays `icon`'s move once each time `trigger` changes. Never loops; Reduce Motion skips it.
    func iconPress(_ icon: LBIcon, trigger: Int) -> some View {
        modifier(IconPress(peak: icon.pressPeak, trigger: trigger))
    }
}

private struct IconPress: ViewModifier {
    let peak: IconPose
    let trigger: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.keyframeAnimator(initialValue: IconPose(), trigger: reduceMotion ? 0 : trigger) { view, pose in
            view
                .rotationEffect(.degrees(pose.turn))
                .offset(x: pose.x, y: pose.y)
                .scaleEffect(pose.scale)
        } keyframes: { _ in
            // Out over 0.13s, back on a snappy spring: about 0.32s in all.
            KeyframeTrack(\.turn) {
                CubicKeyframe(peak.turn, duration: 0.13)
                SpringKeyframe(0, duration: 0.19, spring: .snappy)
            }
            KeyframeTrack(\.x) {
                CubicKeyframe(peak.x, duration: 0.13)
                SpringKeyframe(0, duration: 0.19, spring: .snappy)
            }
            KeyframeTrack(\.y) {
                CubicKeyframe(peak.y, duration: 0.13)
                SpringKeyframe(0, duration: 0.19, spring: .snappy)
            }
            KeyframeTrack(\.scale) {
                CubicKeyframe(peak.scale, duration: 0.13)
                SpringKeyframe(1, duration: 0.19, spring: .snappy)
            }
        }
    }
}
