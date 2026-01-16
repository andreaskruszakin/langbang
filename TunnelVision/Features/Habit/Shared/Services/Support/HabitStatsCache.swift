import Foundation

/// Caches habit stats (momentum & completions) for instant display.
/// Uses in-memory cache with disk persistence for app restarts.
final class HabitStatsCache: CacheIdentifying, CacheClearable {
    static let shared = HabitStatsCache()
    
    private let fileManager = FileManager.default
    private let cacheFileName = "habit_stats_cache.json"
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()
    
    /// Maximum age of cache before considered stale (1 hour)
    private let maxAge: TimeInterval = 3600
    
    /// In-memory cache for fast access
    private var memoryCache: [UUID: CachedStats] = [:]
    private let lock = NSLock()
    
    private var cacheURL: URL? {
        fileManager.urls(for: .cachesDirectory, in: .userDomainMask).first?
            .appendingPathComponent(cacheFileName)
    }
    
    private init() {
        encoder.dateEncodingStrategy = .iso8601
        decoder.dateDecodingStrategy = .iso8601
        loadFromDisk()
        CacheRegistry.shared.register(self)
    }

    var cacheIdentifier: String { "habit-stats" }
    
    // MARK: - Cache Entry
    struct CachedStats: Codable {
        let habitId: UUID
        let momentum: Int
        let completions: Int
        let savedAt: Date
    }
    
    // MARK: - Public API
    
    /// Save stats for a habit to cache.
    func save(habitId: UUID, momentum: Int, completions: Int) {
        let stats = CachedStats(
            habitId: habitId,
            momentum: momentum,
            completions: completions,
            savedAt: Date()
        )
        
        lock.lock()
        memoryCache[habitId] = stats
        lock.unlock()
        
        saveToDisk()
        
        #if DEBUG
        print("💾 [HabitStatsCache] Cached stats for \(habitId.uuidString.prefix(8)): momentum=\(momentum), completions=\(completions)")
        #endif
    }
    
    /// Load cached stats for a habit. Returns nil if not found or stale.
    func load(habitId: UUID) -> (momentum: Int, completions: Int)? {
        lock.lock()
        defer { lock.unlock() }
        
        guard let cached = memoryCache[habitId] else {
            return nil
        }
        
        // Check if cache is too old
        guard Date().timeIntervalSince(cached.savedAt) < maxAge else {
            memoryCache.removeValue(forKey: habitId)
            #if DEBUG
            print("⏰ [HabitStatsCache] Cache expired for \(habitId.uuidString.prefix(8))")
            #endif
            return nil
        }
        
        #if DEBUG
        print("✅ [HabitStatsCache] Cache hit for \(habitId.uuidString.prefix(8)): momentum=\(cached.momentum), completions=\(cached.completions)")
        #endif
        
        return (cached.momentum, cached.completions)
    }
    
    /// Invalidate cache for a specific habit (call after completion/update).
    func invalidate(habitId: UUID) {
        lock.lock()
        memoryCache.removeValue(forKey: habitId)
        lock.unlock()
        
        saveToDisk()
        
        #if DEBUG
        print("🗑️ [HabitStatsCache] Invalidated stats for \(habitId.uuidString.prefix(8))")
        #endif
    }
    
    /// Clear all cached stats.
    func clearAll() {
        lock.lock()
        memoryCache.removeAll()
        lock.unlock()
        
        if let url = cacheURL {
            try? fileManager.removeItem(at: url)
        }
        
        #if DEBUG
        print("🗑️ [HabitStatsCache] Cleared all cached stats")
        #endif
    }

    func clearAllCache() {
        clearAll()
    }
    
    // MARK: - Private Helpers
    
    private func loadFromDisk() {
        guard let url = cacheURL,
              fileManager.fileExists(atPath: url.path),
              let data = try? Data(contentsOf: url),
              let entries = try? decoder.decode([CachedStats].self, from: data) else {
            return
        }
        
        lock.lock()
        // Filter out stale entries and load into memory
        let now = Date()
        for entry in entries where now.timeIntervalSince(entry.savedAt) < maxAge {
            memoryCache[entry.habitId] = entry
        }
        lock.unlock()
        
        #if DEBUG
        print("📦 [HabitStatsCache] Loaded \(memoryCache.count) cached stats from disk")
        #endif
    }
    
    private func saveToDisk() {
        guard let url = cacheURL else { return }
        
        lock.lock()
        let entries = Array(memoryCache.values)
        lock.unlock()
        
        do {
            let data = try encoder.encode(entries)
            try data.write(to: url, options: .atomic)
        } catch {
            #if DEBUG
            print("⚠️ [HabitStatsCache] Failed to save to disk: \(error.localizedDescription)")
            #endif
        }
    }
}
