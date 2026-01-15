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
}
