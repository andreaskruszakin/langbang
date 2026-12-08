import Foundation

/// A sticker the learner can earn. Each one lands over the feed as a die-cut sticker and then lives
/// on the shelf in the Saved tab. The order of the cases is the shelf's order.
/// Docs/langbang/stickers-brainstorm.md has the thinking behind each one.
enum Award: String, Codable, CaseIterable, Identifiable {
    case fiveInARow, tenInARow, twentyFiveInARow
    case dailyGoal
    case firstSave, firstCatch
    case threeDays, sevenDays
    case firstWords

    var id: String { rawValue }

    /// Clips in a row land a sticker every fifth clip. Past 25 the 25 design keeps paying out with
    /// the real count.
    static func inARow(_ count: Int) -> Award {
        switch count {
        case ..<10: .fiveInARow
        case ..<25: .tenInARow
        default: .twentyFiveInARow
        }
    }

    var name: String {
        switch self {
        case .fiveInARow: "Warmed up"
        case .tenInARow: "On a roll"
        case .twentyFiveInARow: "Can't stop"
        case .dailyGoal: "Today's done"
        case .firstSave: "First bang"
        case .firstCatch: "Caught one"
        case .threeDays: "Not a quitter"
        case .sevenDays: "A whole week"
        case .firstWords: "First words"
        }
    }

    /// The line under the sticker when it lands, and the hint on the shelf while it is locked.
    func line(count: Int? = nil) -> String {
        switch self {
        case .fiveInARow: "\(count ?? 5) clips in a row"
        case .tenInARow: "\(count ?? 10) clips without stopping"
        case .twentyFiveInARow: "\(count ?? 25) in a row. Your thumb is fine, right?"
        case .dailyGoal: "Goal reached. The rest is extra"
        case .firstSave: "Your first saved word. It comes back later"
        case .firstCatch: "You knew it without help"
        case .threeDays: "3 days in a row. This is where it sticks"
        case .sevenDays: "7 days in a row"
        case .firstWords: "You said a word out loud to Bang"
        }
    }

    /// Clips in a row and the daily goal land every time they happen. The rest land once, ever.
    var repeats: Bool {
        switch self {
        case .fiveInARow, .tenInARow, .twentyFiveInARow, .dailyGoal: true
        default: false
        }
    }

    /// The biggest moments also flush the screen's edges red.
    var isBig: Bool {
        switch self {
        case .twentyFiveInARow, .dailyGoal, .sevenDays: true
        default: false
        }
    }
}
