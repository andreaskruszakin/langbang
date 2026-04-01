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

final actor CacheStore<Value: Codable & Sendable>: CacheIdentifying, CacheClearable {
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
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()
    private var memory: [String: CacheEntry] = [:]
    private var tagIndex: [String: Set<String>] = [:]
    
    /// Gatekeeper task to ensure disk data is loaded before any access.
    /// Marked nonisolated(unsafe) because it's only assigned once during init
    /// and only read through actor-isolated methods after that.
    private nonisolated(unsafe) var initializationTask: Task<Void, Never>?

    init(namespace: String, registry: CacheRegistry) {
        self.namespace = namespace
        encoder.dateEncodingStrategy = .iso8601
        decoder.dateDecodingStrategy = .iso8601
        
        registry.register(self)
        
        // Initialize task to load disk cache in background
        // This pattern is safe because:
        // 1. Task is assigned once during init
        // 2. All access to memory/tagIndex is through ensureInitialized()
        // 3. ensureInitialized() awaits the task before any access
        initializationTask = Task { @MainActor [namespace] in
            let memory = (try? await Self.loadFromDisk(namespace: namespace)) ?? [:]
            await self.finishInitialization(memory: memory)
        }
    }
    
    private func finishInitialization(memory: [String: CacheEntry]) {
        self.memory = memory
        self.rebuildTagIndex()
    }
    
    private func ensureInitialized() async {
        _ = await initializationTask?.value
    }
    
    // Non-isolated property for protocol conformance
    nonisolated var cacheIdentifier: String { namespace }

    // MARK: - CacheClearable
    
    nonisolated func clearAllCache() {
        Task {
            await self.performClearAllCache()
        }
    }
    
    private func performClearAllCache() async {
        await ensureInitialized()
        memory.removeAll()
        tagIndex.removeAll()
        if let url = calculateCacheURL() {
            try? FileManager.default.removeItem(at: url)
        }
    }

    func get(_ key: String, policy: CachePolicy) async -> CacheResult<Value> {
        await ensureInitialized()
        
        guard let entry = memory[key] else {
            return .miss
        }
        let age = Date.now.timeIntervalSince(entry.cachedAt)
        
        if age <= policy.ttl {
            return .hit(entry.value)
        }
        
        if let staleTTL = policy.staleWhileRevalidate, age <= staleTTL {
            return .stale(entry.value)
        }
        
        removeEntry(forKey: key, entry: entry, saveAfter: false)
        scheduleSave()
        return .miss
    }

    func peek(_ key: String) async -> Value? {
        await ensureInitialized()
        return memory[key]?.value
    }

    func set(_ value: Value, for key: String) async {
        await set(value, for: key, tags: [])
    }

    func set(_ value: Value, for key: String, tags: [String]) async {
        await ensureInitialized()
        
        if let existing = memory[key] {
            removeEntry(forKey: key, entry: existing, saveAfter: false)
        }
        let entry = CacheEntry(cachedAt: Date.now, value: value, tags: tags)
        memory[key] = entry
        for tag in tags {
            tagIndex[tag, default: []].insert(key)
        }
        scheduleSave()
    }

    func invalidate(_ key: String) async {
        await ensureInitialized()
        
        if let entry = memory[key] {
            removeEntry(forKey: key, entry: entry, saveAfter: false)
        }
        scheduleSave()
    }

    func invalidate(tag: String) async {
        await ensureInitialized()
        
        let keys = tagIndex[tag] ?? []
        for key in keys {
            if let entry = memory[key] {
                removeEntry(forKey: key, entry: entry, saveAfter: false)
            } else {
                tagIndex[tag]?.remove(key)
            }
        }
        tagIndex.removeValue(forKey: tag)
        scheduleSave()
    }

    func allKeys() async -> [String] {
        await ensureInitialized()
        return Array(memory.keys)
    }

    // MARK: - Private

    private nonisolated func calculateCacheURL() -> URL? {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?
            .appendingPathComponent("\(namespace).json")
    }

    private static func loadFromDisk(namespace: String) async throws -> [String: CacheEntry] {
        let url = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?
            .appendingPathComponent("\(namespace).json")
            
        guard let url = url,
              FileManager.default.fileExists(atPath: url.path) else {
            return [:]
        }
        
        let data = try Data(contentsOf: url)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode([String: CacheEntry].self, from: data)
    }

    private func scheduleSave() {
        let snapshot = memory
        let url = calculateCacheURL()
        Task.detached(priority: .background) { [encoder, url] in
            guard let url = url else { return }
            do {
                let data = try encoder.encode(snapshot)
                try data.write(to: url, options: .atomic)
            } catch {
                #if DEBUG
                print("⚠️ [CacheStore] Failed to save snapshot: \(error.localizedDescription)")
                #endif
            }
        }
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
            scheduleSave()
        }
    }
}
