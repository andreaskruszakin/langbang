import Foundation

public struct HabitInsightsSummary: Sendable, Equatable {
    public let timeHistogram: [Int]          // 24 values for hours
    public let bestWindowStartHour: Int?
    public let bestWindowEndHour: Int?
    public let weekdayCounts: [Int]          // Mon...Sun (7 values)
    public let bestWeekdayIndex: Int?
    public let weeklyRates: [Double]         // 5 values, oldest -> newest
    public let weeklyCompletions: [Int]      // 5 values, oldest -> newest
    public let expectedPerWeek: Int
    public let totalCompletions: Int
    public let distinctDayCount: Int

    public init(
        timeHistogram: [Int],
        bestWindowStartHour: Int?,
        bestWindowEndHour: Int?,
        weekdayCounts: [Int],
        bestWeekdayIndex: Int?,
        weeklyRates: [Double],
        weeklyCompletions: [Int],
        expectedPerWeek: Int,
        totalCompletions: Int,
        distinctDayCount: Int
    ) {
        self.timeHistogram = timeHistogram
        self.bestWindowStartHour = bestWindowStartHour
        self.bestWindowEndHour = bestWindowEndHour
        self.weekdayCounts = weekdayCounts
        self.bestWeekdayIndex = bestWeekdayIndex
        self.weeklyRates = weeklyRates
        self.weeklyCompletions = weeklyCompletions
        self.expectedPerWeek = expectedPerWeek
        self.totalCompletions = totalCompletions
        self.distinctDayCount = distinctDayCount
    }
}
