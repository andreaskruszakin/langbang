import Foundation

/// Centralized cache configuration for the app.
/// Defines TTL and stale-while-revalidate policies for different data types.
enum CacheConfiguration {
    
    // MARK: - Habit Data (frequently changing)
    
    /// Cache policy for habit day data (today's habits, progress).
    /// - TTL: 5 minutes (fresh data used without revalidation)
    /// - Stale: 24 hours (stale data returned immediately, refreshed in background)
    static let habitDay = CachePolicy(
        ttl: 300,                    // 5 minutes fresh
        staleWhileRevalidate: 86400  // 24 hours stale
    )
    
    /// Cache policy for habit list (all user habits).
    /// - TTL: 5 minutes
    /// - Stale: 24 hours
    static let habitList = CachePolicy(
        ttl: 300,                    // 5 minutes fresh
        staleWhileRevalidate: 86400  // 24 hours stale
    )
    
    /// Cache policy for individual habit details.
    /// - TTL: 5 minutes
    /// - Stale: 24 hours
    static let habitDetail = CachePolicy(
        ttl: 300,                    // 5 minutes fresh
        staleWhileRevalidate: 86400  // 24 hours stale
    )
    
    // MARK: - Profile Data (infrequently changing)
    
    /// Cache policy for user profile data.
    /// - TTL: 10 minutes
    /// - Stale: 24 hours
    static let profile = CachePolicy(
        ttl: 600,                    // 10 minutes fresh
        staleWhileRevalidate: 86400  // 24 hours stale
    )
    
    // MARK: - Static Data (rarely changing)
    
    /// Cache policy for recurrence/schedule metadata.
    /// - TTL: 30 minutes
    /// - Stale: 7 days
    static let recurrence = CachePolicy(
        ttl: 1800,                    // 30 minutes fresh
        staleWhileRevalidate: 604800  // 7 days stale
    )
}
