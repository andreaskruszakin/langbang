import Foundation

public final actor SyncTracker {
    
    private var activeSyncs: Set<String> = []
    private var lastSyncTimes: [String: Date] = [:]
    private let defaultTTL: TimeInterval = 60
    
    public init() {}
    
    public func startSync(key: String, force: Bool = false) -> Bool {
        if activeSyncs.contains(key) { return false }
        if !force, let lastSync = lastSyncTimes[key], Date.now.timeIntervalSince(lastSync) < defaultTTL {
            return false
        }
        activeSyncs.insert(key)
        return true
    }
    
    public func endSync(key: String, success: Bool = true) {
        activeSyncs.remove(key)
        if success { lastSyncTimes[key] = Date.now }
    }

    public func hasSuccessfulSync(key: String) -> Bool {
        lastSyncTimes[key] != nil
    }
    
    public func reset() {
        activeSyncs.removeAll()
        lastSyncTimes.removeAll()
    }
}
