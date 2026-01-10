import Foundation
import SwiftUI

/// Centralized data cache for TunnelVision app
/// Provides intelligent caching with expiration and memory management
class DataCache: ObservableObject {
    static let shared = DataCache()
    
    // MARK: - Cache Configuration
    private let defaultCacheTimeout: TimeInterval = 300 // 5 minutes
    private let maxCacheSize = 100 // Maximum number of cached items per type
    
    // MARK: - Cache Storage
    private var postsCache: [String: CachedData<[SupabaseManager.PostModel]>] = [:]
    private var visionsCache: [String: CachedData<[VisionModel]>] = [:]
    private var profileCache: [String: CachedData<UserProfile>] = [:]
    
    // MARK: - Cache Keys
    private enum CacheKey {
        static let friendsPosts = "friends_posts"
        static let userVisions = "user_visions"
        static func userProfile(_ userId: String) -> String { "user_profile_\(userId)" }
        static func todaysPosts(_ visionId: String) -> String { "todays_posts_\(visionId)" }
    }
    
    private init() {
        // Set up memory warning observer to clear cache when needed
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleMemoryWarning),
            name: UIApplication.didReceiveMemoryWarningNotification,
            object: nil
        )
    }
    
    // MARK: - Generic Cache Methods
    private struct CachedData<T> {
        let data: T
        let timestamp: Date
        let timeout: TimeInterval
        
        var isExpired: Bool {
            Date().timeIntervalSince(timestamp) > timeout
        }
    }
    
    // MARK: - Posts Cache
    func getCachedFriendsPosts() -> [SupabaseManager.PostModel]? {
        return getCachedData(from: postsCache, key: CacheKey.friendsPosts)
    }
    
    func cacheFriendsPosts(_ posts: [SupabaseManager.PostModel]) {
        setCachedData(posts, in: &postsCache, key: CacheKey.friendsPosts)
    }
    
    func getCachedTodaysPosts(for visionId: String) -> [SupabaseManager.PostModel]? {
        return getCachedData(from: postsCache, key: CacheKey.todaysPosts(visionId))
    }
    
    func cacheTodaysPosts(_ posts: [SupabaseManager.PostModel], for visionId: String) {
        setCachedData(posts, in: &postsCache, key: CacheKey.todaysPosts(visionId))
    }
    
    // MARK: - Visions Cache
    func getCachedUserVisions() -> [VisionModel]? {
        return getCachedData(from: visionsCache, key: CacheKey.userVisions)
    }
    
    func cacheUserVisions(_ visions: [VisionModel]) {
        setCachedData(visions, in: &visionsCache, key: CacheKey.userVisions)
    }
    
    // MARK: - Profile Cache
    func getCachedUserProfile(for userId: String) -> UserProfile? {
        return getCachedData(from: profileCache, key: CacheKey.userProfile(userId))
    }
    
    func cacheUserProfile(_ profile: UserProfile, for userId: String) {
        setCachedData(profile, in: &profileCache, key: CacheKey.userProfile(userId))
    }
    
    // MARK: - Generic Cache Operations
    private func getCachedData<T>(from cache: [String: CachedData<T>], key: String) -> T? {
        guard let cachedData = cache[key], !cachedData.isExpired else {
            return nil
        }
        return cachedData.data
    }
    
    private func setCachedData<T>(_ data: T, in cache: inout [String: CachedData<T>], key: String, timeout: TimeInterval? = nil) {
        let cacheTimeout = timeout ?? defaultCacheTimeout
        let cachedData = CachedData(data: data, timestamp: Date(), timeout: cacheTimeout)
        cache[key] = cachedData
        
        // Clean up old entries if cache is getting too large
        if cache.count > maxCacheSize {
            cleanupCache(&cache)
        }
    }
    
    private func cleanupCache<T>(_ cache: inout [String: CachedData<T>]) {
        // Remove expired entries first
        cache = cache.filter { !$0.value.isExpired }
        
        // If still too large, remove oldest entries
        if cache.count > maxCacheSize {
            let sortedEntries = cache.sorted { $0.value.timestamp < $1.value.timestamp }
            let entriesToKeep = sortedEntries.suffix(maxCacheSize / 2)
            
            // Create new dictionary from the entries to keep
            var newCache: [String: CachedData<T>] = [:]
            for (key, value) in entriesToKeep {
                newCache[key] = value
            }
            cache = newCache
        }
    }
    
    // MARK: - Cache Management
    func clearAllCache() {
        postsCache.removeAll()
        visionsCache.removeAll()
        profileCache.removeAll()
        print("🗑️ DataCache: All cache cleared")
    }
    
    func clearExpiredCache() {
        postsCache = postsCache.filter { !$0.value.isExpired }
        visionsCache = visionsCache.filter { !$0.value.isExpired }
        profileCache = profileCache.filter { !$0.value.isExpired }
        print("🗑️ DataCache: Expired cache entries cleared")
    }
    
    func invalidateCache(for key: String) {
        postsCache.removeValue(forKey: key)
        visionsCache.removeValue(forKey: key)
        profileCache.removeValue(forKey: key)
        print("🗑️ DataCache: Cache invalidated for key: \(key)")
    }
    
    @objc private func handleMemoryWarning() {
        print("⚠️ DataCache: Memory warning received, clearing cache")
        clearAllCache()
    }
    
    // MARK: - Cache Statistics
    func getCacheStats() -> (postsCount: Int, visionsCount: Int, profilesCount: Int) {
        return (
            postsCount: postsCache.count,
            visionsCount: visionsCache.count,
            profilesCount: profileCache.count
        )
    }
}

