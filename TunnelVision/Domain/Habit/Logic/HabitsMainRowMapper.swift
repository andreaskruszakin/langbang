import Foundation

public enum HabitsMainRowMapper {
    // MARK: - Row Mapping

    public static func rows(
        active: [HabitInstance],
        completed: [HabitInstance],
        dayKey: String,
        now: Date,
        shieldRepository: ShieldRepositoryProtocol,
        healthSyncedHabitIds: Set<UUID> = []
    ) -> [HabitsMainRow] {
        let activeRows = active.map {
            row(
                for: $0,
                isCompleted: false,
                dayKey: dayKey,
                now: now,
                shieldRepository: shieldRepository,
                healthSyncedHabitIds: healthSyncedHabitIds
            )
        }
        let completedRows = completed.map {
            row(
                for: $0,
                isCompleted: true,
                dayKey: dayKey,
                now: now,
                shieldRepository: shieldRepository,
                healthSyncedHabitIds: healthSyncedHabitIds
            )
        }
        return activeRows + completedRows
    }

    private static func row(
        for item: HabitInstance,
        isCompleted: Bool,
        dayKey: String,
        now: Date,
        shieldRepository: ShieldRepositoryProtocol,
        healthSyncedHabitIds: Set<UUID>
    ) -> HabitsMainRow {
        let isHealthSyncedTrack = item.type == .track && healthSyncedHabitIds.contains(item.id)
        let subtitle = subtitleParts(
            for: item,
            isCompleted: isCompleted,
            dayKey: dayKey,
            now: now,
            shieldRepository: shieldRepository,
            isHealthSyncedTrack: isHealthSyncedTrack
        )
        let actionStyle = actionStyle(
            for: item,
            isCompleted: isCompleted,
            dayKey: dayKey,
            now: now,
            shieldRepository: shieldRepository
        )
        let actionLabel = actionAccessibilityLabel(for: item, style: actionStyle)
        return HabitsMainRow(
            id: item.id,
            visionGroupId: item.visionGroupId,
            emoji: item.emoji,
            title: item.name,
            subtitleParts: subtitle,
            actionStyle: actionStyle,
            actionAccessibilityLabel: actionLabel,
            showsAction: !isCompleted && !isHealthSyncedTrack,
            isHealthSynced: isHealthSyncedTrack,
            healthCompletionRatio: isHealthSyncedTrack ? item.progress.ratio : nil,
            cardStyle: .glassInteractive,
            isCompleted: isCompleted
        )
    }

    // MARK: - Subtitles

    private static func subtitleParts(
        for item: HabitInstance,
        isCompleted: Bool,
        dayKey: String,
        now: Date,
        shieldRepository: ShieldRepositoryProtocol,
        isHealthSyncedTrack: Bool
    ) -> [HabitRowSubtitlePart] {
        let isCarryover = item.isCarryover(relativeTo: dayKey)
        let breakReader = HabitBreakStateReader(shieldRepository: shieldRepository)
        if !isCompleted, let remaining = breakReader.breakRemainingSeconds(habitId: item.id, now: now) {
            var parts: [HabitRowSubtitlePart] = []
            if isCarryover {
                parts.append(.muted("Overnight: "))
            }
            parts.append(.muted("On a break for "))
            parts.append(.emphasized(breakRemainingText(remaining)))
            return parts
        }
        if !isCompleted,
           let remaining = remainingTime(
                for: item,
                dayKey: dayKey,
                now: now,
                shieldRepository: shieldRepository
           ),
           remaining > 0 {
            if isCarryover {
                return [.muted("Overnight")]
            }
            return [
                .muted("Remaining "),
                .emphasized(HabitTimeFormatter.remaining(remaining))
            ]
        }
        
        // Pass wasResetToday info to details formatter
        let wasReset = shieldRepository.wasResetToday(habitId: item.id, dayKey: dayKey)
        
        let details = HabitRowDetailsFormatter.mainSubtitleParts(
            item: item,
            showRecurrenceLabel: false,
            dayKey: dayKey,
            wasResetToday: wasReset
        )
        let detailsWithHealth = appendHealthSyncLabelIfNeeded(
            details,
            isHealthSyncedTrack: isHealthSyncedTrack
        )
        guard isCarryover else { return detailsWithHealth }
        if detailsWithHealth.isEmpty {
            return [.muted("Overnight")]
        }
        return [.muted("Overnight: ")] + detailsWithHealth
    }

