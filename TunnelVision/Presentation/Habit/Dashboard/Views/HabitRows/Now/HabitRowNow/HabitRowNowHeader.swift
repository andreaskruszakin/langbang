import SwiftUI

// MARK: - Header Helpers Extension

/// Extension containing header subviews and formatting helpers
extension HabitRowNowView {
    
    // MARK: - Header View
    
    /// Header content showing break state, "Starting in" pill, remaining time, or details text
    func makeHeaderNow(
        item: HabitInstance,
        breakStartTime: Date?,
        nowTick: Date,
        showRecurrenceLabel: Bool
    ) -> some View {
        HStack(spacing: 8) {
            if let breakStart = breakStartTime {
                onBreakPill(since: breakStart, nowTick: nowTick)
            } else if item.type == .schedule, let startAt = item.startAt, nowTick < startAt {
                startingInPill(until: startAt, nowTick: nowTick)
            } else if isHabitActive(item: item), let remaining = remainingTime(item: item, nowTick: nowTick), remaining > 0 {
                // Show "Remaining XX:XX:XX" for active timer/schedule habits
                remainingTimePill(remaining: remaining)
            } else {
                let dayKey = nowTick.tv_dayKey()
                let wasReset = deps.shieldRepository.wasResetToday(habitId: item.id, dayKey: dayKey)
                HabitRowSubtitle(parts: HabitRowDetailsFormatter.subtitleParts(
                    item: item,
                    showRecurrenceLabel: showRecurrenceLabel,
                    dayKey: dayKey,
                    wasResetToday: wasReset
                ))
            }
        }
    }
    
    // MARK: - Active State Detection
    
    /// Check if a timer or schedule habit is currently active (started and running)
    private func isHabitActive(item: HabitInstance) -> Bool {
        // Must have started
        guard item.startAt != nil else { return false }
        // Must not be completed
        guard !item.completed else { return false }
        // Only timer and schedule habits have remaining time
        return item.type == .timer || item.type == .schedule
    }
    
    /// Calculate remaining time for active timer/schedule habits
    private func remainingTime(item: HabitInstance, nowTick: Date) -> TimeInterval? {
        guard let startAt = item.startAt else { return nil }
        
        switch item.type {
        case .timer:
            // Timer: remaining = total - elapsed
            if case .time(let total, _) = item.progress {
                let elapsed = nowTick.timeIntervalSince(startAt)
                return max(0, total - elapsed)
            }
        case .schedule:
            // Schedule: remaining = endAt - now
            if let endAt = item.endAt {
                return max(0, endAt.timeIntervalSince(nowTick))
            }
        default:
            break
        }
        return nil
    }
    
    // MARK: - Remaining Time Pill
    
    @ViewBuilder
    func remainingTimePill(remaining: TimeInterval) -> some View {
        HabitRowSubtitle(parts: [
            .muted("Remaining "),
            .emphasized(HabitTimeFormatter.remaining(remaining))
        ])
        .contentTransition(.numericText())
    }
    
    
    // MARK: - On Break Pill
    
    @ViewBuilder
    func onBreakPill(since breakStart: Date, nowTick: Date) -> some View {
        let text: String = {
            let shieldRepository = deps.shieldRepository
            let reader = HabitBreakStateReader(shieldRepository: shieldRepository)
            
            // Try to get remaining time (if break has an end time)
            if let remaining = reader.remainingBreakTime(habitId: item.id, now: nowTick), remaining > 0 {
                return HabitBreakStateReader.formatRemainingBreakTime(remaining)
            }
            // Fallback to elapsed time if no end time set
            let elapsed = nowTick.timeIntervalSince(breakStart)
            return HabitBreakStateReader.formatBreakDuration(elapsed)
        }()
        
        HStack(spacing: 4) {
            Image(systemName: "pause.fill")
                .font(.system(size: 10))
            Text("On a break for \(text)")
                .contentTransition(.numericText())
        }
        .font(.footnote)
        .foregroundStyle(.white.opacity(0.7))
    }
    
    // MARK: - Starting In Pill
    
    @ViewBuilder
    func startingInPill(until startAt: Date, nowTick: Date) -> some View {
        let remaining = startAt.timeIntervalSince(nowTick)
        let text = TimeFormatters.startingIn(remaining)
        
        HabitRowSubtitle(parts: [.muted("Starting in \(text)")])
            .contentTransition(.numericText())
    }
    
    // Note: combine() moved to String.appending(detail:) extension in Core/Utils/String+Extensions.swift
}
