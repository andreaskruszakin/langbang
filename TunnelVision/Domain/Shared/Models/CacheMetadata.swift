import Foundation

public struct CacheMetadata: Equatable, Sendable, Codable {
    public let isFromCache: Bool
    public let isStale: Bool

    public init(isFromCache: Bool, isStale: Bool) {
        self.isFromCache = isFromCache
        self.isStale = isStale
    }
}
