import Foundation

enum HabitRowDetailsFormatter {
    static func detailsText(
        item: HabitInstance,
        showRecurrenceLabel: Bool,
        dayKey: String = Date().tv_dayKey(),
        wasResetToday: Bool? = nil
    ) -> String {
        let prefix = showRecurrenceLabel ? item.frequencyLabel : ""
        switch item.type {
        case .schedule:
            guard let start = item.startAt, let end = item.endAt else { return prefix }
            let isReset = wasResetToday ?? false
            if isReset {
                let duration = end.timeIntervalSince(start)
                return prefix.appending(detail: TimeFormatters.prettyHM(duration))
            }
            return prefix.appending(detail: AppDateFormatters.formatTimeRange(from: start, to: end))
        case .track:
            if case .reps(_, let total) = item.progress, total > 1 {
                let done = max(0, min(total, Int(round(item.progress.ratio * Double(total)))))
                return prefix.appending(detail: "\(done)/\(total)")
            }
            return prefix
        case .timer:
            if case .time(let total, _) = item.progress {
                return prefix.appending(detail: TimeFormatters.prettyHM(total))
            }
            return prefix
        }
    }

    static func subtitleParts(
        item: HabitInstance,
        showRecurrenceLabel: Bool,
        dayKey: String = Date().tv_dayKey(),
        wasResetToday: Bool? = nil
    ) -> [HabitRowSubtitlePart] {
        let prefix = showRecurrenceLabel ? item.frequencyLabel : ""
        switch item.type {
        case .track:
            if case .reps(_, let total) = item.progress, total > 0 {
                if total <= 1 {
                    return prefix.isEmpty ? [] : [.muted(prefix)]
                }
                let done = max(0, min(total, Int(round(item.progress.ratio * Double(total)))))
                var parts: [HabitRowSubtitlePart] = []
                if !prefix.isEmpty {
                    parts.append(.muted("\(prefix),"))
                }
                parts.append(.emphasized("\(done)"))
                parts.append(.muted("/\(total)"))
                let unit = item.trackGoalUnit ?? HabitUnit.times.rawValue
                parts.append(.muted(" \(unit)"))
                return parts
            }
            return prefix.isEmpty ? [] : [.muted(prefix)]
        case .schedule, .timer:
            let text = detailsText(item: item, showRecurrenceLabel: showRecurrenceLabel, dayKey: dayKey, wasResetToday: wasResetToday)
            return text.isEmpty ? [] : [.muted(text)]
        }
    }

    static func mainSubtitleParts(
        item: HabitInstance,
        showRecurrenceLabel: Bool,
        dayKey: String = Date().tv_dayKey(),
        wasResetToday: Bool? = nil
    ) -> [HabitRowSubtitlePart] {
        if case .reps(_, let total) = item.progress, total <= 1 {
            return []
        }
        return subtitleParts(
            item: item,
            showRecurrenceLabel: showRecurrenceLabel,
            dayKey: dayKey,
            wasResetToday: wasResetToday
        )
    }

    static func listSubtitleText(
        item: HabitInstance,
        showRecurrenceLabel: Bool,
        dayKey: String = Date().tv_dayKey(),
        wasResetToday: Bool? = nil
    ) -> String {
        let prefix = showRecurrenceLabel ? item.frequencyLabel : ""
        switch item.type {
        case .track:
            return stripEvery(from: prefix)
        case .schedule:
            let text = detailsText(item: item, showRecurrenceLabel: showRecurrenceLabel, dayKey: dayKey, wasResetToday: wasResetToday)
            return stripEvery(from: text)
        case .timer:
            return stripEvery(from: prefix)
        }
    }

    private static func stripEvery(from text: String) -> String {
        let token = "Every "
        guard text.hasPrefix(token) else { return text }
        return String(text.dropFirst(token.count))
    }
}
