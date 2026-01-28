import Foundation

// Shared flexible ISO-8601/Supabase date decoding strategy
public extension JSONDecoder.DateDecodingStrategy {
    static var tv_iso8601Compatible: JSONDecoder.DateDecodingStrategy { .custom { decoder in
        let container = try decoder.singleValueContainer()
        let dateString = try container.decode(String.self)

        for formatter in AppFormatters.decodingFormatters {
            if let iso = formatter as? ISO8601DateFormatter, let d = iso.date(from: dateString) { return d }
            if let df = formatter as? DateFormatter, let d = df.date(from: dateString) { return d }
        }
        // Fallback
        return Date()
    } }
}


