import Foundation

// MARK: - Centralized Date Formatters
//
// All DateFormatter instances are expensive to create. This enum provides
// lazy static formatters that are created once and reused throughout the app.
//
// Usage:
//   let dayKey = AppDateFormatters.dayKey.string(from: date)
//   let date = AppDateFormatters.dayKey.date(from: "2024-01-15")
//   let time = date.toTimeString()
//   let iso = date.toISO8601()

public enum AppDateFormatters {
    
    // MARK: - Day Key (yyyy-MM-dd)
    
    /// Day key formatter (yyyy-MM-dd) - used for habit occurrences, streaks, etc.
    /// Uses current timezone by default.
    public static let dayKey: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = .current
        return f
    }()
    
    /// Day key formatter with UTC timezone
    public static let dayKeyUTC: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")
        return f
    }()
    
    // MARK: - ISO8601 Formatters
    
    /// ISO8601 formatter with fractional seconds (for Supabase CAS operations)
    public static let iso8601: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        f.timeZone = TimeZone(secondsFromGMT: 0)
        return f
    }()
    
    /// ISO8601 formatter without fractional seconds (fallback for parsing)
    public static let iso8601NoFraction: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        f.timeZone = TimeZone(secondsFromGMT: 0)
        return f
    }()
    
    /// ISO8601 date-only formatter (yyyy-MM-dd)
    public static let iso8601DateOnly: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withFullDate]
        f.timeZone = TimeZone(secondsFromGMT: 0)
        return f
    }()
    
    // MARK: - Time Display (24-hour)
    
    /// 24-hour time with leading zero (HH:mm) - e.g., "09:30", "14:45"
    public static let time24: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        f.locale = Locale(identifier: "en_US_POSIX")
        return f
    }()
    
    /// 24-hour time without leading zero (H:mm) - e.g., "9:30", "14:45"
    public static let time24NoLeading: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "H:mm"
        f.locale = Locale(identifier: "en_US_POSIX")
        return f
    }()
    
    // MARK: - Time Display (12-hour)
    
    /// 12-hour time with AM/PM (h:mm a) - e.g., "9:30 AM", "2:45 PM"
    public static let time12: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "h:mm a"
        f.locale = Locale(identifier: "en_US_POSIX")
        return f
    }()
    
    // MARK: - Display Dates
    
    /// Short month and day (MMM d) - e.g., "Jan 15", "Dec 3"
    public static let monthDay: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "MMM d"
        f.locale = Locale.current
        return f
    }()
    
    /// Day number only (d) - e.g., "15", "3"
    public static let dayNumber: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "d"
        return f
    }()
    
    /// Short weekday (E) - e.g., "Mon", "Tue"
    public static let weekdayShort: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "E"
        return f
    }()
    
    /// Abbreviated weekday (EEE) - e.g., "Mon", "Tue"
    public static let weekdayAbbr: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "EEE"
        return f
    }()
    
    /// Full weekday (EEEE) - e.g., "Monday", "Tuesday"
    public static let weekdayFull: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "EEEE"
        return f
    }()
    
    // MARK: - Supabase Timestamp Formats (for decoding)
    
    /// Supabase timestamp with microseconds
    public static let supabaseTimestamp: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSSSS"
        f.timeZone = TimeZone(secondsFromGMT: 0)
        f.locale = Locale(identifier: "en_US_POSIX")
        return f
    }()
    
    /// Supabase timestamp with microseconds and Z suffix
    public static let supabaseTimestampZ: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSSSS'Z'"
        f.timeZone = TimeZone(secondsFromGMT: 0)
        f.locale = Locale(identifier: "en_US_POSIX")
        return f
    }()
    
    /// Supabase timestamp with Z suffix (no microseconds)
    public static let supabaseTimestampNoMicro: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd'T'HH:mm:ss'Z'"
        f.timeZone = TimeZone(secondsFromGMT: 0)
        f.locale = Locale(identifier: "en_US_POSIX")
        return f
    }()
}

// MARK: - Date Extensions

public extension Date {
    /// Converts date to day key string (yyyy-MM-dd) in current timezone
    func toDayKey() -> String {
        AppDateFormatters.dayKey.string(from: self)
    }
    
    /// Converts date to day key string in specified timezone
    func toDayKey(timeZone: TimeZone) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = timeZone
        return formatter.string(from: self)
    }
    
    /// Converts date to ISO8601 string with fractional seconds
    func toISO8601() -> String {
        AppDateFormatters.iso8601.string(from: self)
    }
    
    /// Converts date to 24-hour time string (HH:mm)
    func toTimeString() -> String {
        AppDateFormatters.time24.string(from: self)
    }
    
    /// Converts date to 12-hour time string (h:mm a)
    func toTime12String() -> String {
        AppDateFormatters.time12.string(from: self)
    }
    
    /// Converts date to short month-day string (MMM d)
    func toMonthDayString() -> String {
        AppDateFormatters.monthDay.string(from: self)
    }
    
    /// Converts date to short weekday string (EEE)
    func toWeekdayString() -> String {
        AppDateFormatters.weekdayAbbr.string(from: self)
    }
}

// MARK: - String Extensions

public extension String {
    /// Parses a day key string (yyyy-MM-dd) to Date in current timezone
    func dayKeyToDate() -> Date? {
        AppDateFormatters.dayKey.date(from: self)
    }
    
    /// Parses an ISO8601 string to Date (tries multiple formats)
    func iso8601ToDate() -> Date? {
        // Try with fractional seconds first
        if let date = AppDateFormatters.iso8601.date(from: self) {
            return date
        }
        // Try without fractional seconds
        if let date = AppDateFormatters.iso8601NoFraction.date(from: self) {
            return date
        }
        return nil
    }
}

// MARK: - Time Parsing Utilities

public extension AppDateFormatters {
    /// Parses a time string like "08:30:00" or "08:30" into seconds since midnight
    static func secondsSinceMidnight(_ time: String) -> Int? {
        let parts = time.split(separator: ":").compactMap { Int($0) }
        guard parts.count >= 2 else { return nil }
        let hour = parts[0]
        let minute = parts[1]
        let second = parts.count > 2 ? parts[2] : 0
        return hour * 3600 + minute * 60 + second
    }
    
    /// Returns the start of day (midnight) in a given timezone
    static func localDayStart(for date: Date, timezone: TimeZone) -> Date? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timezone
        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        return calendar.date(from: comps)
    }
    
    /// Formats a time range as "HH:mm – HH:mm"
    static func formatTimeRange(from: Date, to: Date) -> String {
        "\(time24NoLeading.string(from: from)) – \(time24NoLeading.string(from: to))"
    }
}

// MARK: - Legacy Compatibility

/// Backward-compatible typealias for existing code using HabitDateFormatter
/// New code should use AppDateFormatters directly.
public typealias HabitDateFormatter_Legacy = AppDateFormatters
