import Foundation

// MARK: - Centralized Time Formatting
//
// All time/duration formatting utilities consolidated from 11+ duplicate implementations.
//
// Usage:
//   let text = TimeFormatters.prettyHM(3665)      // "1h 1m"
//   let text = TimeFormatters.hms(3665)           // "01:01:05"
//   let text = TimeFormatters.startingIn(3665)   // "1h 1m"
//   let text = TimeFormatters.remaining(125)     // "2:05" or "1:02:05"

public enum TimeFormatters {
    
    // MARK: - Human-Readable Duration (Xh Xm format)
    
    /// Formats duration as "Xh Xm" or "Xm" (e.g., "1h 30m", "45m")
    /// Used for displaying habit durations, timer totals, etc.
    public static func prettyHM(_ seconds: TimeInterval) -> String {
        prettyHM(Int(seconds))
    }
    
    /// Formats duration as "Xh Xm" or "Xm" from integer seconds
    public static func prettyHM(_ seconds: Int) -> String {
        let h = seconds / 3600
        let m = (seconds % 3600) / 60
        if h > 0 {
            return m > 0 ? "\(h)h \(m)m" : "\(h)h"
        }
        return "\(m)m"
    }
    
    // MARK: - Starting In / Countdown (Xh Xm format)
    
    /// Formats "starting in" countdown as "Xh Xm" or "Xm"
    /// Returns "0m" for zero or negative values
    public static func startingIn(_ seconds: TimeInterval) -> String {
        guard seconds > 0 else { return "0m" }
        return prettyHM(seconds)
    }
    
    // MARK: - Digital Clock Format (HH:MM:SS)
    
    /// Formats duration as HH:MM:SS (always shows hours, e.g., "01:02:03")
    public static func hms(_ seconds: Int) -> String {
        let h = seconds / 3600
        let m = (seconds % 3600) / 60
        let s = seconds % 60
        return String(format: "%02d:%02d:%02d", h, m, s)
    }
    
    /// Formats duration as HH:MM:SS from TimeInterval
    public static func hms(_ seconds: TimeInterval) -> String {
        hms(Int(max(0, seconds)))
    }
    
    // MARK: - Remaining Time (adaptive format)
    
    /// Formats remaining time as H:MM:SS or MM:SS (hides hours if zero)
    /// Used for countdown timers, break durations, etc.
    public static func remaining(_ seconds: TimeInterval) -> String {
        remaining(Int(max(0, seconds)))
    }
    
    /// Formats remaining time as H:MM:SS or MM:SS from integer seconds
    public static func remaining(_ seconds: Int) -> String {
        let t = max(0, seconds)
        let h = t / 3600
        let m = (t % 3600) / 60
        let s = t % 60
        
        if h > 0 {
            return String(format: "%d:%02d:%02d", h, m, s)
        }
        return String(format: "%d:%02d", m, s)
    }
    
    // MARK: - Break Duration (same as remaining)
    
    /// Formats break duration as H:MM:SS or MM:SS
    /// Alias for `remaining()` for semantic clarity
    public static func breakDuration(_ seconds: TimeInterval) -> String {
        remaining(seconds)
    }
}
