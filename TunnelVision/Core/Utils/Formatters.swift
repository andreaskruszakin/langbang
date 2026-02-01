import Foundation

// MARK: - AppFormatters

/// Centralized Date and Number formatters.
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
    
    // MARK: - Supabase Timestamp Formats
    
    public static let supabaseTimestamp: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSSSS"
        f.timeZone = TimeZone(secondsFromGMT: 0)
        f.locale = Locale(identifier: "en_US_POSIX")
        return f
    }()
    
    public static let supabaseTimestampZ: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSSSS'Z'"
        f.timeZone = TimeZone(secondsFromGMT: 0)
        f.locale = Locale(identifier: "en_US_POSIX")
        return f
    }()
    
    public static let supabaseTimestampNoMicro: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd'T'HH:mm:ss'Z'"
        f.timeZone = TimeZone(secondsFromGMT: 0)
        f.locale = Locale(identifier: "en_US_POSIX")
        return f
    }()

    public static let supabaseTimestampOffset: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSSSSZ"
        f.timeZone = TimeZone(secondsFromGMT: 0)
        f.locale = Locale(identifier: "en_US_POSIX")
        return f
    }()

    public static let decodingFormatters: [Any] = [
        iso8601,
        iso8601NoFraction,
        supabaseTimestamp,
        supabaseTimestampZ,
        supabaseTimestampNoMicro,
        supabaseTimestampOffset
    ]
    
    // MARK: - Utilities
    
    public static func secondsSinceMidnight(_ time: String) -> Int? {
        let parts = time.split(separator: ":").compactMap { Int($0) }
        guard parts.count >= 2 else { return nil }
        let hour = parts[0]
        let minute = parts[1]
        let second = parts.count > 2 ? parts[2] : 0
        return hour * 3600 + minute * 60 + second
    }
    
    public static func localDayStart(for date: Date, timezone: TimeZone) -> Date? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timezone
        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        return calendar.date(from: comps)
    }
    
    public static func formatTimeRange(from: Date, to: Date) -> String {
        "\(from.formatted(.tv_time24NoLeading)) – \(to.formatted(.tv_time24NoLeading))"
    }
}

// MARK: - TimeFormatters

public enum TimeFormatters {
    public static func prettyHM(_ seconds: TimeInterval) -> String {
        prettyHM(Int(seconds))
    }
    
    public static func prettyHM(_ seconds: Int) -> String {
        let h = seconds / 3600
        let m = (seconds % 3600) / 60
        if h > 0 {
            return m > 0 ? "\(h)h \(m)m" : "\(h)h"
        }
        return "\(m)m"
    }
    
    public static func startingIn(_ seconds: TimeInterval) -> String {
        guard seconds > 0 else { return "0m" }
        return prettyHM(seconds)
    }
    
    public static func hms(_ seconds: Int) -> String {
        let h = seconds / 3600
        let m = (seconds % 3600) / 60
        let s = seconds % 60
        return String(format: "%02d:%02d:%02d", h, m, s)
    }
    
    public static func hms(_ seconds: TimeInterval) -> String {
        hms(Int(max(0, seconds)))
    }
    
    public static func remaining(_ seconds: TimeInterval) -> String {
        remaining(Int(max(0, seconds)))
    }
    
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
    
    public static func breakDuration(_ seconds: TimeInterval) -> String {
        remaining(seconds)
    }
}

// MARK: - RecurrenceLabelFormatter

enum RecurrenceLabelFormatter {
    static func label(for days: Set<Int>, placeholder: String = "") -> String {
        if days.isEmpty { return placeholder }
        if days.count == 7 { return "Daily" }
        if days == Set([1, 2, 3, 4, 5]) { return "Weekdays" }
        if days == Set([6, 7]) { return "Weekends" }
        let names = ["", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
        let sorted = days.sorted()
        if sorted.count == 1, let day = sorted.first, day >= 1 && day <= 7 {
            return "Every \(names[day])"
        }
        if sorted.count <= 3 {
            let label = sorted
                .compactMap { ($0 >= 1 && $0 <= 7) ? names[$0] : nil }
                .joined(separator: ", ")
            return label.isEmpty ? placeholder : "Every \(label)"
        }
        return "\(sorted.count)x/week"
    }
}




public extension Date.FormatStyle {
    
}
