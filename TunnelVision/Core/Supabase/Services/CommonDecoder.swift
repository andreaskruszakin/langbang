import Foundation

extension JSONDecoder {
    static func tv() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let s = try container.decode(String.self)
            // Try multiple formats commonly returned by Supabase
            let formatters: [Any] = [
                ISO8601DateFormatter(),
                {
                    let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSSSS"; f.timeZone = .init(secondsFromGMT: 0); return f
                }(),
                {
                    let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSSSS'Z'"; f.timeZone = .init(secondsFromGMT: 0); return f
                }(),
                {
                    let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd'T'HH:mm:ss'Z'"; f.timeZone = .init(secondsFromGMT: 0); return f
                }(),
                {
                    let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSSSS'+00:00'"; f.timeZone = .init(secondsFromGMT: 0); return f
                }()
            ]
            for fm in formatters {
                if let iso = fm as? ISO8601DateFormatter, let d = iso.date(from: s) { return d }
                if let df = fm as? DateFormatter, let d = df.date(from: s) { return d }
            }
            return Date()
        }
        return decoder
    }
}
