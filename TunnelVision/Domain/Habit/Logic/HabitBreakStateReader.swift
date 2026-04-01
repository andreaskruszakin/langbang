import Foundation

/// Logic for reading and interpreting habit break (pause) state.
/// Moved to Core/Utils and refactored to use ShieldRepositoryProtocol.
public struct HabitBreakStateReader {
    private let shieldRepository: ShieldRepositoryProtocol
    
    public init(shieldRepository: ShieldRepositoryProtocol) {
        self.shieldRepository = shieldRepository
    }
    
    // MARK: - Break State
    
    /// Check if a habit is currently on break and return the start time if so.
    /// Returns nil if break has expired or started on a different day.
    public func breakStartTime(habitId: UUID, for date: Date = Date.now) -> Date? {
        guard let state = shieldRepository.getBreakState(habitId: habitId),
              let startTime = state.startTime else {
            return nil
        }
        
        // Only return if break started on the same day
        let calendar = Calendar.current
        if calendar.isDate(startTime, inSameDayAs: date) {
            if let endTime = breakEndTime(habitId: habitId, state: state),
               Date.now >= endTime {
                // Break expired
                return nil
            }
            return startTime
        }
        return nil
    }

    /// Remaining break time in seconds (counts down to 0).
    /// Returns nil if no active break.
    public func breakRemainingSeconds(habitId: UUID, now: Date = Date.now) -> TimeInterval? {
        guard let state = shieldRepository.getBreakState(habitId: habitId),
              let _ = breakStartTime(habitId: habitId, for: now),
              let endTime = breakEndTime(habitId: habitId, state: state) else {
            return nil
        }
        let remaining = endTime.timeIntervalSince(now)
        return remaining > 0 ? remaining : nil
    }
    
    /// Get the break end time for a habit (when break will auto-resume)
    public func breakEndTime(habitId: UUID) -> Date? {
        guard let state = shieldRepository.getBreakState(habitId: habitId) else { return nil }
        return breakEndTime(habitId: habitId, state: state)
    }
    
    private func breakEndTime(habitId: UUID, state: (startTime: Date?, endTime: Date?, durationMinutes: Int)) -> Date? {
        if let et = state.endTime { return et }
        
        guard let startTime = state.startTime, state.durationMinutes > 0 else { return nil }
        return startTime.addingTimeInterval(TimeInterval(state.durationMinutes * 60))
    }
    
    /// Get remaining break time in seconds (nil if no end time or expired)
    public func remainingBreakTime(habitId: UUID, now: Date = Date.now) -> TimeInterval? {
        guard let endTime = breakEndTime(habitId: habitId) else { return nil }
        let remaining = endTime.timeIntervalSince(now)
        return remaining > 0 ? remaining : nil
    }
    
    /// Calculate break duration from start time (elapsed)
    public func breakDuration(from startTime: Date) -> TimeInterval {
        Date.now.timeIntervalSince(startTime)
    }
    
    // MARK: - Formatters
    
    /// Format remaining break time as "Xm Xs" (e.g., "4m 32s")
    public static func formatRemainingBreakTime(_ seconds: TimeInterval) -> String {
        let totalSeconds = Int(max(0, seconds))
        let minutes = totalSeconds / 60
        let secs = totalSeconds % 60
        
        if minutes > 0 {
            return "\(minutes)m \(secs)s"
        } else {
            return "\(secs)s"
        }
    }
    
    /// Format break duration as MM:SS or HH:MM:SS
    public static func formatBreakDuration(_ duration: TimeInterval) -> String {
        HabitTimeFormatter.remaining(duration)
    }
}