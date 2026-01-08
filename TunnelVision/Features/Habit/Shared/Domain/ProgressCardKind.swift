import Foundation

// MARK: - ProgressCardKind

/// Defines the type of progress card to display for different habit types
enum ProgressCardKind: Equatable {
    /// Track habit with a maximum goal value
    case track(maxValue: Int)
    
    /// Schedule habit with start/end times for live countdown
    /// - Parameters:
    ///   - isStarted: Whether the schedule has been started (user tapped Start or auto-started)
    ///   - startTime: Schedule start time (e.g., Date for 09:00 today)
    ///   - endTime: Schedule end time (e.g., Date for 21:00 today)
    ///   - startLabel: Display label for start (e.g., "09:00")
    ///   - endLabel: Display label for end (e.g., "21:00")
    case schedule(isStarted: Bool, startTime: Date, endTime: Date, startLabel: String, endLabel: String)
    
    /// Timer habit with duration and optional live countdown
    /// - Parameters:
    ///   - isStarted: Whether the timer has been started
    ///   - totalSeconds: Total duration of the timer
    ///   - remainingSeconds: Remaining time (only valid when started)
    ///   - startLabel: Start time label (e.g., "15:23") - only shown when started
    ///   - endLabel: End time label (e.g., "15:53") - only shown when started
    case timer(isStarted: Bool, totalSeconds: TimeInterval, remainingSeconds: TimeInterval, startLabel: String, endLabel: String)
    
    /// Simple progress bar with label (fallback)
    case simple
    
    // MARK: - Convenience Properties
    
    /// Whether this is a schedule habit
    var isSchedule: Bool {
        if case .schedule = self { return true }
        return false
    }
    
    /// Whether this is a timer habit
    var isTimer: Bool {
        if case .timer = self { return true }
        return false
    }
    
    /// Whether this is a track habit
    var isTrack: Bool {
        if case .track = self { return true }
        return false
    }
}
