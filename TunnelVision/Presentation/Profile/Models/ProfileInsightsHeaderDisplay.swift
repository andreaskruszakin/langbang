import SwiftUI

struct ProfileInsightsHeaderDisplay: Equatable {
    let summaryText: String
    let topHabits: [ProfileTopHabitDisplay]
    let footerText: String?

    static let placeholder = ProfileInsightsHeaderDisplay(
        summaryText: "Complete a few more habits to unlock your summary.",
        topHabits: [],
        footerText: nil
    )
}

struct ProfileTopHabitDisplay: Identifiable, Hashable {
    let id: UUID
    let emoji: String
    let title: String
    let rateText: String
    let isUp: Bool

    init(id: UUID, emoji: String, title: String, rateText: String, isUp: Bool) {
        self.id = id
        self.emoji = emoji
        self.title = title
        self.rateText = rateText
        self.isUp = isUp
    }
}

struct ProfileInsightsHeaderBuilder {
    static func makeDisplay(
        insightsDisplay: HabitInsightsDisplay,
        topHabits: [HabitTopStat]
    ) -> ProfileInsightsHeaderDisplay {
        let summaryText = makeSummaryText(display: insightsDisplay)
        let topHabitDisplays = topHabits.map { stat in
            ProfileTopHabitDisplay(
                id: stat.id,
                emoji: stat.emoji,
                title: stat.title,
                rateText: percentText(stat.currentRate),
                isUp: stat.currentRate >= stat.previousRate
            )
        }

        let footer = insightsDisplay.fiveWeekCompletion.summary

        return ProfileInsightsHeaderDisplay(
            summaryText: summaryText,
            topHabits: topHabitDisplays,
            footerText: footer
        )
    }

    private static func makeSummaryText(display: HabitInsightsDisplay) -> String {
        let timeText = display.bestTimeWindow.windowText
        let dayText = display.bestDay.dayText

        switch (timeText, dayText) {
        case let (.some(time), .some(day)):
            return "Best time is \(time), and \(day)s are strongest."
        case let (.some(time), .none):
            return "Your strongest time window is \(time)."
        case let (.none, .some(day)):
            return "\(day)s are your strongest day."
        default:
            return "Complete a few more habits to unlock your summary."
        }
    }

    private static func percentText(_ rate: Double) -> String {
        let clamped = max(0, min(1, rate))
        let percent = Int(round(clamped * 100))
        return "\(percent)%"
    }
}
