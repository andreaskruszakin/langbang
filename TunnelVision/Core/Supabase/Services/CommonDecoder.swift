import Foundation

public extension JSONDecoder {
    /// Standard TunnelVision decoder with flexible ISO-8601/Supabase date support.
    static func tv() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .tv_iso8601Compatible
        return decoder
    }
}