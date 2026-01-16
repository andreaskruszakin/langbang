import Foundation

// MARK: - Habits Disk Cache
/// Persists habit data to disk for instant loading on app launch.
/// Uses a simple JSON file in the app's caches directory.
final class HabitsCache: CacheIdentifying, CacheClearable {
    static let shared = HabitsCache()
    
    private let fileManager = FileManager.default
    private let cacheFileName = "habits_cache.json"
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()
    
    /// Maximum age of cache before considered stale (24 hours)
    private let maxAge: TimeInterval = 86400
    
    private var cacheURL: URL? {
        fileManager.urls(for: .cachesDirectory, in: .userDomainMask).first?
            .appendingPathComponent(cacheFileName)
    }
    
    private init() {
        encoder.dateEncodingStrategy = .iso8601
        decoder.dateDecodingStrategy = .iso8601
        CacheRegistry.shared.register(self)
    }

    var cacheIdentifier: String { "habits-day-bundle" }
    
    // MARK: - Cache Entry
    struct CacheEntry: Codable {
        let userId: String
        let dayKey: String
        let savedAt: Date
        let bundle: CachedBundle
        let progress: [CachedProgress]
    }
    
    struct CachedBundle: Codable {
        let dateKey: String
        let now: [CachedHabit]
        let upcoming: [CachedHabit]
        let completed: [CachedHabit]
        let skipped: [CachedHabit]? // optional for backward compatibility
        let windowStats: [String: Double]
    }
    
    struct CachedHabit: Codable {
        let id: UUID
        let visionGroupId: UUID?
        let name: String
        let emoji: String
        let type: String // "schedule", "timer", "track"
        let startAt: Date?
        let endAt: Date?
        let progressType: String // "time" or "reps"
        let progressTotal: Double
        let progressRemaining: Double
        let progressDone: Int
        let completed: Bool
        let skipped: Bool? // optional for backward compatibility
        let hasBeenStarted: Bool? // optional for backward compatibility
        let recurrenceDays: [Int]? // optional for backward compatibility
        // Friends omitted for simplicity - will be empty on cache restore
    }
    
    struct CachedProgress: Codable {
        let dayKey: String
        let total: Int
        let completed: Int
    }
    
    // MARK: - Public API
    
    /// Save habits for a specific day to disk cache.
    func save(userId: String, dayKey: String, bundle: HabitDayBundle, progress: [DayProgress]) {
        guard let url = cacheURL else { return }
        
        let cachedBundle = CachedBundle(
            dateKey: bundle.dateKey,
            now: bundle.now.map { toCached($0) },
            upcoming: bundle.upcoming.map { toCached($0) },
            completed: bundle.completed.map { toCached($0) },
            skipped: bundle.skipped.map { toCached($0) },
            windowStats: bundle.windowStats
        )
        
        let cachedProgress = progress.map { CachedProgress(dayKey: $0.dayKey, total: $0.total, completed: $0.completed) }
        
        let entry = CacheEntry(
            userId: userId,
            dayKey: dayKey,
            savedAt: Date(),
            bundle: cachedBundle,
            progress: cachedProgress
        )
        
        // Load existing entries and update/add this one
        var entries = loadAllEntries()
        entries.removeAll { $0.userId == userId && $0.dayKey == dayKey }
        entries.append(entry)
        
        // Keep only recent entries (last 7 days worth)
        let cutoff = Date().addingTimeInterval(-7 * 86400)
        entries = entries.filter { $0.savedAt > cutoff }
        
        do {
            let data = try encoder.encode(entries)
            try data.write(to: url, options: .atomic)
        } catch {
            #if DEBUG
            print("⚠️ [HabitsCache] Failed to save: \(error.localizedDescription)")
            #endif
        }
    }
    
    /// Load cached habits for a specific day. Returns nil if not found or stale.
    func load(userId: String, dayKey: String) -> (bundle: HabitDayBundle, progress: [DayProgress])? {
        let entries = loadAllEntries()
        
        guard let entry = entries.first(where: { $0.userId == userId && $0.dayKey == dayKey }) else {
            return nil
        }
        
        // Check if cache is too old
        guard Date().timeIntervalSince(entry.savedAt) < maxAge else {
            return nil
        }
        
        let bundle = HabitDayBundle(
            dateKey: entry.bundle.dateKey,
            now: entry.bundle.now.map { fromCached($0) },
            upcoming: entry.bundle.upcoming.map { fromCached($0) },
            completed: entry.bundle.completed.map { fromCached($0) },
            skipped: (entry.bundle.skipped ?? []).map { fromCached($0) },
            windowStats: entry.bundle.windowStats
        )
        
        let progress = entry.progress.map { DayProgress(dayKey: $0.dayKey, total: $0.total, completed: $0.completed) }
        
        return (bundle, progress)
    }
    
