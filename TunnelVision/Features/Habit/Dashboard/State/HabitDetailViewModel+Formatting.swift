import Foundation
import SwiftUI

@MainActor
extension HabitDetailViewModel {
    // MARK: - Countdown / Progress

    func updateCountdown(now: Date, fromTime: String? = nil, toTime: String? = nil) {
        switch kind {
        case .schedule:
            scheduleCountdown(now: now, fromTime: fromTime ?? scheduleFromTime, toTime: toTime ?? scheduleToTime)
        case .timer, .track:
            refreshProgressUI(now: now)
        }
    }

    func scheduleCountdown(now: Date, fromTime: String?, toTime: String?) {
        guard let f = fromTime, let t = toTime else { return }

        let cal = Calendar(identifier: .gregorian)
        let components = cal.dateComponents([.year, .month, .day], from: date)

        func makeDate(_ hm: String, dayOffset: Int) -> Date? {
            let parts = hm.split(separator: ":")
            guard parts.count >= 2 else { return nil }
            var c = DateComponents()
            c.year = components.year
            c.month = components.month
            c.day = (components.day ?? 0) + dayOffset
            c.hour = Int(parts[0])
            c.minute = Int(parts[1])
            return cal.date(from: c)
        }

        guard let scheduledStart = makeDate(f, dayOffset: 0) else { return }
        let endSameDay = makeDate(t, dayOffset: 0)
        let endNextDay = makeDate(t, dayOffset: 1)
        let end = (endSameDay ?? now) <= scheduledStart ? (endNextDay ?? now) : (endSameDay ?? now)

        // Check if habit was started early (before scheduled start)
        // If so, use actual start time for calculations
        let actualStart: Date
        let wasStartedEarly: Bool
        if let instanceStart = currentInstance?.startAt, instanceStart < scheduledStart {
            actualStart = instanceStart
            wasStartedEarly = true
        } else {
            actualStart = scheduledStart
            wasStartedEarly = false
        }

        // For schedule: show time range
        // If started early, show actual start time → scheduled end time
        if wasStartedEarly {
            windowStart = Self.formatTime(actualStart)
        } else {
            windowStart = Self.hm(f)
        }
        windowEnd = Self.hm(t)

        // For schedule habits, isActive should only be true if actually started (has startAt)
        let hasBeenStarted = currentInstance?.startAt != nil
        
        if now < actualStart {
            // Before start: show countdown to start
            let diff = Int(actualStart.timeIntervalSince(now))
            countdownText = Self.hms(diff)
            isActive = false
            progressFraction = 0
        } else if now <= end {
            // During schedule window: show remaining time to end
            let diff = Int(end.timeIntervalSince(now))
            countdownText = Self.hms(diff)
            // Only mark as active if habit was actually started
            isActive = hasBeenStarted
            // Progress: elapsed / total (from actual start to scheduled end)
            let total = end.timeIntervalSince(actualStart)
            let elapsed = now.timeIntervalSince(actualStart)
            progressFraction = hasBeenStarted ? max(0, min(1, elapsed / total)) : 0
        } else {
            // After schedule ended
            countdownText = "00:00:00"
            isActive = false
            progressFraction = 1
        }
    }

    func refreshProgressUI(now: Date) {
        switch kind {
        case .schedule:
            scheduleCountdown(now: now, fromTime: scheduleFromTime, toTime: scheduleToTime)

        case .timer:
            guard let instance = currentInstance,
                  case .time(let total, _) = instance.progress,
                  total > 0 else {
                countdownText = "Ready"
                progressFraction = 0
                return
            }
            let start = instance.startAt ?? now
            let elapsed = max(0, now.timeIntervalSince(start))
            let clampedElapsed = min(elapsed, total)
            let remaining = max(0, total - clampedElapsed)
            progressFraction = clampedElapsed / total

            // For timer: show start time → end time
            if let startAt = instance.startAt {
                let endAt = startAt.addingTimeInterval(total)
                windowStart = Self.formatTime(startAt)
                windowEnd = Self.formatTime(endAt)
            } else {
                windowStart = "0m"
                windowEnd = Self.prettyDuration(seconds: total)
            }

            // Just the time, no "Ends in" prefix
            countdownText = remaining > 0 ? Self.hms(Int(remaining)) : "00:00:00"

        case .track:
            guard let instance = currentInstance,
                  case .reps(let done, let total) = instance.progress else {
                countdownText = "Today"
                progressFraction = 0
                return
            }
            let goal = max(total, trackGoalValue)
            let denominator = max(1, goal)
            let clampedDone = max(0, min(done, denominator))
            progressFraction = Double(clampedDone) / Double(denominator)
            // For track: just show numbers (e.g., "0" → "8")
            windowStart = "\(clampedDone)"
            windowEnd = "\(denominator)"
            countdownText = "\(clampedDone) of \(denominator) \(trackGoalUnitValue)"
        }
    }

    func updateSummaryText() {
        switch kind {
        case .track:
            if let instance = currentInstance, case .reps(let done, _) = instance.progress {
                let total = max(trackGoalValue, 1)
                if total > 1 {
                    // Only show progress if there's a real goal (total > 1)
                    summaryText = "\(done)/\(total) \(trackGoalUnitValue) · \(frequencyLabel)"
                } else {
                    // No goal set - just show frequency
                    summaryText = frequencyLabel
                }
#if DEBUG
                print("🧭 [HabitDetailVM] summary track: habit=\(habitId) days=\(recurrenceDays.sorted()) label=\(frequencyLabel) total=\(total)")
#endif
            } else {
                // Fallback when progress is not yet loaded
                summaryText = frequencyLabel
            }
        case .timer:
            if let instance = currentInstance, case .time(let total, _) = instance.progress {
                summaryText = "\(Self.prettyDuration(seconds: total)) · \(frequencyLabel)"
#if DEBUG
                print("🧭 [HabitDetailVM] summary timer: habit=\(habitId) days=\(recurrenceDays.sorted()) label=\(frequencyLabel) total=\(total)")
#endif
            } else {
                summaryText = frequencyLabel
            }
        case .schedule:
            if let from = scheduleFromTime, let to = scheduleToTime {
                summaryText = "\(Self.hm(from)) - \(Self.hm(to)) · \(frequencyLabel)"
#if DEBUG
                print("🧭 [HabitDetailVM] summary schedule: habit=\(habitId) days=\(recurrenceDays.sorted()) label=\(frequencyLabel)")
#endif
            } else {
                summaryText = frequencyLabel
            }
        }
    }

    // MARK: - Formatting helpers

    static func hm(_ timeString: String) -> String {
        let comps = timeString.split(separator: ":")
        guard comps.count >= 2 else { return timeString }
        return "\(comps[0]):\(comps[1])"
    }

    static func hms(_ seconds: Int) -> String {
        let h = seconds / 3600
        let m = (seconds % 3600) / 60
        let s = seconds % 60
        return String(format: "%02d:%02d:%02d", h, m, s)
    }

    static func prettyDuration(seconds: TimeInterval) -> String {
        let total = Int(seconds)
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let secs = total % 60

        if hours > 0 {
            return minutes > 0 ? "\(hours)h \(minutes)m" : "\(hours)h"
        }
        if minutes > 0 {
            return secs > 0 ? "\(minutes)m \(secs)s" : "\(minutes)m"
        }
        return "\(secs)s"
    }
}
