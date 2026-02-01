import Foundation

public struct CalendarDay: Identifiable, Sendable {
    public let id: UUID
    public let dayNumber: Int?
    /// True if user completed a habit on this day (any time in history)
    public let isActivityDay: Bool
    /// True if this day is part of the current consecutive streak
    public let isCurrentStreak: Bool
    public let isToday: Bool
    public let isFuture: Bool

    public init(
        id: UUID = UUID(),
        dayNumber: Int?,
        isActivityDay: Bool,
        isCurrentStreak: Bool,
        isToday: Bool,
        isFuture: Bool
    ) {
        self.id = id
        self.dayNumber = dayNumber
        self.isActivityDay = isActivityDay
        self.isCurrentStreak = isCurrentStreak
        self.isToday = isToday
        self.isFuture = isFuture
    }
}
