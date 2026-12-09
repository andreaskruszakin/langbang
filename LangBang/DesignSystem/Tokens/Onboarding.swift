import SwiftUI

/// Onboarding's measures, read off `Docs/langbang/exercise-v1/onboarding.html` at its default dials
/// (headline 34, button 56, option corner 16). Colours live in `LBColor`, motion in `LBMotion`.
enum LBOnboard {
    /// The side margin of options, cards and the button.
    static let gutter: CGFloat = 20
    /// Headings sit a little further in than the options under them.
    static let headingInset: CGFloat = 24
    static let headingTop: CGFloat = 24
    static let headingToBody: CGFloat = 24
    static let headline: CGFloat = 34
    /// Hello's headline, ten points over the rest.
    static let hero: CGFloat = 44
    static let subtitle: CGFloat = 16

    static let back: CGFloat = 40
    static let track: CGFloat = 6
    static let barTop: CGFloat = 8

    static let button: CGFloat = 56
    static let textButton: CGFloat = 40
    static let dockBottom: CGFloat = 8

    static let option: CGFloat = 58
    static let optionCorner: CGFloat = 16
    static let optionGap: CGFloat = 8
    static let chip: CGFloat = 48
    static let answer: CGFloat = 72

    /// The big cards (Good news, the curve) and the smaller ones (reviews, facts, the plan).
    static let cardCorner: CGFloat = 24
    static let smallCorner: CGFloat = 20
    static let lockCorner: CGFloat = 32
    static let lockHeight: CGFloat = 300

    /// Building's bar.
    static let buildingBar = CGSize(width: 198, height: 8)

    /// Ready's card backs.
    static let cardBack = CGSize(width: 150, height: 210)
    static let cardBackCorner: CGFloat = 18

    /// Hello's drifting word pills: points per second, and the row height.
    static let pillDrift: CGFloat = 14
    static let pill: CGFloat = 48
}
