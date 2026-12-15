import Foundation

/// What a word's card has earned (Docs/langbang/exercise-v1/CARDS.md, "How a card earns its status").
/// Every card starts Common, words the placement check marked known included, and each right answer
/// about the word in a check moves it up one, to Legendary after three. Nothing moves it down. The raw
/// value is the status's place on the ladder, 1 to 4.
enum CardStatus: Int, CaseIterable, Comparable, Codable {
    case common = 1, rare, epic, legendary

    /// Right answers it takes to hold the top status.
    static let rightAnswersToTop = 3

    /// The status a number of right answers has earned: that number plus one, capped at Legendary.
    init(rightAnswers: Int) {
        self = CardStatus(rawValue: min(max(rightAnswers, 0), Self.rightAnswersToTop) + 1) ?? .common
    }

    var title: String {
        switch self {
        case .common: "Common"
        case .rare: "Rare"
        case .epic: "Epic"
        case .legendary: "Legendary"
        }
    }

    /// The line along the card's bottom that says what earned it.
    var earned: String {
        switch self {
        case .common: "New"
        case .rare: "Right once"
        case .epic: "Right twice"
        case .legendary: "Right 3 times"
        }
    }

    /// The line a card shows in place of `earned` after a wrong answer, until its next right one.
    static let needsRefresh = "Needs a refresh"

    static func < (lhs: CardStatus, rhs: CardStatus) -> Bool { lhs.rawValue < rhs.rawValue }
}

/// The kind of word, for the card's top row and for its drawing when the word has none of its own.
/// The content sets it per word as `cardKind`; a word without one is Doing or Describing from its part
/// of speech, else Thing.
enum CardKind: String, CaseIterable {
    case food, place, thing, feeling, doing, describing, time, ending

    var title: String { self == .ending ? "Polite ending" : rawValue.prefix(1).uppercased() + rawValue.dropFirst() }

    init(word: Word) {
        if let set = word.cardKind.flatMap(CardKind.init(rawValue:)) {
            self = set
        } else if word.id == "desu" {
            self = .ending
        } else if word.pos.contains("verb"), !word.pos.contains("adverb") {
            self = .doing
        } else if word.pos.contains("adjective") {
            self = .describing
        } else {
            self = .thing
        }
    }
}
