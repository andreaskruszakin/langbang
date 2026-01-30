import Foundation

// MARK: - Centralized Date Formatters
//
// All DateFormatter instances are expensive to create. This enum provides
// lazy static formatters that are created once and reused throughout the app.
//
// Usage:
//   let dayKey = AppFormatters.dayKey.string(from: date)
//   let date = AppFormatters.dayKey.date(from: "2024-01-15")
//   let time = date.toTimeString()
//   let iso = date.toISO8601()

public enum AppFormatters {
    
    // MARK: - Byte Count
    
    /// Formatter for human-readable file sizes (MB, KB, etc.)
    public static let byteCount: ByteCountFormatter = {
        let f = ByteCountFormatter()
        f.countStyle = .file
        return f
    }()
    
    /// Formatter for "Month Year" (e.g., January 2024)
    public static let monthYear: DateFormatter = {
        let f = DateFormatter()
        f.setLocalizedDateFormatFromTemplate("MMMM yyyy")
        return f
    }()

    /// Shared currency formatter for pricing
    public static let currency: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .currency
        return f
    }()
    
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

    /// Supabase timestamp with offset suffix
    public static let supabaseTimestampOffset: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSSSSZ" // handles +0000 or +00:00
        f.timeZone = TimeZone(secondsFromGMT: 0)
        f.locale = Locale(identifier: "en_US_POSIX")
        return f
    }()

    /// All formatters used for decoding Supabase dates, ordered by commonality.
    public static let decodingFormatters: [Any] = [
        iso8601,
        iso8601NoFraction,
        supabaseTimestamp,
        supabaseTimestampZ,
        supabaseTimestampNoMicro,
        supabaseTimestampOffset
    ]
}

// MARK: - Modern Semantic Format Styles

public extension FormatStyle where Self == Date.FormatStyle {
    /// 24-hour time (e.g., 14:30)
    static var tv_time24: Date.FormatStyle {
        .dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits)
    }

    /// 24-hour time without leading zero (e.g., 9:30)
    static var tv_time24NoLeading: Date.FormatStyle {
        .dateTime.hour(.defaultDigits(amPM: .omitted)).minute(.twoDigits)
    }
    
    /// 12-hour time with AM/PM (e.g., 2:30 PM)
    static var tv_time12: Date.FormatStyle {
        .dateTime.hour(.defaultDigits(amPM: .narrow)).minute(.twoDigits)
    }
    
    /// Short month and day (e.g., Jan 15)
    static var tv_monthDay: Date.FormatStyle {
        .dateTime.month(.abbreviated).day()
    }
    
    /// Abbreviated weekday (e.g., Mon)
    static var tv_weekday: Date.FormatStyle {
        .dateTime.weekday(.abbreviated)
    }
    
    /// Full weekday (e.g., Monday)
    static var tv_weekdayFull: Date.FormatStyle {
        .dateTime.weekday(.wide)
    }
}

// MARK: - Date Extensions

public extension Date {
    /// Converts date to day key string (yyyy-MM-dd) in current timezone
    func toDayKey() -> String {
        AppFormatters.dayKey.string(from: self)
    }
    
    /// Converts date to day key string in specified timezone
    func toDayKey(timeZone: TimeZone) -> String {
        if timeZone == .current {
            return AppFormatters.dayKey.string(from: self)
        }
        if timeZone.identifier == "UTC" || timeZone.secondsFromGMT() == 0 {
            return AppFormatters.dayKeyUTC.string(from: self)
        }
        
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = timeZone
        return formatter.string(from: self)
    }
    
    /// Converts date to ISO8601 string with fractional seconds
    func toISO8601() -> String {
        AppFormatters.iso8601.string(from: self)
    }
    
    /// Converts date to 24-hour time string (HH:mm)
    func toTimeString() -> String {
        self.formatted(.tv_time24)
    }
    
    /// Converts date to 12-hour time string (h:mm a)
    func toTime12String() -> String {
        self.formatted(.tv_time12)
    }
    
    /// Converts date to short month-day string (MMM d)
    func toMonthDayString() -> String {
        self.formatted(.tv_monthDay)
    }
    
    /// Converts date to short weekday string (EEE)
    func toWeekdayString() -> String {
        self.formatted(.tv_weekday)
    }
}

// MARK: - String Extensions

public extension String {
    /// Parses a day key string (yyyy-MM-dd) to Date in current timezone
    func dayKeyToDate() -> Date? {
        AppFormatters.dayKey.date(from: self)
    }
    
    /// Parses an ISO8601 string to Date (tries multiple formats)
    func iso8601ToDate() -> Date? {
        // Try with fractional seconds first
        if let date = AppFormatters.iso8601.date(from: self) {
            return date
        }
        // Try without fractional seconds
        if let date = AppFormatters.iso8601NoFraction.date(from: self) {
            return date
        }
        return nil
    }
    
    /// Parses an ISO8601 string to Date, falling back to current Date if parsing fails.
    func iso8601ToDateOrNow() -> Date {
        iso8601ToDate() ?? Date()
    }
}

// MARK: - Time Parsing Utilities

public extension AppFormatters {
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
        "\(from.formatted(.tv_time24NoLeading)) – \(to.formatted(.tv_time24NoLeading))"
    }
}
