import SwiftUI

/// The dark study feed's measures (feed-v2, B v5, `picker.html?v=b5` at the values Andreas picked on
/// 14-12-2026). The round is a deck of cards: the clip in front, two cards behind it, your word's
/// card in hand under it.
enum LBFeed {
    /// How strong every red and blue edge, glow, split and trail is, 0...1. One number for all of
    /// them, so the colour stays subtle everywhere.
    static let tint: Double = 0.5
    static var red: Color { LBColor.spillRed.opacity(tint) }
    static var blue: Color { LBColor.spillBlue.opacity(tint) }

    /// The clip's card: inset from the screen's sides, its corner, and how far it starts under the
    /// top of the safe area (the top bar's row sits above it).
    static let inset: CGFloat = 10
    static let corner: CGFloat = 28
    static let deckTop: CGFloat = 45
    /// From the bottom inset (tab bar or home indicator) to the card's bottom edge: the hand row and
    /// the clips-left line live in this room. 116 over the home indicator gives the mock's 150.
    static let deckBottom: CGFloat = 116
    /// Each card behind the clip sits this much lower and this much smaller, and fades.
    static let behindDrop: CGFloat = 9
    static let behindShrink: CGFloat = 0.04
    static let behindCount = 2
    /// A card thrown past this many points up leaves; short of it, it springs back.
    static let throwDistance: CGFloat = 80

    /// Your word's card in hand, bottom left.
    static let handWidth: CGFloat = 172
    static let handHeight: CGFloat = 62
    static let pips = 10
    /// The Banger button when it is a button, and the icon left in its place when it is a double tap.
    static let banger: CGFloat = 64
    static let bangerIcon: CGFloat = 44
    static let tools: CGFloat = 44

    /// Where Banger lives. A double tap on the clip is the default; the big glass button stays for
    /// comparison.
    static let bangerPlacement: BangerPlacement = .doubleTap

    /// The red dot's flight from the new word into your card, and how long each trail lasts.
    static let dotFlight = 0.68
    static let dotTrail = 0.42

    /// The new-word card's dark face: #141415.
    static let cardFace: CardFace = .dark
}

/// How a clip is marked a Banger.
enum BangerPlacement {
    /// A 64pt glass button at the bottom right.
    case button
    /// A double tap on the clip turns it on (never off); a 44pt icon shows it.
    case doubleTap
}

/// Which paper a word card is printed on.
enum CardFace {
    /// The warm white card used everywhere outside the feed.
    case paper
    /// The feed's near-black card, its drawing stamped in light ink.
    case dark
}

extension LBColor {
    /// The spill's red and blue, #ff4a1c and #2f7dff, always drawn at `LBFeed.tint`.
    static let spillRed = Color(red: 1.0, green: 0.290, blue: 0.110)
    static let spillBlue = Color(red: 0.184, green: 0.490, blue: 1.0)
    /// The dark card face, #141415, and the cards behind the clip, #19191b.
    static let cardDark = Color(red: 0.078, green: 0.078, blue: 0.082)
    static let deckBehind = Color(red: 0.098, green: 0.098, blue: 0.106)
    /// Your word's card in hand, #151516.
    static let handCard = Color(red: 0.082, green: 0.082, blue: 0.086)
    /// A subtitle chip's dark glass.
    static let chip = Color(red: 0.07, green: 0.07, blue: 0.078).opacity(0.62)
}

extension Font {
    /// The feed's headlines: SF Expanded, heavy. Set in capitals where used.
    static func expanded(_ size: CGFloat, weight: Font.Weight = .heavy) -> Font {
        .system(size: size, weight: weight).width(.expanded)
    }
}
