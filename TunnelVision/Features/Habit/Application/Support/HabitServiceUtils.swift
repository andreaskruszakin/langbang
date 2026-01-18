import Foundation

// MARK: - Centralized Logging

enum HabitLogger {
    static func debug(_ message: @autoclosure () -> String, file: String = #file, line: Int = #line) {
        #if DEBUG
        let filename = (file as NSString).lastPathComponent
        print("[\(filename):\(line)] \(message())")
        #endif
    }

    static func info(_ message: @autoclosure () -> String) {
        #if DEBUG
        print("ℹ️ [Habit] \(message())")
        #endif
    }

    static func warn(_ message: @autoclosure () -> String) {
        #if DEBUG
        print("⚠️ [Habit] \(message())")
        #endif
    }

    static func error(_ message: @autoclosure () -> String) {
        #if DEBUG
        print("❌ [Habit] \(message())")
        #endif
    }
}

// MARK: - Centralized Date Formatting
//
// HabitDateFormatter is now a typealias to AppDateFormatters.
// See: Core/Utils/DateFormatters.swift for all date formatting utilities.

enum HabitDateFormatter {
    /// ISO8601 formatter for Supabase timestamps (with fractional seconds for CAS)
    static var iso8601: ISO8601DateFormatter { AppDateFormatters.iso8601 }
    
    /// Parses a time string like "08:30:00" into seconds since midnight
    static func secondsSinceMidnight(_ time: String) -> Int? {
        AppDateFormatters.secondsSinceMidnight(time)
    }
    
    /// Returns the start of day (midnight) in a given timezone
    static func localDayStart(for date: Date, timezone: TimeZone) -> Date? {
        AppDateFormatters.localDayStart(for: date, timezone: timezone)
    }
}

// MARK: - Day Key Utilities

enum DayKeyUtils {
    /// Computes a day_key string in the given timezone (defaults to current)
    static func dayKey(_ date: Date, timeZone: TimeZone? = nil) -> String {
        date.tv_dayKey(timeZone: timeZone)
    }

    /// Trims whitespace and validates format
    static func sanitize(_ key: String) -> String {
        let trimmed = key.trimmed
        guard isValid(trimmed) else {
            assertionFailure("Invalid day key format: \(key)")
            return trimmed
        }
        return trimmed
    }

    /// Deduplicates and validates a list of day keys
    static func normalize(_ keys: [String]) -> [String] {
        var seen = Set<String>()
        var ordered: [String] = []
        for key in keys {
            let trimmed = key.trimmed
            guard !trimmed.isEmpty, isValid(trimmed) else { continue }
            if seen.insert(trimmed).inserted { ordered.append(trimmed) }
        }
        return ordered
    }

    /// Checks if a string is a valid yyyy-MM-dd day key
    static func isValid(_ key: String) -> Bool {
        key.count == 10 && key.range(of: #"^\d{4}-\d{2}-\d{2}$"#, options: .regularExpression) != nil
    }

    #if DEBUG
    static func assertValid(_ keys: [String]) {
        assert(!keys.isEmpty, "dayKeys must not be empty")
        for key in keys { assert(isValid(key), "Invalid day_key: \(key)") }
    }
    #endif
}
