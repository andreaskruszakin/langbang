import Foundation

public enum HabitRowDetailsFormatter {
    // MARK: - Subtitles

    public static func subtitleParts(
        item: HabitInstance,
        showRecurrenceLabel: Bool,
        dayKey: String,
        wasResetToday: Bool
    ) -> [HabitRowSubtitlePart] {
        if item.completed {
            return [.muted("Great job!")]
        }
        if item.skipped {
            return [.muted("Skipped for today")]
        }
        
        return mainSubtitleParts(
            item: item,
            showRecurrenceLabel: showRecurrenceLabel,
            dayKey: dayKey,
            wasResetToday: wasResetToday
        )
    }

    public static func mainSubtitleParts(
        item: HabitInstance,
        showRecurrenceLabel: Bool,
        dayKey: String,
        wasResetToday: Bool
    ) -> [HabitRowSubtitlePart] {
        if item.completed {
            return [.muted("Done for today")]
        }
        
        switch item.type {
        case .track:
            guard case .reps(let done, let total) = item.progress else { return [] }
            let unit = item.trackGoalUnit ?? HabitUnit.times.rawValue
            return [
                .emphasized("\(done)/\(total) "),
                .muted(unit)
            ]
            
        case .timer, .schedule:
            guard case .time(_, let remaining) = item.progress else { return [] }
            
            // If the habit was reset today, show it as "Ready" instead of "Done" or "In Progress"
            if wasResetToday && !item.hasBeenStarted {
                return [.muted("Ready to start")]
            }
            
            if remaining <= 0 && item.hasBeenStarted {
                return [.muted("Time is up!")]
            }
            
            var parts: [HabitRowSubtitlePart] = []
            if item.type == .schedule, let startAt = item.startAt {
                parts.append(.muted(startAt.toTimeString() + " • "))
            }
            
            let timeText = HabitTimeFormatter.remaining(remaining)
            parts.append(.emphasized(timeText))
            parts.append(.muted(" left"))
            return parts
        }
    }

    public static func listSubtitleText(
        item: HabitInstance,
        showRecurrenceLabel: Bool,
        dayKey: String,
        wasResetToday: Bool
    ) -> String {
        let parts = subtitleParts(
            item: item,
            showRecurrenceLabel: showRecurrenceLabel,
            dayKey: dayKey,
            wasResetToday: wasResetToday
        )
        return parts.map { $0.text }.joined()
    }
}