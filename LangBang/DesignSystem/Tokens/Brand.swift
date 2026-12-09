import SwiftUI

/// LangBang's palette: TunnelVision's black ground, gray rounded cards and white primary actions,
/// with the icon's red as the one accent. Red marks only what matters (the new word, the spoken word,
/// a save, a catch), so it still means something when it shows.
enum LBColor {
    // Ground and surfaces (TunnelVision's DSColors values)
    static let ink = Color.black
    static let inkRaised = Color(white: 0.10)
    static let card = Color(white: 0.12)
    static let cardPressed = Color(white: 0.15)
    static let sheet = Color(red: 0.1098, green: 0.1098, blue: 0.1192)
    static let sheetRow = Color(white: 0.16)
    static let hairline = Color.white.opacity(0.08)

    // Text
    static let text = Color.white
    static let textMuted = Color(red: 0.6, green: 0.6, blue: 0.61)
    static let textUpcoming = Color.white.opacity(0.6)

    // Accent: the icon's red, hsl(356 92% 46%). White on it measures 4.7:1.
    static let accent = Color(red: 0.90, green: 0.06, blue: 0.12)
    static let onAccent = Color.white
    /// The red for text and thin marks on black, where the deep red falls under 4.5:1: the icon's
    /// highlight, about 7.5:1 on black.
    static let accentText = Color(red: 1.0, green: 0.40, blue: 0.36)
    /// The icon's ground, for the edges of a celebration.
    static let oxblood = Color(red: 0.165, green: 0.02, blue: 0.027)
    static let highlighter = Color(red: 0.90, green: 0.06, blue: 0.12).opacity(0.34)

    // Primary button (white pill, black label)
    static let primary = Color.white
    static let onPrimary = Color.black

    // Paper: every card and sheet in the study flow (option F in exercise-v1/proposals.html).
    static let paper = Color(red: 0.965, green: 0.957, blue: 0.937)
    static let paperInk = Color(red: 0.078, green: 0.078, blue: 0.078)
    static let paperMuted = Color(red: 0.416, green: 0.416, blue: 0.416)
    /// Answers, chips and tab tracks on paper.
    static let paperFill = Color.black.opacity(0.06)
    /// Empty pips on paper.
    static let paperPip = Color.black.opacity(0.14)
    /// The red for text on paper, where the bright accent falls under 4.5:1: the cheeky line, +EXP.
    static let accentOnPaper = Color(red: 0.769, green: 0.047, blue: 0.102)
    /// The top bar's pills and the bottom row's buttons over a clip.
    static let pill = Color(red: 0.173, green: 0.173, blue: 0.180).opacity(0.66)
    static let pillOnClip = Color(white: 0.118).opacity(0.55)
    /// A right answer.
    static let right = Color(red: 0.13, green: 0.60, blue: 0.33)

    // Onboarding, drawn on paper (exercise-v1/onboarding.html, "On the nose" on paper).
    /// Option rows, chips, reviews and the plan card on paper.
    static let paperCard = Color.white
    /// A picked option or chip: the accent at 11% over the card.
    static let paperPicked = Color(red: 0.989, green: 0.897, blue: 0.903)
    /// The hairline ring of a floating card on paper.
    static let paperEdge = paperInk.opacity(0.1)
    /// The ink a floating card's drop shadow is mixed from.
    static let paperShadow = paperInk.opacity(0.14)
    /// The lock screen in the reminder preview, and the glass of the banner on it.
    static let lockScreen = Color(white: 0.043)
    static let lockBanner = Color.white.opacity(0.16)
    /// The card back under the top one on Ready: the accent mixed 55% with black.
    /// The light red among onboarding's thrown bangs.
    static let burstLight = Color(red: 1.0, green: 0.541, blue: 0.451)
    /// Check's right answer: the green at 26% over the card.
    static let rightOnPaper = Color(red: 0.774, green: 0.896, blue: 0.825)
    static let cardBackDeep = Color(red: 0.495, green: 0.033, blue: 0.066)

    // Word cards (exercise-v1/cards.html, version 4).
    /// The card's warm white paper, #FCFBF8.
    static let cardPaper = Color(red: 0.988, green: 0.984, blue: 0.973)
    /// Labels on a card: the mock's second gray, #6B6862.
    static let cardMuted = Color(red: 0.420, green: 0.408, blue: 0.384)
    /// The cream edge seen while a card is side-on, #E4E0D6.
    static let cardEdge = Color(red: 0.894, green: 0.878, blue: 0.839)
    /// The table shadow under a card, rgba(20,20,20,.42).
    static let cardShadow = paperInk.opacity(0.42)
    /// Legendary's black card, #0E0E0E, and its pale labels, #DCD7CE.
    static let legendaryCard = Color(white: 0.055)
    static let legendaryMuted = Color(red: 0.863, green: 0.843, blue: 0.808)
    /// Legendary's gold frame, #C9A02C.
    static let gold = Color(red: 0.788, green: 0.627, blue: 0.173)
    static let goldLight = Color(red: 0.953, green: 0.812, blue: 0.388)
    /// Epic's chip and violet, #6A4CF0 on #EFEBFF.
    static let epic = Color(red: 0.416, green: 0.298, blue: 0.941)
    static let epicChip = Color(red: 0.937, green: 0.922, blue: 1.0)
    /// Epic's rainbow frame, in order round the card.
    static let epicFrame: [Color] = [
        Color(red: 0.482, green: 0.361, blue: 1.0), Color(red: 0.098, green: 0.761, blue: 0.910),
        Color(red: 0.239, green: 0.863, blue: 0.518), Color(red: 1.0, green: 0.824, blue: 0.247),
        Color(red: 1.0, green: 0.361, blue: 0.541), Color(red: 0.482, green: 0.361, blue: 1.0),
    ]
    /// The faint gray of a card not met yet in the collection.
    static let cardUnmet = paperInk.opacity(0.06)
}

