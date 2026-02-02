import Foundation

public enum HabitRowDetailsFormatter {
    public static func detailsText(
        item: HabitInstance,
        showRecurrenceLabel: Bool,
        dayKey: String,
        wasResetToday: Bool
    ) -> String {
        let prefix = showRecurrenceLabel ? item.frequencyLabel : ""
        switch item.type {
        case .schedule:
            guard let start = item.startAt, let end = item.endAt else { return prefix }
            if wasResetToday {
                let duration = end.timeIntervalSince(start)
                return appendDetail(prefix, detail: HabitTimeFormatter.prettyHM(duration))
            }
            return appendDetail(prefix, detail: DomainDateUtils.formatTimeRange(from: start, to: end))
        case .track:
            if case .reps(let done, let total) = item.progress, total > 1 {
                let clampedDone = max(0, min(total, done))
                return appendDetail(prefix, detail: "\(clampedDone)/\(total)")
            }
            return prefix
        case .timer:
            if case .time(let total, _) = item.progress {
                return appendDetail(prefix, detail: HabitTimeFormatter.prettyHM(total))
            }
            return prefix
        }
    }

    public static func subtitleParts(
        item: HabitInstance,
        showRecurrenceLabel: Bool,
        dayKey: String,
        wasResetToday: Bool
    ) -> [HabitRowSubtitlePart] {
        let prefix = showRecurrenceLabel ? item.frequencyLabel : ""
        switch item.type {
        case .track:
            if case .reps(let done, let total) = item.progress, total > 0 {
                if total <= 1 {
                    return prefix.isEmpty ? [] : [.muted(prefix)]
                }
                let clampedDone = max(0, min(total, done))
                var parts: [HabitRowSubtitlePart] = []
                if !prefix.isEmpty {
                    parts.append(.muted("\(prefix),"))
                }
                parts.append(.emphasized("\(clampedDone)"))
                parts.append(.muted("/\(total)"))
                let unit = item.trackGoalUnit ?? HabitUnit.times.rawValue
                parts.append(.muted(" \(unit)"))
                return parts
            }
            return prefix.isEmpty ? [] : [.muted(prefix)]
        case .schedule, .timer:
            let text = detailsText(
                item: item,
                showRecurrenceLabel: showRecurrenceLabel,
                dayKey: dayKey,
                wasResetToday: wasResetToday
            )
            return text.isEmpty ? [] : [.muted(text)]
        }
    }

    public static func mainSubtitleParts(
        item: HabitInstance,
        showRecurrenceLabel: Bool,
        dayKey: String,
        wasResetToday: Bool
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

    public static func listSubtitleText(
        item: HabitInstance,
        showRecurrenceLabel: Bool,
        dayKey: String,
        wasResetToday: Bool
    ) -> String {
        let prefix = showRecurrenceLabel ? item.frequencyLabel : ""
        switch item.type {
        case .track:
            return stripEvery(from: prefix)
        case .schedule:
            let text = detailsText(
                item: item,
                showRecurrenceLabel: showRecurrenceLabel,
                dayKey: dayKey,
                wasResetToday: wasResetToday
            )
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

    private static func appendDetail(_ prefix: String, detail: String?, separator: String = ", ") -> String {
        guard let detail, !detail.isEmpty else { return prefix }
        if prefix.isEmpty { return detail }
        return prefix + separator + detail
    }
}
