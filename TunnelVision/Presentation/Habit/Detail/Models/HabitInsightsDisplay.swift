import Foundation
import CoreGraphics

struct HabitInsightsDisplay: Equatable {
    var bestTimeWindow: BestTimeWindowDisplay
    var bestDay: BestDayDisplay
    var fiveWeekCompletion: FiveWeekCompletionDisplay

    static let placeholder = HabitInsightsDisplay(
        bestTimeWindow: .placeholder,
        bestDay: .placeholder,
        fiveWeekCompletion: .placeholder
    )

    static let premiumPlaceholder = HabitInsightsDisplay(
        bestTimeWindow: .premiumPlaceholder,
        bestDay: .premiumPlaceholder,
        fiveWeekCompletion: .premiumPlaceholder
    )
}

struct BestTimeWindowDisplay: Equatable {
    var title: String
    var windowText: String?
    var bars: [CGFloat]
    var highlightIndex: Int?
    var summary: String?
    var isPlaceholder: Bool
    var placeholderText: String
    var placeholderDetail: String

    static let placeholder = BestTimeWindowDisplay(
        title: "Best time window",
        windowText: nil,
        bars: [
            0.08, 0.08, 0.08, 0.10, 0.12, 0.16, 0.22, 0.34,
            0.46, 0.52, 0.46, 0.30, 0.18, 0.12, 0.18, 0.22,
            0.28, 0.40, 0.58, 0.76, 0.88, 0.70, 0.42, 0.18
        ],
        highlightIndex: nil,
        summary: nil,
        isPlaceholder: true,
        placeholderText: "Not enough data yet",
        placeholderDetail: "Complete this habit to start building your time profile."
    )

    static let premiumPlaceholder = BestTimeWindowDisplay(
        title: "Best time window",
        windowText: nil,
        bars: BestTimeWindowDisplay.placeholder.bars,
        highlightIndex: nil,
        summary: nil,
        isPlaceholder: true,
        placeholderText: "Premium insight",
        placeholderDetail: "Upgrade to unlock your best time window."
    )
}

struct BestDayDisplay: Equatable {
    var title: String
    var dayText: String?
    var values: [Int]
    var highlightIndex: Int?
    var summary: String?
    var isPlaceholder: Bool
    var placeholderText: String
    var placeholderDetail: String

    static let placeholder = BestDayDisplay(
        title: "Best day",
        dayText: nil,
        values: [1, 2, 0, 0, 5, 2, 2],
        highlightIndex: nil,
        summary: nil,
        isPlaceholder: true,
        placeholderText: "Not enough data yet",
        placeholderDetail: "Complete this habit to start discovering your pattern."
    )

    static let premiumPlaceholder = BestDayDisplay(
        title: "Best day",
        dayText: nil,
        values: BestDayDisplay.placeholder.values,
        highlightIndex: nil,
        summary: nil,
        isPlaceholder: true,
        placeholderText: "Premium insight",
        placeholderDetail: "Upgrade to unlock your strongest day."
    )
}

struct FiveWeekCompletionDisplay: Equatable {
    var title: String
    var percentText: String?
    var values: [Double]
    var highlightIndex: Int?
    var summary: String?
    var isPlaceholder: Bool
    var placeholderText: String

    static let placeholder = FiveWeekCompletionDisplay(
        title: "5-Week Completion",
        percentText: nil,
        values: [0.42, 0.35, 0.48, 0.52, 0.44],
        highlightIndex: nil,
        summary: nil,
        isPlaceholder: true,
        placeholderText: "Not enough data yet"
    )

    static let premiumPlaceholder = FiveWeekCompletionDisplay(
        title: "5-Week Completion",
        percentText: nil,
        values: FiveWeekCompletionDisplay.placeholder.values,
        highlightIndex: nil,
        summary: "Upgrade to unlock your 5‑week completion trend.",
        isPlaceholder: true,
        placeholderText: "Premium insight"
    )
}