// MARK: - Cache-Aware Data Loading Extensions
extension DataCache {
    /// Load friends' posts with intelligent caching
    // func loadFriendsPosts(
    //     supabaseManager: SupabaseManager,
    //     forceRefresh: Bool = false,
    //     completion: @escaping ([SupabaseManager.PostModel]?, Error?) -> Void
    // ) {
    //     // Check cache first
    //     if !forceRefresh, let cachedPosts = getCachedFriendsPosts() {
    //         print("📦 DataCache: Using cached friends' posts (\(cachedPosts.count) items)")
    //         completion(cachedPosts, nil)
    //         return
    //     }
        
    //     // Fetch from API
    //     print("🌐 DataCache: Fetching friends' posts from API")
    //     supabaseManager.fetchFriendsPosts { [weak self] (posts: [SupabaseManager.PostModel]?, errorString: String?) in
    //         if let posts = posts {
    //             self?.cacheFriendsPosts(posts)
    //             print("💾 DataCache: Cached \(posts.count) friends' posts")
    //         }
            
    //         // Convert string error to Error if needed
    //         let error: Error? = errorString.map { NSError(domain: "SupabaseError", code: 0, userInfo: [NSLocalizedDescriptionKey: $0]) }
    //         completion(posts, error)
    //     }
    // }
    
    /// Load user visions with intelligent caching
    func loadUserVisions(
        forceRefresh: Bool = false,
        completion: @escaping ([VisionModel]?, Error?) -> Void
    ) {
        // Check cache first
        if !forceRefresh, let cachedVisions = getCachedUserVisions() {
            print("📦 DataCache: Using cached user visions (\(cachedVisions.count) items)")
            completion(cachedVisions, nil)
            return
        }
        
        // Fetch from API
        print("🌐 DataCache: Fetching user visions from API")
        Task {
            do {
                let rows = try await SupabaseManager.shared.habitsService.listHabits()
                let visions: [VisionModel] = rows.map { r in
                    VisionModel(
                        id: r.id,
                        user_id: r.user_id,
                        created_at: nil, 
                        identity: r.title ?? "",
                        action: r.title ?? "",
                        days: nil,
                        reminder_on: false,
                        reminder_at: nil,
                        title: r.title,
                        emoji: r.emoji,
                        goal_value: nil,
                        goal_unit: nil,
                        frequency_type: nil
//                        id: r.id,
//                        user_id: r.user_id,
//                        created_at: r.created_at,
//                        identity: r.identity,
//                        action: r.action,
//                        days: r.days,
//                        reminder_on: r.reminder_on,
//                        reminder_at: r.reminder_at,
//                        title: r.title,
//                        emoji: r.emoji,
//                        goal_value: r.goal_value,
//                        goal_unit: r.goal_unit,
//                        frequency_type: r.frequency_type
                    )
                }
                await MainActor.run {
                    self.cacheUserVisions(visions)
                    print("💾 DataCache: Cached \(visions.count) user visions")
                    completion(visions, nil)
                }
            } catch {
                await MainActor.run { completion(nil, error) }
            }
        }
    }
} 
