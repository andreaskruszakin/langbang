import Foundation

protocol CacheIdentifying: AnyObject, Sendable {
    var cacheIdentifier: String { get }
}

protocol CacheClearable: AnyObject, Sendable {
    func clearAllCache()
}

final class CacheRegistry {
    static let shared = CacheRegistry()

    private let caches = NSHashTable<AnyObject>.weakObjects()
    private let lock = NSLock()

    private init() {}

    func register(_ cache: CacheIdentifying & CacheClearable) {
        lock.lock()
        caches.add(cache)
        lock.unlock()
    }

    func clearAll() {
        lock.lock()
        let all = caches.allObjects
        lock.unlock()

        for cache in all {
            (cache as? CacheClearable)?.clearAllCache()
        }
    }
}
