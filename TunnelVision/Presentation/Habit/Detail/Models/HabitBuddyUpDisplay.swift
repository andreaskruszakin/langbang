import Foundation

struct HabitBuddyUpDisplay: Equatable {
    var title: String
    var headline: String?
    var weekdaySymbols: [String]
    var highlightIndex: Int
    var rows: [HabitBuddyUpRowDisplay]
    var summary: String
}

struct HabitBuddyUpRowDisplay: Identifiable, Equatable {
    var id: UUID
    var name: String
    var avatarText: String
    var avatarURL: URL?
    var isCurrentUser: Bool
    var dayStates: [HabitBuddyDayState]
}

enum HabitBuddyDayState: Equatable {
    case completed
    case pending
    case empty
}
