import Foundation

/// Where a saved word stands. Shown on the Saved list and moved by the return rule.
enum WordStatus: String, Codable {
    /// Saved, not seen again yet.
    case new
    /// Came back and the learner tapped it again, so it is still being learned.
    case comingBack
    /// Came back and the learner let it pass without a tap: recognised.
    case caught

    var label: String {
        switch self {
        case .new: "New"
        case .comingBack: "Coming back"
        case .caught: "Caught"
        }
    }
}

/// A saved word keeps the clip and sentence it came from, so the card can always show it in use.
struct SavedWord: Codable, Identifiable, Hashable {
    var id: String { wordID }
    let wordID: String
    let clipID: String
    let savedAt: Date
    var status: WordStatus
    var timesSeen: Int
}

/// A whole subtitle line saved from the rail.
struct SavedSentence: Codable, Identifiable, Hashable {
    var id: String { clipID }
    let clipID: String
    let savedAt: Date
}

/// Everything the learner has done that outlives a session. Stored as one JSON file on the device.
struct LearnerState: Codable {
    var language: String = "ja"
    var level: Level = .some
    var topics: [String] = []
    var saved: [SavedWord] = []
    var savedSentences: [SavedSentence] = []
    /// Words marked "I know this". They never get the new-word marker again.
    var known: Set<String> = []
    var caught: Int = 0
}
