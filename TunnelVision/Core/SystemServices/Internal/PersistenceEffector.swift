import Foundation

/// Responsibile for persisting the FocusState to shared storage.
/// This allows the Shield Extension to access the current focus context.
public final class PersistenceEffector {
    private let fileURL: URL?
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()
    
    public init(appGroupId: String = "group.com.davidpukha.TunnelVision") {
        self.fileURL = FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: appGroupId)?
            .appendingPathComponent("focus_state.json")
    }
    
    public func save(state: FocusState) {
        guard let url = fileURL else { return }
        
        do {
            let data = try encoder.encode(state)
            try data.write(to: url, options: .atomic)
            #if DEBUG
            print("💾 [PersistenceEffector] Saved state: \(state)")
            #endif
        } catch {
            #if DEBUG
            print("❌ [PersistenceEffector] Failed to save state: \(error)")
            #endif
        }
    }
    
    public func load() -> FocusState? {
        guard let url = fileURL, FileManager.default.fileExists(atPath: url.path) else {
            return nil
        }
        
        do {
            let data = try Data(contentsOf: url)
            return try decoder.decode(FocusState.self, from: data)
        } catch {
            #if DEBUG
            print("❌ [PersistenceEffector] Failed to load state: \(error)")
            #endif
            return nil
        }
    }
}
