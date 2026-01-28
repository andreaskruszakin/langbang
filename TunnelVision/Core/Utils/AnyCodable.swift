import Foundation

/// A type-safe wrapper for Any values that can be encoded and decoded.
/// Useful for handling flexible JSON data from Supabase.
public struct AnyCodable: Codable, Sendable {
    public let value: Any
    
    public init(_ value: Any) {
        self.value = value
    }
    
    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let obj = try? container.decode([String: AnyCodable].self) {
            self.value = obj.mapValues { $0.value }
            return
        }
        if let arr = try? container.decode([AnyCodable].self) {
            self.value = arr.map { $0.value }
            return
        }
        if let s = try? container.decode(String.self) {
            self.value = s
            return
        }
        if let i = try? container.decode(Int.self) {
            self.value = i
            return
        }
        if let d = try? container.decode(Double.self) {
            self.value = d
            return
        }
        if let b = try? container.decode(Bool.self) {
            self.value = b
            return
        }
        self.value = NSNull()
    }
    
    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch value {
        case let v as [String: Any]:
            try container.encode(v.mapValues { AnyCodable($0) })
        case let v as [Any]:
            try container.encode(v.map { AnyCodable($0) })
        case let v as String:
            try container.encode(v)
        case let v as Int:
            try container.encode(v)
        case let v as Double:
            try container.encode(v)
        case let v as Bool:
            try container.encode(v)
        default:
            try container.encodeNil()
        }
    }
}

extension AnyCodable: Equatable {
    public static func == (lhs: AnyCodable, rhs: AnyCodable) -> Bool {
        switch (lhs.value, rhs.value) {
        case let (l as String, r as String): return l == r
        case let (l as Int, r as Int): return l == r
        case let (l as Double, r as Double): return l == r
        case let (l as Bool, r as Bool): return l == r
        case (is NSNull, is NSNull): return true
        case let (l as [String: Any], r as [String: Any]):
            return NSDictionary(dictionary: l).isEqual(to: r)
        case let (l as [Any], r as [Any]):
            return NSArray(array: l).isEqual(to: r)
        default: return false
        }
    }
}
