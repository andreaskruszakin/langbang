import Foundation
import Supabase

/// Standardized mapper for JSONB columns stored as AnyJSON in Supabase DTOs.
enum AnyJSONMapper {
    /// Decodes AnyJSON into a concrete Codable type.
    static func map<T: Codable>(_ anyJson: AnyJSON) -> T? {
        guard let data = try? JSONEncoder().encode(anyJson) else {
            return nil
        }
        return try? JSONDecoder().decode(T.self, from: data)
    }
    
    /// Decodes AnyJSON into an array of Strings (common for identifiers).
    static func toStringArray(_ anyJson: AnyJSON) -> [String] {
        switch anyJson.value {
        case let array as [String]:
            return array
        case let string as String:
            return [string]
        case let array as [Any]:
            return array.compactMap { $0 as? String }
        default:
            return []
        }
    }

    /// Decodes AnyCodable into an array of Strings.
    static func toStringArray(_ anyCodable: AnyCodable) -> [String] {
        if let array = anyCodable.value as? [String] {
            return array
        }
        if let string = anyCodable.value as? String {
            return [string]
        }
        if let array = anyCodable.value as? [Any] {
            return array.compactMap { $0 as? String }
        }
        return []
    }
}
