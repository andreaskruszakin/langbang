import Foundation

// MARK: - DateComponents Extensions
//
// Time string parsing utilities consolidated from duplicate implementations.

public extension DateComponents {
    /// Parses a time string (HH:mm:ss or HH:mm) into DateComponents with hour and minute
    /// Returns nil if the string is nil or invalid format
    ///
    /// Examples:
    ///   - "08:30:00" → DateComponents(hour: 8, minute: 30)
    ///   - "14:45" → DateComponents(hour: 14, minute: 45)
    ///   - "invalid" → nil
    static func fromTimeString(_ timeStr: String?) -> DateComponents? {
        guard let timeStr = timeStr else { return nil }
        let parts = timeStr.split(separator: ":")
        guard parts.count >= 2,
              let hour = Int(parts[0]),
              let minute = Int(parts[1]) else { return nil }
        return DateComponents(hour: hour, minute: minute)
    }
}
