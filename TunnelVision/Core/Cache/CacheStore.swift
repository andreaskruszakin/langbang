import Foundation

struct CachePolicy: Sendable {
    let ttl: TimeInterval
    let staleWhileRevalidate: TimeInterval?

    init(ttl: TimeInterval, staleWhileRevalidate: TimeInterval? = nil) {
        self.ttl = ttl
        self.staleWhileRevalidate = staleWhileRevalidate
    }
}

enum CacheResult<Value>: Sendable where Value: Sendable {
    case hit(Value)
    case stale(Value)
    case miss
}

final class CacheStore<Value: Codable & Sendable>: CacheIdentifying, CacheClearable, @unchecked Sendable {
    private struct CacheEntry: Codable, Sendable {
        let cachedAt: Date
        let value: Value
        let tags: [String]

        enum CodingKeys: String, CodingKey {
            case cachedAt
            case value
            case tags
        }

        init(cachedAt: Date, value: Value, tags: [String]) {
            self.cachedAt = cachedAt
            self.value = value
            self.tags = tags
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            cachedAt = try container.decode(Date.self, forKey: .cachedAt)
            value = try container.decode(Value.self, forKey: .value)
            tags = (try? container.decode([String].self, forKey: .tags)) ?? []
        }
    }

    private let namespace: String
    private let fileManager: FileManager
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()
    private let lock = NSLock()
    private var memory: [String: CacheEntry] = [:]
    private var tagIndex: [String: Set<String>] = [:]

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
        guard let entry = memory[key] else {
            lock.unlock()
            return .miss
        }
        let age = Date().timeIntervalSince(entry.cachedAt)
        if age <= policy.ttl {
            lock.unlock()
            return .hit(entry.value)
        }
        if let staleTTL = policy.staleWhileRevalidate, age <= staleTTL {
            lock.unlock()
            return .stale(entry.value)
        }
        removeEntry(forKey: key, entry: entry, saveAfter: false)
        let snapshot = memory
        lock.unlock()
        saveToDisk(snapshot)
        return .miss
    }

    func peek(_ key: String) -> Value? {
        lock.lock()
        defer { lock.unlock() }
        return memory[key]?.value
    }

    func set(_ value: Value, for key: String) {
        set(value, for: key, tags: [])
    }

    func set(_ value: Value, for key: String, tags: [String]) {
        lock.lock()
        if let existing = memory[key] {
            removeEntry(forKey: key, entry: existing, saveAfter: false)
        }
        let entry = CacheEntry(cachedAt: Date(), value: value, tags: tags)
        memory[key] = entry
        for tag in tags {
            tagIndex[tag, default: []].insert(key)
        }
        let snapshot = memory
        lock.unlock()
        saveToDisk(snapshot)
    }

    func invalidate(_ key: String) {
        lock.lock()
        if let entry = memory[key] {
            removeEntry(forKey: key, entry: entry, saveAfter: false)
        }
        let snapshot = memory
        lock.unlock()
        saveToDisk(snapshot)
    }

    func invalidate(tag: String) {
        lock.lock()
        let keys = tagIndex[tag] ?? []
        for key in keys {
            if let entry = memory[key] {
                removeEntry(forKey: key, entry: entry, saveAfter: false)
            } else {
                tagIndex[tag]?.remove(key)
            }
        }
        tagIndex.removeValue(forKey: tag)
        let snapshot = memory
        lock.unlock()
        saveToDisk(snapshot)
    }

    func clearAllCache() {
        lock.lock()
        memory.removeAll()
        tagIndex.removeAll()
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
        rebuildTagIndex()
    }

    private func saveToDisk(_ snapshot: [String: CacheEntry]? = nil) {
        guard let url = cacheURL else { return }
        do {
            let data = try encoder.encode(snapshot ?? snapshotCache())
            try data.write(to: url, options: .atomic)
        } catch {
            #if DEBUG
            print("⚠️ [CacheStore] Failed to save \(namespace): \(error.localizedDescription)")
            #endif
        }
    }

    private func snapshotCache() -> [String: CacheEntry] {
        lock.lock()
        let snapshot = memory
        lock.unlock()
        return snapshot
    }

    private func rebuildTagIndex() {
        tagIndex.removeAll()
        for (key, entry) in memory {
            for tag in entry.tags {
                tagIndex[tag, default: []].insert(key)
            }
        }
    }

    private func removeEntry(forKey key: String, entry: CacheEntry, saveAfter: Bool = false) {
        memory.removeValue(forKey: key)
        for tag in entry.tags {
            tagIndex[tag]?.remove(key)
            if tagIndex[tag]?.isEmpty == true {
                tagIndex.removeValue(forKey: tag)
            }
        }
        if saveAfter {
            saveToDisk()
        }
    }
}
