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
        showRecurrenceLabel: Bool,
        dragProgress: CGFloat?
    ) -> some View {
        HStack(spacing: 8) {
            if let breakStart = breakStartTime {
                onBreakPill(since: breakStart)
            } else if item.type == .schedule, let startAt = item.startAt, nowTick < startAt {
                startingInPill(until: startAt, nowTick: nowTick)
            } else if isHabitActive(item: item), let remaining = remainingTime(item: item, nowTick: nowTick), remaining > 0 {
                // Show "Remaining XX:XX:XX" for active timer/schedule habits
                remainingTimePill(remaining: remaining)
            } else {
                Text(detailsText(
                    item: item,
                    showRecurrenceLabel: showRecurrenceLabel,
                    dragProgress: dragProgress
                ))
                .foregroundStyle(.gray)
                .font(.footnote)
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
        HStack(spacing: 4) {
            Text("Remaining")
                .foregroundStyle(.gray)
            Text(formatRemainingTime(remaining))
                .foregroundStyle(.white)
                .contentTransition(.numericText())
        }
        .font(.footnote)
    }
    
    /// Format remaining time as HH:MM:SS or MM:SS
    func formatRemainingTime(_ seconds: TimeInterval) -> String {
        let t = Int(max(0, seconds))
        let h = t / 3600
        let m = (t % 3600) / 60
        let s = t % 60
        
        if h > 0 {
            return String(format: "%d:%02d:%02d", h, m, s)
        }
        return String(format: "%02d:%02d", m, s)
    }
    
    // MARK: - On Break Pill
    
    @ViewBuilder
    func onBreakPill(since breakStart: Date) -> some View {
        let duration = HabitBreakStateReader.breakDuration(from: breakStart)
        let text = HabitBreakStateReader.formatBreakDuration(duration)
        
        HStack(spacing: 4) {
            Image(systemName: "pause.fill")
                .font(.system(size: 10))
            Text("On a break · \(text)")
                .contentTransition(.numericText())
        }
        .font(.footnote)
        .foregroundStyle(.white.opacity(0.7))
    }
    
    // MARK: - Starting In Pill
    
    @ViewBuilder
    func startingInPill(until startAt: Date, nowTick: Date) -> some View {
        let remaining = startAt.timeIntervalSince(nowTick)
        let text = formatStartingIn(remaining)
        
        Text("Starting in \(text)")
            .font(.footnote)
            .foregroundStyle(.gray)
            .contentTransition(.numericText())
    }
    
    // MARK: - Formatting Helpers
    
    func formatStartingIn(_ seconds: TimeInterval) -> String {
        guard seconds > 0 else { return "0m" }
        let t = Int(seconds)
        let h = t / 3600
        let m = (t % 3600) / 60
        if h > 0 {
            return m > 0 ? "\(h)h \(m)m" : "\(h)h"
        }
        return "\(m)m"
    }
    
    /// Details text showing frequency and duration/time
    func detailsText(
        item: HabitInstance,
        showRecurrenceLabel: Bool,
        dragProgress: CGFloat?
    ) -> String {
        let prefix = showRecurrenceLabel ? item.frequencyLabel : ""
        switch item.type {
        case .schedule:
            guard let s = item.startAt, let e = item.endAt else { return prefix }
            
            // Check if habit was reset - show duration instead of schedule times
            let dayKey = Date().tv_dayKey()
            if HabitResetStateTracker.wasResetToday(habitId: item.id, dayKey: dayKey) {
                let duration = e.timeIntervalSince(s)
                return combine(prefix, prettyHM(duration))
            }
            
            let f = DateFormatter()
            f.locale = Locale(identifier: "en_US_POSIX")
            f.dateFormat = "H:mm"
            return combine(prefix, "\(f.string(from: s)) – \(f.string(from: e))")
        case .track:
            if case .reps(_, let total) = item.progress, total > 1 {
                let ratio = dragProgress ?? CGFloat(item.progress.ratio)
                let liveDone = max(0, min(total, Int(round(ratio * CGFloat(total)))))
                return combine(prefix, "\(liveDone)/\(total)")
            }
            return prefix
        case .timer:
            if case .time(let total, _) = item.progress {
                return combine(prefix, prettyHM(total))
            }
            return prefix
        }
    }
    
    func prettyHM(_ seconds: TimeInterval) -> String {
        let t = Int(seconds)
        let h = t / 3600
        let m = (t % 3600) / 60
        if h > 0 {
            return m > 0 ? "\(h)h \(m)m" : "\(h)h"
        }
        return "\(m)m"
    }
    
    func combine(_ prefix: String, _ detail: String?) -> String {
        guard let detail, !detail.isEmpty else { return prefix }
        return prefix.isEmpty ? detail : "\(prefix), \(detail)"
    }
}
