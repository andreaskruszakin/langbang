import Foundation

public enum CacheEventResult: String, Sendable {
    case hit
    case stale
    case miss
    case refresh
    case invalidate
}

public struct CacheEvent: Sendable {
    public let namespace: String
    public let operation: String
    public let key: String
    public let result: CacheEventResult
    public let duration: TimeInterval?

    public init(namespace: String, operation: String, key: String, result: CacheEventResult, duration: TimeInterval? = nil) {
        self.namespace = namespace
        self.operation = operation
        self.key = key
        self.result = result
        self.duration = duration
    }
}

public protocol CacheEventLogging: AnyObject, Sendable {
    func log(_ event: CacheEvent)
}

public final class CachePrintLogger: CacheEventLogging, Sendable {
    public init() {}

    public func log(_ event: CacheEvent) {
        #if DEBUG
        if let duration = event.duration {
            let ms = Int(duration * 1000)
            print("[Cache] \(event.result.rawValue.uppercased()) \(event.namespace) \(event.operation) key=\(event.key) \(ms)ms")
        } else {
            print("[Cache] \(event.result.rawValue.uppercased()) \(event.namespace) \(event.operation) key=\(event.key)")
        }
        #endif
    }
}