/// System type throughout, as in TunnelVision: bold titles, regular body, Hiragino for Japanese.
enum LBFont {
    static func title(_ size: CGFloat) -> Font { .system(size: size, weight: .bold) }

    static func japanese(_ size: CGFloat, weight: Font.Weight = .bold) -> Font {
        .system(size: size, weight: weight)
    }

    /// Onboarding's headlines: heavy, set tight.
    static func headline(_ size: CGFloat) -> Font { .system(size: size, weight: .heavy) }

    static let body = Font.system(size: 15, weight: .regular)
    static let caption = Font.system(size: 12, weight: .regular)
}

/// Motion: 0.1s for anything that answers a finger, springs for arrivals, quicker exits.
enum LBMotion {
    static let press = Animation.easeOut(duration: 0.1)
    static let arrive = Animation.spring(response: 0.34, dampingFraction: 0.82)
    static let pop = Animation.spring(response: 0.3, dampingFraction: 0.7)
    static let leave = Animation.easeIn(duration: 0.16)
    static let fly = Animation.timingCurve(0.22, 1, 0.36, 1, duration: 0.42)
    /// The one shine across a new-word card as it lands, after a short wait.
    static let sheen = Animation.timingCurve(0.22, 1, 0.36, 1, duration: 1.1).delay(0.3)
    /// A countdown hairline: linear, so its length reads as time left.
    static func countdown(_ seconds: Double) -> Animation { .linear(duration: seconds) }

    // Onboarding (ONBOARDING.md, "Fun pass"). One spring for every arrival: the mock's
    // `cubic-bezier(.3, 1.56, .45, 1)` over 380 ms peaks about 10% past its target, and a SwiftUI
    // spring with a bounce of 0.4 overshoots by the same amount, which matched it by eye.
    static let onboard = Animation.spring(duration: LBOnboard.Dials.pageMove, bounce: 0.4)
    /// Bang flying between his places.
    static let bangFly = Animation.spring(duration: 0.56, bounce: 0.4)
    /// The screen that is leaving: 160 ms, faster than anything arriving.
    static let screenLeave = Animation.easeIn(duration: 0.16)
    /// A picked row's red tint filling from the left.
    static let tintFill = Animation.timingCurve(0.22, 1, 0.36, 1, duration: 0.32)
    /// Reviews sliding in on Good news, 160 ms apart.
    static let reviewGap = 0.16
    /// The reminder banner springing up onto the lock screen.
    static let banner = Animation.spring(duration: 0.62, bounce: 0.4)
    /// A curve drawing itself on Result: ease-out over 1.3 seconds.
    static let draw = Animation.timingCurve(0.22, 1, 0.36, 1, duration: 1.3)
    /// How long each line holds on Building before it rolls up into the next.
    static let buildingLine: Duration = .milliseconds(860)
    /// Ready's top card turning over.
    static let flip = Animation.spring(duration: 0.85, bounce: 0.4)

    // Word cards (exercise-v1/cards.html, version 4).
    /// The arrival spring of the mock, `cubic-bezier(.3, 1.56, .45, 1)`.
    static let cardArrive = Animation.spring(duration: 0.5, bounce: 0.4)
    /// The turn, every segment on `cubic-bezier(.45, 0, .2, 1)`.
    static let turnCurve = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0.45, y: 0),
                                            endControlPoint: UnitPoint(x: 0.2, y: 1))
    /// A carried card let go: it springs back to where it rests.
    static let cardDrop = Animation.spring(duration: 0.45, bounce: 0.3)
    /// A card leaving into a counter or a pill.
    static let cardTake = Animation.timingCurve(0.5, 0, 0.3, 1, duration: LBCard.Time.take)
    /// The table shadow settling back after a lift, and the blur coming and going.
    static let cardShadow = Animation.timingCurve(0.22, 1, 0.36, 1, duration: 0.3)
    static let backdrop = Animation.timingCurve(0.22, 1, 0.36, 1, duration: 0.5)
}

/// TunnelVision's primary button: a white pill with a black label. `bang` makes it red, for the one
/// action that earns a reward on its screen.
struct PrimaryPillStyle: ButtonStyle {
    var bang = false
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 17, weight: .semibold))
            .foregroundStyle(isEnabled ? (bang ? LBColor.onAccent : LBColor.onPrimary) : LBColor.textMuted)
            .frame(maxWidth: .infinity)
            .frame(height: 54)
            .background(isEnabled ? (bang ? LBColor.accent : LBColor.primary) : LBColor.card, in: Capsule())
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(LBMotion.press, value: configuration.isPressed)
    }
}

/// Scales a control down a little while pressed.
struct PressStyle: ButtonStyle {
    var scale: CGFloat = 0.97

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
            .animation(LBMotion.press, value: configuration.isPressed)
    }
}
