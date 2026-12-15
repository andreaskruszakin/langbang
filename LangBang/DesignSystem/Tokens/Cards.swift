import SwiftUI

/// Word cards' measures and timings, read off `Docs/langbang/exercise-v1/cards.html` (version 4, art
/// direction B) at its default dials. Colours live in `LBColor`, curves in `LBMotion`.
enum LBCard {
    /// One card drawn at two sizes. `large` has the stage; `small` sits in a hand, a grid or a pop.
    enum Size {
        case large, small

        var width: CGFloat { self == .large ? 300 : 112 }
        var height: CGFloat { self == .large ? 432 : 150 }
        var corner: CGFloat { self == .large ? 22 : 13 }
        /// The ink frame: 2pt on a large card, 1.5pt on a small one. Epic's rainbow frame is wider.
        var frame: CGFloat { self == .large ? 2 : 1.5 }
        var epicFrame: CGFloat { self == .large ? 2.5 : 2 }
        var drawing: CGFloat { self == .large ? 128 : 56 }
    }

    /// The large card's padding, and the one small text size for everything but the word and meaning.
    static let padding: CGFloat = 18
    static let small: CGFloat = 13.5
    static let word: CGFloat = 58
    /// How far the word's red and blue streaks run below it on the dark card, under the meaning.
    static let spill: CGFloat = 24
    static let meaning: CGFloat = 24
    static let topRow: CGFloat = 24
    static let drawingRow: CGFloat = 136
    static let hear: CGFloat = 44
    static let factLabel: CGFloat = 104
    /// The countdown hairline along the card's top edge.
    static let countdownInset: CGFloat = 24
    static let countdownTop: CGFloat = 8
    static let countdownHeight: CGFloat = 2.5
    /// The card's thickness, seen as a cream edge while it is side-on.
    static let thickness: CGFloat = 3
    /// The lean a card rests at.
    static let restLean: Double = -2
    /// How far a resting large card sways with the phone, in degrees.
    static let sway: Double = 8
    /// The card's depth: SwiftUI's perspective for a 432pt card under the mock's 1100px camera.
    static let perspective: CGFloat = 0.4
    /// A carried card: how much bigger it is off the table, how far a finger pulls it for a full
    /// lean, and how many degrees that lean turns it.
    static let heldScale: CGFloat = 1.04
    static let carryReach: CGFloat = 130
    static let carryTurn: Double = 10
    /// The mark on the back of a large and a small card.
    static let backMark: CGFloat = 120

    /// How far the large card sits below the top of the safe area on the new-word moment, under the
    /// top bar: the mock's 128 from the top of a 390 by 844 screen.
    static let stageTop: CGFloat = 70
    /// The new-word card's top: where the clip's card starts under the top bar's row, plus space for the amount
    /// its right corner rises at the rest lean, so the card's corner stays 12pt clear of the row.
    static let newWordTop: CGFloat = LBFeed.deckTop + 15

    /// Blur behind a card that has the stage: over a clip, and over the collection.
    static let blurOverClip: CGFloat = 24
    static let blurOverPaper: CGFloat = 14
    static let tintOverClip = 0.28
    static let tintOverPaper = 0.5

    /// The round end's hand: how far the fan spreads, and the pivot under the cards.
    static let fan: Double = 24
    static let fanPivot = UnitPoint(x: 0.5, y: 1.9)
    /// The collection's grid.
    static let gridColumnGap: CGFloat = 7
    static let gridRowGap: CGFloat = 10
    /// A burst of gold bangs as a card goes Legendary.
    static let legendaryBurst = 28

    /// The moments, in seconds (CARDS.md, "What moves").
    enum Time {
        /// The deal: the card's flight in, then a beat before it turns.
        static let flight = 0.56
        static let turnDelay = 0.09
        static let turn = 0.62
        /// The new-word card's flight to the hand and the blur clearing.
        static let take = 0.5
        /// Clear the answer before the next speaker appears, including the exit animation.
        static let popTurnAt = 0.22
        static let popTurn = 0.32
        static let popLeave = 0.22
        static let popLeaveAt = StudyRules.afterAnswer - popLeave - 0.06
        /// The round end: one card of the hand every 110ms after the score, then the showcase.
        static let handStart = 0.26
        static let handGap = 0.11
        static let showcaseAt = 2.1
        static let showcaseRise = 0.76
        static let charge = 0.64
        static let chargeTurn = 1.08
        static let flash = 1.38
        static let burst = 1.72
        static let keepGoing = 2.25
        /// The collection deals itself 45ms apart.
        static let gridGap = 0.045
        /// A card dealt up from the collection lifts off for this long before it settles.
        static let lift = 0.43
    }
}

/// Measures the feed's layers share.
enum LBLayout {
    /// The level bar and word count share this tap height and the card lands at its midpoint.
    static let feedTopBar: CGFloat = 44
    static let headerInset: CGFloat = 22
    static let levelWidth: CGFloat = 58
    static let levelGap: CGFloat = 10
    static let wordsGap: CGFloat = 14
    static let wordsWidth: CGFloat = 111
    static let trackHeight: CGFloat = 3
    /// Reserve the same space for the feed labels even before the learner enters Watch.
    static let trackMargins = 2 * headerInset + levelWidth + levelGap + wordsGap + wordsWidth
}
