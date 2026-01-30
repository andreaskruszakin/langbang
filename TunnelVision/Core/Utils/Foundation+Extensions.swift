import Foundation

// MARK: - String Extensions

public extension String {
    /// Returns string with leading/trailing whitespace and newlines removed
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
    
    /// Truncates time string "HH:mm:ss" to "HH:mm"
    var hourMinute: String {
        let parts = split(separator: ":")
        guard parts.count >= 2 else { return self }
        return "\(parts[0]):\(parts[1])"
    }
    
    /// Combines self with optional detail using a separator.
    func appending(detail: String?, separator: String = ", ") -> String {
        guard let detail, !detail.isEmpty else { return self }
        return isEmpty ? detail : "\(self)\(separator)\(detail)"
    }
    
    /// Returns trimmed self or fallback if blank.
    func orDefault(_ fallback: String) -> String {
        let t = trimmed
        return t.isEmpty ? fallback : t
    }
    
    // MARK: - Day Key Math
    
    /// Returns true if this dayKey is exactly 1 day before the given reference key
    func isYesterday(relativeTo referenceKey: String) -> Bool {
        guard let refDate = referenceKey.dayKeyToDate(),
              let myDate = self.dayKeyToDate() else { return false }
        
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

public extension Optional where Wrapped == String {
    /// Returns trimmed string or fallback if nil/blank.
    func orDefault(_ fallback: String) -> String {
        guard let value = self?.trimmed, !value.isEmpty else { return fallback }
        return value
    }
}

// MARK: - UUID Extensions

public extension UUID {
    /// Returns the UUID string in lowercase format required by Supabase
    var supabaseString: String {
        uuidString.lowercased()
    }
}

public extension Array where Element == UUID {
    /// Converts array of UUIDs to lowercase strings for Supabase queries
    var supabaseStrings: [String] {
        map { $0.supabaseString }
    }
}

// MARK: - DateComponents Extensions

public extension DateComponents {
    /// Parses a time string (HH:mm:ss or HH:mm) into DateComponents with hour and minute
    static func fromTimeString(_ timeStr: String?) -> DateComponents? {
        guard let timeStr = timeStr else { return nil }
        let parts = timeStr.split(separator: ":")
        guard parts.count >= 2,
              let hour = Int(parts[0]),
              let minute = Int(parts[1]) else { return nil }
        return DateComponents(hour: hour, minute: minute)
    }
}

// MARK: - JSONDecoder Extensions

public extension JSONDecoder {
    /// Standard TunnelVision decoder with flexible ISO-8601/Supabase date support.
    static func tv() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .tv_iso8601Compatible
        return decoder
    }
}

public extension JSONDecoder.DateDecodingStrategy {
    /// Shared flexible ISO-8601/Supabase date decoding strategy
    static var tv_iso8601Compatible: JSONDecoder.DateDecodingStrategy { 
        .custom { decoder in
            let container = try decoder.singleValueContainer()
            let dateString = try container.decode(String.self)

            for formatter in AppFormatters.decodingFormatters {
                if let iso = formatter as? ISO8601DateFormatter, let d = iso.date(from: dateString) { return d }
                if let df = formatter as? DateFormatter, let d = df.date(from: dateString) { return d }
            }
            return Date()
        } 
    }
}
