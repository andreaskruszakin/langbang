import Foundation

public final actor SyncTracker {
    public static let shared = SyncTracker()
    
    private var inFlightRequests: Set<String> = []
    private var lastSyncTimes: [String: Date] = [:]
    private let defaultTTL: TimeInterval = 60
    
    private init() {}
    
    public func startSync(key: String, force: Bool = false) -> Bool {
        if inFlightRequests.contains(key) { return false }
        if !force, let lastSync = lastSyncTimes[key], Date().timeIntervalSince(lastSync) < defaultTTL {
            return false
        }
        inFlightRequests.insert(key)
        return true
    }
    
    public func endSync(key: String, success: Bool = true) {
        inFlightRequests.remove(key)
        if success { lastSyncTimes[key] = Date() }
    }
    
    public func reset() {
        inFlightRequests.removeAll()
        lastSyncTimes.removeAll()
    }
}