    // MARK: - Actions

    private static func actionStyle(
        for item: HabitInstance,
        isCompleted: Bool,
        dayKey: String,
        now: Date,
        shieldRepository: ShieldRepositoryProtocol
    ) -> HabitRowActionStyle {
        guard !isCompleted else { return .complete }
        switch item.type {
        case .track:
            return trackActionStyle(for: item)
        case .timer, .schedule:
            return timedActionStyle(
                for: item,
                dayKey: dayKey,
                now: now,
                shieldRepository: shieldRepository
            )
        }
    }

    // MARK: - Timers

    private static func trackActionStyle(for item: HabitInstance) -> HabitRowActionStyle {
        guard case .reps(let done, let total) = item.progress else { return .add }
        let normalizedTotal = max(total, 1)
        if normalizedTotal <= 1 { return .complete }
        let remaining = max(0, normalizedTotal - done)
        let progress = item.progress.ratio
        if remaining <= 1 {
            return progress > 0 ? .progressComplete(progress) : .complete
        }
        return progress > 0 ? .progressAdd(progress) : .add
    }

    private static func timedActionStyle(
        for item: HabitInstance,
        dayKey: String,
        now: Date,
        shieldRepository: ShieldRepositoryProtocol
    ) -> HabitRowActionStyle {
        let state = resolvedTimedState(
            for: item,
            dayKey: dayKey,
            shieldRepository: shieldRepository
        )
        guard state?.isActive == true else { return .start }

        let progress = timedProgressRatio(for: item, now: now)
        if progress >= 1 { return .complete }
        return .progressComplete(progress)
    }

    private static func timedProgressRatio(for item: HabitInstance, now: Date) -> Double {
        guard case .time(let total, _) = item.progress, total > 0 else { return 0 }
        guard let startAt = item.startAt else { return 0 }
        let elapsed = now.timeIntervalSince(startAt)
        return min(1, max(0, elapsed / total))
    }

    private static func remainingTime(
        for item: HabitInstance,
        dayKey: String,
        now: Date,
        shieldRepository: ShieldRepositoryProtocol
    ) -> TimeInterval? {
        let state = resolvedTimedState(
            for: item,
            dayKey: dayKey,
            shieldRepository: shieldRepository
        )
        guard state?.isActive == true else { return nil }
        guard case .time(let total, _) = item.progress, total > 0 else { return nil }
        guard let startAt = item.startAt else { return nil }
        let elapsed = now.timeIntervalSince(startAt)
        return max(0, total - elapsed)
    }

    private static func resolvedTimedState(
        for item: HabitInstance,
        dayKey: String,
        shieldRepository: ShieldRepositoryProtocol
    ) -> TimerState? {
        guard item.type == .timer || item.type == .schedule else { return nil }
        let resolver = TimerStateResolver(shieldRepository: shieldRepository)
        let wasResetToday = shieldRepository.wasResetToday(habitId: item.id, dayKey: dayKey)
        return resolver.resolve(
            instance: item,
            dayKey: dayKey,
            wasResetToday: wasResetToday
        )
    }

    private static func breakRemainingText(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds))
        let minutes = total / 60
        let secs = total % 60
        if minutes > 0 {
            return String(format: "%dm %02ds", minutes, secs)
        }
        return "\(secs)s"
    }

    // MARK: - Accessibility

    private static func actionAccessibilityLabel(
        for item: HabitInstance,
        style: HabitRowActionStyle
    ) -> String {
        switch style {
        case .start:
            return "Start \(item.name)"
        case .add, .progressAdd:
            return "Add progress for \(item.name)"
        case .complete, .progressComplete:
            return "Complete \(item.name)"
        }
    }

    private static func appendHealthSyncLabelIfNeeded(
        _ parts: [HabitRowSubtitlePart],
        isHealthSyncedTrack: Bool
    ) -> [HabitRowSubtitlePart] {
        guard isHealthSyncedTrack else { return parts }
        if parts.isEmpty {
            return [.muted("Apple Health")]
        }
        return parts + [.muted(" • Apple Health")]
    }
}
