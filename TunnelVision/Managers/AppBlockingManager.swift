import Foundation
import FamilyControls
import ManagedSettings
import DeviceActivity

/// Manager for habit-level app blocking using FamilyControls (iOS 16+).
/// Blocks apps associated with a Habit when timer/schedule habits start.
@MainActor
final class AppBlockingManager: ObservableObject {
    static let shared = AppBlockingManager()
    
    @Published private(set) var authorizationStatus: AuthorizationStatus = .notDetermined
    @Published private(set) var isBlocking = false
    @Published var authorizationError: Error?
    
    /// Currently active blocking sessions keyed by habit ID
    private var activeSessions: [UUID: BlockingSession] = [:]
    private let store = ManagedSettingsStore()
    
    private init() {
        updateAuthorizationStatus()
    }
    
    // MARK: - Authorization
    
    /// Current authorization state
    enum AuthorizationStatus {
        case notDetermined
        case approved
        case denied
    }
    
    /// Checks and updates the current authorization status
    func updateAuthorizationStatus() {
        let status = AuthorizationCenter.shared.authorizationStatus
        switch status {
        case .notDetermined:
            authorizationStatus = .notDetermined
        case .approved:
            authorizationStatus = .approved
        case .denied:
            authorizationStatus = .denied
        @unknown default:
            authorizationStatus = .notDetermined
        }
    }
    
    /// Requests FamilyControls authorization. Returns true if granted.
    func requestAuthorization() async -> Bool {
        do {
            try await AuthorizationCenter.shared.requestAuthorization(for: .individual)
            updateAuthorizationStatus()
            return authorizationStatus == .approved
        } catch {
            authorizationError = error
            updateAuthorizationStatus()
            #if DEBUG
            print("🚫 [AppBlockingManager] Authorization failed: \(error)")
            #endif
            return false
        }
    }
    
    /// Returns true if authorization is granted
    var isAuthorized: Bool {
        authorizationStatus == .approved
    }
    
    // MARK: - Blocking Control (Habit-Level)
    
    /// Starts blocking apps for a habit. Call when a timer/schedule habit starts.
    /// - Parameters:
    ///   - habitId: The habit's UUID
    ///   - payloads: HabitBlockPayloads from the database
    ///   - duration: Optional duration for automatic stop (for timer habits)
    /// - Returns: True if blocking started successfully
    @discardableResult
    func startBlocking(
        habitId: UUID,
        payloads: [HabitBlockPayload],
        duration: TimeInterval? = nil
    ) async -> Bool {
        #if DEBUG
        print("🔒 [AppBlockingManager] startBlocking called for habit: \(habitId)")
        print("   📋 Payloads: \(payloads.count)")
        print("   ⏱️ Duration: \(duration.map { "\($0)s" } ?? "none")")
        print("   🔐 Auth status: \(authorizationStatus)")
        #endif
        
        // Extract token data from habit payloads
        let appTokenData = FamilyActivityEncoder.decodeAppTokens(from: payloads)
        let categoryTokenData = FamilyActivityEncoder.decodeCategoryTokens(from: payloads)
        
        #if DEBUG
        print("   📱 App token data: \(appTokenData.count) items")
        print("   📂 Category token data: \(categoryTokenData.count) items")
        #endif
        
        // Skip if no apps/categories to block
        guard !appTokenData.isEmpty || !categoryTokenData.isEmpty else {
            #if DEBUG
            print("⏭️ [AppBlockingManager] No token data extracted from payloads")
            for (i, p) in payloads.enumerated() {
                print("   Payload[\(i)]: type=\(p.itemType), identifiers=\(p.identifiers)")
            }
            #endif
            return true
        }
        
        // Ensure authorization
        if !isAuthorized {
            #if DEBUG
            print("🔑 [AppBlockingManager] Requesting authorization...")
            #endif
            let granted = await requestAuthorization()
            guard granted else {
                #if DEBUG
                print("🚫 [AppBlockingManager] Not authorized to block apps")
                #endif
                return false
            }
        }
        
        // Decode tokens
        let appTokens = decodeAppTokens(appTokenData)
        let categoryTokens = decodeCategoryTokens(categoryTokenData)
        
        #if DEBUG
        print("   ✅ Decoded app tokens: \(appTokens.count)")
        print("   ✅ Decoded category tokens: \(categoryTokens.count)")
        #endif
        
        let totalCount = appTokens.count + categoryTokens.count
        guard totalCount > 0 else {
            #if DEBUG
            print("⚠️ [AppBlockingManager] Failed to decode any tokens from data")
            print("   Raw app data sizes: \(appTokenData.map { $0.count })")
            print("   Raw category data sizes: \(categoryTokenData.map { $0.count })")
            #endif
            return true
        }
        
        // Apply blocking via ManagedSettingsStore
        #if DEBUG
        print("🛡️ [AppBlockingManager] Applying shield to ManagedSettingsStore...")
        #endif
        
        if !appTokens.isEmpty {
            store.shield.applications = appTokens
            #if DEBUG
            print("   ✅ Applied \(appTokens.count) app shields")
            #endif
        }
        if !categoryTokens.isEmpty {
            store.shield.applicationCategories = .specific(categoryTokens)
            #if DEBUG
            print("   ✅ Applied \(categoryTokens.count) category shields")
            #endif
        }
        
        let session = BlockingSession(
            habitId: habitId,
            startedAt: Date(),
            duration: duration,
            appTokens: appTokens,
            categoryTokens: categoryTokens
        )
        activeSessions[habitId] = session
        isBlocking = true
        
        #if DEBUG
        print("🔒 [AppBlockingManager] ✅ BLOCKING ACTIVE: \(appTokens.count) apps, \(categoryTokens.count) categories for habit \(habitId)")
        #endif
        
        // Schedule auto-stop if duration provided
        if let duration {
            scheduleAutoStop(habitId: habitId, after: duration)
            #if DEBUG
            print("   ⏰ Auto-stop scheduled in \(duration)s")
            #endif
        }
        
        return true
    }
    
