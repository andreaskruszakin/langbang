import Foundation

struct CachePolicy {
    let ttl: TimeInterval
    let staleWhileRevalidate: TimeInterval?

    init(ttl: TimeInterval, staleWhileRevalidate: TimeInterval? = nil) {
        self.ttl = ttl
        self.staleWhileRevalidate = staleWhileRevalidate
    }
}

enum CacheResult<Value> {
    case hit(Value)
    case stale(Value)
    case miss
}

final class CacheStore<Value: Codable>: CacheIdentifying, CacheClearable {
    private struct CacheEntry: Codable {
        let cachedAt: Date
        let value: Value
    }

    private let namespace: String
    private let fileManager: FileManager
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()
    private let lock = NSLock()
    private var memory: [String: CacheEntry] = [:]

    init(namespace: String, fileManager: FileManager = .default) {
        self.namespace = namespace
        self.fileManager = fileManager
        encoder.dateEncodingStrategy = .iso8601
        decoder.dateDecodingStrategy = .iso8601
        loadFromDisk()
        CacheRegistry.shared.register(self)
    }

    var cacheIdentifier: String { namespace }

    func get(_ key: String, policy: CachePolicy) -> CacheResult<Value> {
        lock.lock()
        defer { lock.unlock() }

        guard let entry = memory[key] else { return .miss }
        let age = Date().timeIntervalSince(entry.cachedAt)
        if age <= policy.ttl {
            return .hit(entry.value)
        }
        if let staleTTL = policy.staleWhileRevalidate, age <= staleTTL {
            return .stale(entry.value)
        }
        memory.removeValue(forKey: key)
        saveToDisk()
        return .miss
    }

    func peek(_ key: String) -> Value? {
        lock.lock()
        defer { lock.unlock() }
        return memory[key]?.value
    }

    func set(_ value: Value, for key: String) {
        lock.lock()
        memory[key] = CacheEntry(cachedAt: Date(), value: value)
        lock.unlock()
        saveToDisk()
    }

    func invalidate(_ key: String) {
        lock.lock()
        memory.removeValue(forKey: key)
        lock.unlock()
        saveToDisk()
    }

    func clearAllCache() {
        lock.lock()
        memory.removeAll()
        lock.unlock()
        if let url = cacheURL {
            try? fileManager.removeItem(at: url)
        }
    }

    func allKeys() -> [String] {
        lock.lock()
        defer { lock.unlock() }
        return Array(memory.keys)
    }

    // MARK: - Private

    private var cacheURL: URL? {
        fileManager.urls(for: .cachesDirectory, in: .userDomainMask).first?
            .appendingPathComponent("\(namespace).json")
    }

    private func loadFromDisk() {
        guard let url = cacheURL,
              fileManager.fileExists(atPath: url.path),
              let data = try? Data(contentsOf: url),
              let entries = try? decoder.decode([String: CacheEntry].self, from: data) else {
            return
        }
        memory = entries
    }

    private func saveToDisk() {
        guard let url = cacheURL else { return }
        do {
            let data = try encoder.encode(memory)
            try data.write(to: url, options: .atomic)
        } catch {
            #if DEBUG
            print("⚠️ [CacheStore] Failed to save \(namespace): \(error.localizedDescription)")
            #endif
        }
    }
}
