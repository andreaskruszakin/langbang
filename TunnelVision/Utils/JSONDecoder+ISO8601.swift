import Foundation

// Shared flexible ISO-8601/Supabase date decoding strategy
public extension JSONDecoder.DateDecodingStrategy {
    static var tv_iso8601Compatible: JSONDecoder.DateDecodingStrategy { .custom { decoder in
        let container = try decoder.singleValueContainer()
        let dateString = try container.decode(String.self)

        // Try multiple formats commonly returned by Supabase/PostgREST
        let formatters: [Any] = [
            ISO8601DateFormatter(),
            {
                let f = DateFormatter()
                f.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSSSS"; f.timeZone = .init(secondsFromGMT: 0); return f
            }(),
            {
                let f = DateFormatter()
                f.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSSSS'Z'"; f.timeZone = .init(secondsFromGMT: 0); return f
            }(),
            {
                let f = DateFormatter()
                f.dateFormat = "yyyy-MM-dd'T'HH:mm:ss'Z'"; f.timeZone = .init(secondsFromGMT: 0); return f
            }(),
            {
                let f = DateFormatter()
                f.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSSSS'+00:00'"; f.timeZone = .init(secondsFromGMT: 0); return f
            }()
        ]
        for formatter in formatters {
            if let iso = formatter as? ISO8601DateFormatter, let d = iso.date(from: dateString) { return d }
            if let df = formatter as? DateFormatter, let d = df.date(from: dateString) { return d }
        }
        // Fallback
        return Date()
    } }
}