    /// Clear all cached data for a user.
    func clear(userId: String) {
        guard let url = cacheURL else { return }
        var entries = loadAllEntries()
        entries.removeAll { $0.userId == userId }
        
        do {
            let data = try encoder.encode(entries)
            try data.write(to: url, options: .atomic)
        } catch {
            #if DEBUG
            print("⚠️ [HabitsCache] Failed to clear: \(error.localizedDescription)")
            #endif
        }
    }

    /// Clears all cached habit bundles for all users.
    func clearAllCache() {
        guard let url = cacheURL else { return }
        try? fileManager.removeItem(at: url)
    }
    
    /// Invalidate cached data for a specific day.
    func invalidate(userId: String, dayKey: String) {
        guard let url = cacheURL else { return }
        var entries = loadAllEntries()
        entries.removeAll { $0.userId == userId && $0.dayKey == dayKey }
        
        do {
            let data = try encoder.encode(entries)
            try data.write(to: url, options: .atomic)
            #if DEBUG
            print("🗑️ [HabitsCache] Invalidated cache for \(dayKey)")
            #endif
        } catch {
            #if DEBUG
            print("⚠️ [HabitsCache] Failed to invalidate: \(error.localizedDescription)")
            #endif
        }
    }
    
    /// Remove a habit from all cached entries (memory + disk).
    func pruneHabit(userId: String, habitId: UUID) {
        guard let url = cacheURL else { return }
        var entries = loadAllEntries()
        entries = entries.map { entry in
            let pruned = CachedBundle(
                dateKey: entry.bundle.dateKey,
                now: entry.bundle.now.filter { $0.id != habitId },
                upcoming: entry.bundle.upcoming.filter { $0.id != habitId },
                completed: entry.bundle.completed.filter { $0.id != habitId },
                skipped: entry.bundle.skipped?.filter { $0.id != habitId },
                windowStats: entry.bundle.windowStats
            )
            return CacheEntry(userId: entry.userId, dayKey: entry.dayKey, savedAt: entry.savedAt, bundle: pruned, progress: entry.progress)
        }
        do {
            let data = try encoder.encode(entries)
            try data.write(to: url, options: .atomic)
        } catch {
            #if DEBUG
            print("⚠️ [HabitsCache] Failed to prune habit \(habitId): \(error.localizedDescription)")
            #endif
        }
    }
    
    // MARK: - Private Helpers
    
    private func loadAllEntries() -> [CacheEntry] {
        guard let url = cacheURL,
              fileManager.fileExists(atPath: url.path),
              let data = try? Data(contentsOf: url),
              let entries = try? decoder.decode([CacheEntry].self, from: data) else {
            return []
        }
        return entries
    }
    
    private func toCached(_ habit: HabitInstance) -> CachedHabit {
        let (progressType, total, remaining, done): (String, Double, Double, Int) = {
            switch habit.progress {
            case .time(let t, let r): return ("time", t, r, 0)
            case .reps(let d, let tot): return ("reps", Double(tot), 0, d)
            }
        }()
        
        return CachedHabit(
            id: habit.id,
            visionGroupId: habit.visionGroupId,
            name: habit.name,
            emoji: habit.emoji,
            type: habit.type.rawValue,
            startAt: habit.startAt,
            endAt: habit.endAt,
            progressType: progressType,
            progressTotal: total,
            progressRemaining: remaining,
            progressDone: done,
            completed: habit.completed,
            skipped: habit.skipped,
            hasBeenStarted: habit.hasBeenStarted,
            recurrenceDays: Array(habit.recurrenceDays).sorted()
        )
    }
    
    private func fromCached(_ cached: CachedHabit) -> HabitInstance {
        let progress: HabitProgress = {
            if cached.progressType == "time" {
                return .time(total: cached.progressTotal, remaining: cached.progressRemaining)
            } else {
                return .reps(done: cached.progressDone, total: Int(cached.progressTotal))
            }
        }()
        
        let type: HabitType = HabitType(rawValue: cached.type) ?? .schedule
        
        let instance = HabitInstance(
            id: cached.id,
            visionGroupId: cached.visionGroupId,
            name: cached.name,
            emoji: cached.emoji,
            type: type,
            startAt: cached.startAt,
            endAt: cached.endAt,
            progress: progress,
            completed: cached.completed,
            skipped: cached.skipped ?? false,
            friends: [], // Friends not cached
            hasBeenStarted: cached.hasBeenStarted ?? false,
            recurrenceDays: Set(cached.recurrenceDays ?? [])
        )
        return instance
    }
}
