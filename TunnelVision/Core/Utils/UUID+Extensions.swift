import Foundation

// MARK: - UUID Extensions
//
// Supabase requires lowercase UUIDs for queries.
// This extension centralizes the conversion to avoid 148+ repeated .lowercased() calls.

public extension UUID {
    /// Returns the UUID string in lowercase format required by Supabase
    /// Use this instead of `uuidString.lowercased()` throughout the codebase
    var supabaseString: String {
        uuidString.lowercased()
    }
}

// MARK: - Array Extension for Bulk Conversions

public extension Array where Element == UUID {
    /// Converts array of UUIDs to lowercase strings for Supabase queries
    var supabaseStrings: [String] {
        map { $0.supabaseString }
    }
}