    /// Stops blocking apps for a habit. Call when habit completes or stops.
    func stopBlocking(habitId: UUID) {
        guard activeSessions[habitId] != nil else {
            #if DEBUG
            print("⏭️ [AppBlockingManager] No active session for habit \(habitId)")
            #endif
            return
        }
        
        // Remove this habit's session
        activeSessions.removeValue(forKey: habitId)
        
        #if DEBUG
        print("🔓 [AppBlockingManager] Stopped blocking for habit \(habitId)")
        #endif
        
        // Only clear shields if no other sessions remain
        // Otherwise, re-apply the combined shields from remaining sessions
        if activeSessions.isEmpty {
            store.shield.applications = nil
            store.shield.applicationCategories = nil
            isBlocking = false
            #if DEBUG
            print("   🔓 All sessions ended, shields cleared")
            #endif
        } else {
            // Re-apply combined shields from remaining active sessions
            reapplyActiveShields()
            #if DEBUG
            print("   🔒 \(activeSessions.count) session(s) still active, shields reapplied")
            #endif
        }
    }
    
    /// Reapplies shields from all currently active sessions.
    private func reapplyActiveShields() {
        var combinedAppTokens = Set<ApplicationToken>()
        var combinedCategoryTokens = Set<ActivityCategoryToken>()
        
        for session in activeSessions.values {
            combinedAppTokens.formUnion(session.appTokens)
            combinedCategoryTokens.formUnion(session.categoryTokens)
        }
        
        if combinedAppTokens.isEmpty {
            store.shield.applications = nil
        } else {
            store.shield.applications = combinedAppTokens
        }
        
        if combinedCategoryTokens.isEmpty {
            store.shield.applicationCategories = nil
        } else {
            store.shield.applicationCategories = .specific(combinedCategoryTokens)
        }
    }
    
    /// Stops all active blocking sessions
    func stopAllBlocking() {
        store.shield.applications = nil
        store.shield.applicationCategories = nil
        activeSessions.removeAll()
        isBlocking = false
        
        // Clear shield context
        ShieldContextStore.shared.clearContext()
        
        #if DEBUG
        print("🔓 [AppBlockingManager] Stopped all blocking sessions")
        #endif
    }
    
    // MARK: - Session Info
    
    /// Returns true if blocking is active for a specific habit
    func isBlockingActive(for habitId: UUID) -> Bool {
        activeSessions[habitId] != nil
    }
    
    /// Returns the count of currently blocked apps
    var blockedAppCount: Int {
        activeSessions.values.reduce(0) { $0 + $1.appCount }
    }
    
    // MARK: - Private Helpers
    
    private struct BlockingSession {
        let habitId: UUID
        let startedAt: Date
        let duration: TimeInterval?
        let appTokens: Set<ApplicationToken>
        let categoryTokens: Set<ActivityCategoryToken>
        
        var appCount: Int { appTokens.count }
        var categoryCount: Int { categoryTokens.count }
    }
    
    private func decodeAppTokens(_ rawTokens: [Data]) -> Set<ApplicationToken> {
        var tokens = Set<ApplicationToken>()
        for data in rawTokens {
            if let token = try? JSONDecoder().decode(ApplicationToken.self, from: data) {
                tokens.insert(token)
            }
        }
        return tokens
    }
    
    private func decodeCategoryTokens(_ rawTokens: [Data]) -> Set<ActivityCategoryToken> {
        var tokens = Set<ActivityCategoryToken>()
        for data in rawTokens {
            if let token = try? JSONDecoder().decode(ActivityCategoryToken.self, from: data) {
                tokens.insert(token)
            }
        }
        return tokens
    }
    
    private func scheduleAutoStop(habitId: UUID, after duration: TimeInterval) {
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(duration))
            // Only stop if session is still active for this habit
            if activeSessions[habitId] != nil {
                stopBlocking(habitId: habitId)
            }
        }
    }
}
