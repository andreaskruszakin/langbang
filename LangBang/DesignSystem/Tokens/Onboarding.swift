import SwiftUI

/// Onboarding's measures, read off `Docs/langbang/exercise-v1/onboarding-v2.html` at its default dials.
/// Colours live in `LBColor`. The values Andreas can tune in the mock's panel are in `Dials`, so a
/// config copied from it is one edit there.
enum LBOnboard {
    /// The mock's dials panel, at its defaults (09-12-2026).
    enum Dials {
        /// Bang's height on the question screens.
        static let bang: CGFloat = 72
        /// How far a picked row overshoots as it pops.
        static let pickPunch: CGFloat = 1.04
        /// The mock's "Spring bounce" dial, 35%, which draws `cubic-bezier(.3, 1.56, .45, 1)`.
        static let springBounce = 0.35
        /// The gap between pieces rising in, in seconds.
        static let stagger = 0.045
        /// How long a piece takes to rise in.
        static let pageMove = 0.38
        static let headline: CGFloat = 34
    }

    /// Where the question screens put things, measured down from the top of the safe area. The
    /// headline's last line always sits on `headlineBottom`, so Bang, his bubble and the options
    /// never move when a headline is one line or two.
    enum Place {
        static let headlineBottom: CGFloat = 146
        /// The top of the space a headline may grow into, under the top bar.
        static let headlineTop: CGFloat = 54
        /// Bang's centre on a question screen, and the middle of his bubble.
        static let bang = CGPoint(x: 54, y: 190)
        /// The bubble's sides.
        static let bubbleLeading: CGFloat = 98
        static let bubbleTrailing: CGFloat = 22
        /// Where the options start.
        static let bodyTop: CGFloat = 242
        /// Hello: Bang over the pills.
        static let helloBang: CGFloat = 212
        static let helloBangSize: CGFloat = 186
        /// Radius of the paper glow behind Bang on Hello.
        static let helloGlow: CGFloat = 170
        static let pillsTop: CGFloat = 14
        static let pillsHeight: CGFloat = 396
        /// Good news: on the big card's top right corner, tilted.
        static let newsBang = CGPoint(x: -60, y: 122)
        static let newsBangSize: CGFloat = 58
        static let newsTilt: Double = 14
        static let newsTop: CGFloat = 78
        /// Building: centred over the lines.
        static let buildingBang: CGFloat = 232
        static let buildingBangSize: CGFloat = 120
        static let buildingLines: CGFloat = 370
    }

    /// The side margin of options, cards and the button.
    static let gutter: CGFloat = 20
    /// Headings sit a little further in than the options under them.
    static let headingInset: CGFloat = 24
    static let headingTop: CGFloat = 24
    static let headingToBody: CGFloat = 24
    static let headline: CGFloat = Dials.headline
    /// Hello's headline, ten points over the rest.
    static let hero: CGFloat = 44
    static let subtitle: CGFloat = 16

    static let back: CGFloat = 40
    static let track: CGFloat = 8
    /// The flame at the end of the track.
    static let flame: CGFloat = 26
    static let barTop: CGFloat = 8

    static let button: CGFloat = 56
    static let textButton: CGFloat = 40
    static let dockBottom: CGFloat = 8

    static let option: CGFloat = 58
    /// The bare icon in front of an option's label.
    static let optionIcon: CGFloat = 28
    static let optionCorner: CGFloat = 16
    static let optionGap: CGFloat = 8
    static let chip: CGFloat = 48
    static let answer: CGFloat = 72

    /// The big cards (Good news, the curve) and the smaller ones (reviews, facts, the plan).
    static let cardCorner: CGFloat = 24
    static let smallCorner: CGFloat = 20
    static let lockCorner: CGFloat = 32
    static let lockHeight: CGFloat = 286

    /// Building's bar.
    static let buildingBar = CGSize(width: 198, height: 8)

    /// Ready's card backs.
    static let cardBack = CGSize(width: 142, height: 198)
    static let cardBackCorner: CGFloat = 18

    /// Hello's drifting word pills: points per second, and the row height.
    static let pillDrift: CGFloat = 14
    static let pill: CGFloat = 48
}
