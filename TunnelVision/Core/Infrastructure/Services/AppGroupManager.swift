import Foundation

/// Central manager for App Group shared storage (UserDefaults).
/// Facilitates cross-process communication between the main app and extensions.
/// Keeps `synchronize()`: the monitor extension reads the schedules stored here right after a write.
public final class AppGroupManager {
    
    public static let appGroupId = "group.com.davidpukha.TunnelVision"
    
    private let groupIdentifier = "group.com.davidpukha.TunnelVision"
    
    private let defaults: UserDefaults?
    
    public init() {
        defaults = UserDefaults(suiteName: Self.appGroupId)
        #if DEBUG
        if defaults == nil {
            print("⚠️ [AppGroupManager] Failed to access App Group UserDefaults")
        }
        #endif
    }
    
    // MARK: - Generic Accessors
    
    public func set<T: Encodable>(_ value: T, forKey key: String) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        defaults?.set(data, forKey: key)
        defaults?.synchronize()
    }
    
    public func get<T: Decodable>(forKey key: String) -> T? {
        guard let data = defaults?.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }
    
    public func setRaw(_ value: Any?, forKey key: String) {
        defaults?.set(value, forKey: key)
        defaults?.synchronize()
    }
    
    public func getRaw(forKey key: String) -> Any? {
        defaults?.object(forKey: key)
    }
    
    public func remove(forKey key: String) {
        defaults?.removeObject(forKey: key)
        defaults?.synchronize()
    }
    
    public func bool(forKey key: String) -> Bool {
        defaults?.bool(forKey: key) ?? false
    }
    
    public func string(forKey key: String) -> String? {
        defaults?.string(forKey: key)
    }
}
