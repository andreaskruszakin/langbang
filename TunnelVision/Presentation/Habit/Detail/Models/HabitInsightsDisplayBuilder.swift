import Foundation
import CoreGraphics

enum HabitInsightsScope {
    case habit
    case overall
}

struct HabitInsightsDisplayBuilder {
    static func makeDisplay(summary: HabitInsightsSummary, scope: HabitInsightsScope) -> HabitInsightsDisplay {
        HabitInsightsDisplay(
            bestTimeWindow: makeBestTimeWindowDisplay(summary, scope: scope),
            bestDay: makeBestDayDisplay(summary, scope: scope),
            fiveWeekCompletion: makeFiveWeekDisplay(summary, scope: scope)
        )
    }

    private static func makeBestTimeWindowDisplay(
        _ summary: HabitInsightsSummary,
        scope: HabitInsightsScope
    ) -> BestTimeWindowDisplay {
        let hasData = summary.totalCompletions >= 7 && summary.distinctDayCount >= 3
        guard hasData,
              let startHour = summary.bestWindowStartHour,
              let endHour = summary.bestWindowEndHour else {
            return .placeholder
        }

        let maxCount = max(summary.timeHistogram.max() ?? 1, 1)
        let bars = summary.timeHistogram.map { CGFloat($0) / CGFloat(maxCount) }
        let highlightIndex = summary.timeHistogram.firstIndex(of: maxCount)

        let windowText = "\(formatHour(startHour)) - \(formatHour(endHour))"
        let summaryText = timeWindowSummary(startHour: startHour, histogram: summary.timeHistogram, scope: scope)

        return BestTimeWindowDisplay(
            title: "Best time window",
            windowText: windowText,
            bars: bars,
            highlightIndex: highlightIndex,
            summary: summaryText,
            isPlaceholder: false,
            placeholderText: BestTimeWindowDisplay.placeholder.placeholderText,
            placeholderDetail: BestTimeWindowDisplay.placeholder.placeholderDetail
        )
    }

    private static func makeBestDayDisplay(
        _ summary: HabitInsightsSummary,
        scope: HabitInsightsScope
    ) -> BestDayDisplay {
        let hasData = summary.totalCompletions >= 7 && summary.distinctDayCount >= 7
        guard hasData, let bestIndex = summary.bestWeekdayIndex else {
            return .placeholder
        }

        let dayName = weekdayName(index: bestIndex)
        let summaryText = bestDaySummary(dayName: dayName, counts: summary.weekdayCounts, scope: scope)

        return BestDayDisplay(
            title: "Best day",
            dayText: dayName,
            values: summary.weekdayCounts,
            highlightIndex: bestIndex,
            summary: summaryText,
            isPlaceholder: false,
            placeholderText: BestDayDisplay.placeholder.placeholderText,
            placeholderDetail: BestDayDisplay.placeholder.placeholderDetail
        )
    }

    private static func makeFiveWeekDisplay(
        _ summary: HabitInsightsSummary,
        scope: HabitInsightsScope
    ) -> FiveWeekCompletionDisplay {
        let weeksWithData = summary.weeklyCompletions.filter { $0 > 0 }.count
        guard weeksWithData >= 2 else { return .placeholder }

        let latestIndex = max(summary.weeklyRates.count - 1, 0)
        let latestRate = summary.weeklyRates[latestIndex]
        let percentText = (latestRate * 100).formatted(.number.precision(.fractionLength(1))) + "%"

        let summaryText = fiveWeekSummary(rates: summary.weeklyRates, scope: scope)

        return FiveWeekCompletionDisplay(
            title: "5-Week Completion",
            percentText: percentText,
            values: summary.weeklyRates,
            highlightIndex: latestIndex,
            summary: summaryText,
            isPlaceholder: false,
            placeholderText: FiveWeekCompletionDisplay.placeholder.placeholderText
        )
    }

    private static func formatHour(_ hour: Int) -> String {
        let clamped = (hour + 24) % 24
        let suffix = clamped < 12 ? "am" : "pm"
        let hour12 = clamped % 12 == 0 ? 12 : clamped % 12
        return "\(hour12)\(suffix)"
    }

    private static func timeWindowSummary(
        startHour: Int,
        histogram: [Int],
        scope: HabitInsightsScope
    ) -> String {
        let total = histogram.reduce(0, +)
        let windowSum = windowSum(startHour: startHour, histogram: histogram)
        let windowShare = total == 0 ? 0 : Double(windowSum) / Double(total)
        let prefix = scope == .overall ? "Across your habits, " : ""

        if windowShare < 0.25 {
            return "\(prefix)your timing is spread out. Pick a regular window to build consistency."
        }

        switch startHour {
        case 5...11:
            return "\(prefix)you’re most consistent in the morning. Try scheduling it early in the day."
        case 12...17:
            return "\(prefix)you’re most consistent in the afternoon. Try scheduling it mid‑day."
        case 18...21:
            return "\(prefix)you’re most consistent in the evening. Plan your habit after work or dinner."
        default:
            return "\(prefix)you’re most consistent late in the day. Block a quiet window before bed."
        }
    }

    private static func weekdayName(index: Int) -> String {
        let names = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]
        guard index >= 0 && index < names.count else { return "Monday" }
        return names[index]
    }

    private static func fiveWeekSummary(rates: [Double], scope: HabitInsightsScope) -> String {
        guard rates.count >= 2 else { return "" }
        let last = rates[rates.count - 1]
        let prev = rates[rates.count - 2]

        let prefix = scope == .overall ? "Overall, " : ""
        if last == 0, prev == 0 {
            return "\(prefix)no completions yet this week. Aim for one session to restart."
        }
        if last + 0.05 < prev {
            return "\(prefix)completion is down from last week. Consider a smaller goal to rebuild momentum."
        }
        if last > prev + 0.05 {
            return "\(prefix)completion is up from last week. Keep the routine going."
        }
        return "\(prefix)completion is steady week to week."
    }

    private static func bestDaySummary(
        dayName: String,
        counts: [Int],
        scope: HabitInsightsScope
    ) -> String {
        guard let best = counts.max() else { return "" }
        let sorted = counts.sorted(by: >)
        let secondBest = sorted.dropFirst().first ?? 0
        let total = counts.reduce(0, +)
        let bestShare = total == 0 ? 0 : Double(best) / Double(total)

        let prefix = scope == .overall ? "Across your habits, " : ""
        if bestShare < 0.25 || (best - secondBest) <= 1 {
            return "\(prefix)completions are spread across the week. Pick one anchor day to build rhythm."
        }
        return "\(prefix)\(dayName)s are strongest. Plan your toughest sessions then."
    }

    private static func windowSum(startHour: Int, histogram: [Int]) -> Int {
        let windowSize = 3
        guard histogram.count == 24 else { return 0 }
        let start = min(max(startHour, 0), 23)
        let end = min(start + windowSize, 24)
        if start >= end { return 0 }
        return histogram[start..<end].reduce(0, +)
    }
}
