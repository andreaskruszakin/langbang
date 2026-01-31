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
        map { $0.uuidString.lowercased() }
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