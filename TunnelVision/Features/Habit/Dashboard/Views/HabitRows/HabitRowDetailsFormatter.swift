import CoreGraphics
import Foundation

enum HabitRowDetailsFormatter {
    static func detailsText(
        item: HabitInstance,
        showRecurrenceLabel: Bool,
        dragProgress: CGFloat? = nil,
        dayKey: String = Date().tv_dayKey()
    ) -> String {
        let prefix = showRecurrenceLabel ? item.frequencyLabel : ""
        switch item.type {
        case .schedule:
            guard let start = item.startAt, let end = item.endAt else { return prefix }
            if HabitResetStateTracker.wasResetToday(habitId: item.id, dayKey: dayKey) {
                let duration = end.timeIntervalSince(start)
                return prefix.appending(detail: TimeFormatters.prettyHM(duration))
            }
            return prefix.appending(detail: AppDateFormatters.formatTimeRange(from: start, to: end))
        case .track:
            if case .reps(_, let total) = item.progress, total > 1 {
                let ratio = dragProgress ?? CGFloat(item.progress.ratio)
                let liveDone = max(0, min(total, Int(round(ratio * CGFloat(total)))))
                return prefix.appending(detail: "\(liveDone)/\(total)")
            }
            return prefix
        case .timer:
            if case .time(let total, _) = item.progress {
                return prefix.appending(detail: TimeFormatters.prettyHM(total))
            }
            return prefix
        }
    }
}
