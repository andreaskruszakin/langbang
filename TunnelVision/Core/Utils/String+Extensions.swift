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
