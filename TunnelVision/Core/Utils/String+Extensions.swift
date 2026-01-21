import Foundation

// MARK: - String Extensions
//
// Common string manipulation utilities consolidated from 30+ duplicate implementations.

public extension String {
    /// Returns string with leading/trailing whitespace and newlines removed
    /// Use instead of `trimmingCharacters(in: .whitespacesAndNewlines)`
    var trimmed: String {
        trimmingCharacters(in: .whitespacesAndNewlines)
    }
    
    /// Returns true if the trimmed string is empty
    var isBlank: Bool {
        trimmed.isEmpty
    }
    
    /// Returns nil if the trimmed string is empty, otherwise returns the trimmed string
    var nilIfBlank: String? {
        let t = trimmed
        return t.isEmpty ? nil : t
    }
    
    // MARK: - Time String Formatting
    
    /// Truncates time string "HH:mm:ss" to "HH:mm"
    ///
    /// Examples:
    ///   - "14:30:00" → "14:30"
    ///   - "08:15" → "08:15"
    ///   - "invalid" → "invalid"
    var hourMinute: String {
        let parts = split(separator: ":")
        guard parts.count >= 2 else { return self }
        return "\(parts[0]):\(parts[1])"
    }
    
    // MARK: - String Combination
    
    /// Combines self with optional detail using a separator.
    ///
    /// Examples:
    ///   - "Daily".appending(detail: "1h 30m") → "Daily, 1h 30m"
    ///   - "".appending(detail: "1h 30m") → "1h 30m"
    ///   - "Daily".appending(detail: nil) → "Daily"
    ///   - "Daily".appending(detail: "") → "Daily"
    func appending(detail: String?, separator: String = ", ") -> String {
        guard let detail, !detail.isEmpty else { return self }
        return isEmpty ? detail : "\(self)\(separator)\(detail)"
    }
    
    // MARK: - Fallback for Blank Strings
    
    /// Returns trimmed self or fallback if blank.
    ///
    /// Examples:
    ///   - "  Hello  ".orDefault("Untitled") → "Hello"
    ///   - "".orDefault("Untitled") → "Untitled"
    ///   - "   ".orDefault("Untitled") → "Untitled"
    func orDefault(_ fallback: String) -> String {
        let t = trimmed
        return t.isEmpty ? fallback : t
    }
    
    // MARK: - Day Key Math (Core/Utils/DateFormatters.swift dependencies)
    
    /// Returns true if this dayKey is exactly 1 day before the given reference key
    func isYesterday(relativeTo referenceKey: String) -> Bool {
        guard let refDate = referenceKey.dayKeyToDate(),
              let myDate = self.dayKeyToDate() else { return false }
        
        // Use configured calendar from DateFormatters
        let calendar = Date.tv_calendar
        guard let yesterday = calendar.date(byAdding: .day, value: -1, to: refDate) else { return false }
        
        return calendar.isDate(myDate, inSameDayAs: yesterday)
    }
    
    /// Returns the number of days between this key and the end key
    func daysBetween(to endKey: String) -> Int {
        guard let startDate = self.dayKeyToDate(),
              let endDate = endKey.dayKeyToDate() else { return 0 }
        
        let components = Date.tv_calendar.dateComponents([.day], from: startDate, to: endDate)
        return components.day ?? 0
    }
    
    /// Returns the next day's key
    var nextDayKey: String? {
        guard let date = self.dayKeyToDate(),
              let next = Date.tv_calendar.date(byAdding: .day, value: 1, to: date) else { return nil }
        return next.toDayKey()
    }
    
    /// Returns the previous day's key
    var previousDayKey: String? {
        guard let date = self.dayKeyToDate(),
              let prev = Date.tv_calendar.date(byAdding: .day, value: -1, to: date) else { return nil }
        return prev.toDayKey()
    }
}

// MARK: - Optional String Extensions

public extension Optional where Wrapped == String {
    /// Returns trimmed string or fallback if nil/blank.
    ///
    /// Examples:
    ///   - "  Hello  ".orDefault("Untitled") → "Hello"
    ///   - "".orDefault("Untitled") → "Untitled"
    ///   - nil.orDefault("Untitled") → "Untitled"
    ///   - "   ".orDefault("Untitled") → "Untitled"
    func orDefault(_ fallback: String) -> String {
        guard let value = self?.trimmed, !value.isEmpty else { return fallback }
        return value
    }
}