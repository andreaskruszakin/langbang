import Foundation

/// Thread-safe coordinator that prevents redundant network syncs.
/// It tracks 'in-flight' requests to coalesce them and 'last-sync' times to enforce TTL.
public final actor SyncTracker {
    public static let shared = SyncTracker()
    
    private var inFlightRequests: Set<String> = []
    private var lastSyncTimes: [String: Date] = [:]
    
    /// The minimum time between background refreshes for a specific key.
    private let defaultTTL: TimeInterval = 60 // 1 minute
    
    private init() {}
    
    /// Returns true if a sync should proceed based on TTL and in-flight status.
    /// If it proceeds, it marks the key as 'in-flight'.
    public func startSync(key: String, force: Bool = false) -> Bool {
        if inFlightRequests.contains(key) { return false }
        
        if !force, let lastSync = lastSyncTimes[key] {
            if Date().timeIntervalSince(lastSync) < defaultTTL {
                return false
            }
        }
        
        inFlightRequests.insert(key)
        return true
    }
    
    /// Marks a sync as complete and records the timestamp.
    public func endSync(key: String, success: Bool = true) {
        inFlightRequests.remove(key)
        if success {
            lastSyncTimes[key] = Date()
        }
    }
    
    /// Clears all tracking state. Should be called on logout.
    public func reset() {
        inFlightRequests.removeAll()
        lastSyncTimes.removeAll()
    }
}
