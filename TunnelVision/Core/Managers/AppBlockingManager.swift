import Foundation
import FamilyControls
import ManagedSettings
import DeviceActivity
import Observation

/// Manager for habit-level app blocking using FamilyControls (iOS 16+).
/// Blocks apps associated with a Habit when timer/schedule habits start.
@MainActor
@Observable
public final class AppBlockingManager {
    public static let shared = AppBlockingManager()
    
    public private(set) var authorizationStatus: AuthorizationStatus = .notDetermined
    public private(set) var isBlocking = false
    public var authorizationError: Error?
    
    /// Currently active blocking sessions keyed by habit ID
    private var activeSessions: [UUID: BlockingSession] = [:]
    /// ✅ Use DEFAULT store (not named) - shields persist when app is killed
    /// Named stores don't persist shields across app death!
    private let store = ManagedSettingsStore()
    private var autoStopTasks: [UUID: Task<Void, Never>] = [:]
    
    /// Repository for shield context (injected via configure)
    private var shieldRepository: ShieldRepository?
    
    private init() {
        updateAuthorizationStatus()
    }
    
    /// Configures the manager with required dependencies after init
    public func configure(shieldRepository: ShieldRepository) {
        self.shieldRepository = shieldRepository
    }
    
    // MARK: - Authorization
    
    /// Current authorization state
    public enum AuthorizationStatus {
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

    private enum AppBlockingAuthorizationError: LocalizedError {
        case notAuthorized

        var errorDescription: String? {
            "Screen Time permission is required to block apps."
        }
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
        cancelAutoStop(for: habitId)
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
        
        // Ensure authorization (request should be handled during onboarding or explicit user actions)
        if !isAuthorized {
            authorizationError = AppBlockingAuthorizationError.notAuthorized
            #if DEBUG
            print("🚫 [AppBlockingManager] Not authorized to block apps")
            #endif
            return false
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
        
        let scheduleTokens = activeScheduleTokens()
        let mergedApps = appTokens.union(scheduleTokens.appTokens)
        let mergedCategories = categoryTokens.union(scheduleTokens.categoryTokens)

        if mergedApps.isEmpty {
            store.shield.applications = nil
        } else {
            store.shield.applications = mergedApps
            #if DEBUG
            print("   ✅ Applied \(mergedApps.count) app shields")
            #endif
        }
        if mergedCategories.isEmpty {
            store.shield.applicationCategories = nil
        } else {
            store.shield.applicationCategories = .specific(mergedCategories)
            #if DEBUG
            print("   ✅ Applied \(mergedCategories.count) category shields")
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
        cancelAutoStop(for: habitId)
        
        let hadSession = activeSessions[habitId] != nil
        
        // Remove this habit's session (if exists)
        activeSessions.removeValue(forKey: habitId)
        
        #if DEBUG
        if hadSession {
            print("🔓 [AppBlockingManager] Stopped blocking for habit \(habitId)")
        } else {
            print("🔓 [AppBlockingManager] stopBlocking called for habit \(habitId) (no active session, cleanup mode)")
        }
        #endif
        
        // Only clear shields if no other sessions remain
        // Otherwise, re-apply the combined shields from remaining sessions
        if activeSessions.isEmpty {
            let scheduleTokens = activeScheduleTokens()
            if scheduleTokens.appTokens.isEmpty && scheduleTokens.categoryTokens.isEmpty {
                store.shield.applications = nil
                store.shield.applicationCategories = nil
                #if DEBUG
                print("   🔓 All sessions ended, shields cleared")
                #endif
            } else {
                store.shield.applications = scheduleTokens.appTokens
                store.shield.applicationCategories = scheduleTokens.categoryTokens.isEmpty ? nil : .specific(scheduleTokens.categoryTokens)
                #if DEBUG
                print("   🔒 Applied active schedule shields")
                #endif
            }
            isBlocking = false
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

        let scheduleTokens = activeScheduleTokens()
        combinedAppTokens.formUnion(scheduleTokens.appTokens)
        combinedCategoryTokens.formUnion(scheduleTokens.categoryTokens)
        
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
        cancelAllAutoStops()
        activeSessions.removeAll()
        let scheduleTokens = activeScheduleTokens()
        if scheduleTokens.appTokens.isEmpty && scheduleTokens.categoryTokens.isEmpty {
            store.shield.applications = nil
            store.shield.applicationCategories = nil
        } else {
            store.shield.applications = scheduleTokens.appTokens
            store.shield.applicationCategories = scheduleTokens.categoryTokens.isEmpty ? nil : .specific(scheduleTokens.categoryTokens)
        }
        isBlocking = false
        
        // Clear shield context
        shieldRepository?.clearContext()
        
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
    
    /// Returns the count of active blocking sessions
    var activeSessionCount: Int {
        activeSessions.count
    }
    
    /// Returns all active habit IDs (for reconciliation)
    var activeHabitIds: Set<UUID> {
        Set(activeSessions.keys)
    }
    
    #if DEBUG
    /// Debug: prints current blocking state
    func debugPrintState() {
        print("🔍 [AppBlockingManager] Current state:")
        print("   isBlocking: \(isBlocking)")
        print("   activeSessions: \(activeSessions.count)")
        for (habitId, session) in activeSessions {
            let elapsed = Date().timeIntervalSince(session.startedAt)
            print("     → \(habitId): \(session.appCount) apps, \(session.categoryCount) categories")
            print("       started \(Int(elapsed))s ago, duration: \(session.duration.map { "\(Int($0))s" } ?? "indefinite")")
        }
        print("   autoStopTasks: \(autoStopTasks.count)")
    }
    #endif
    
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

    private func activeScheduleTokens() -> (appTokens: Set<ApplicationToken>, categoryTokens: Set<ActivityCategoryToken>) {
        let schedules = ScheduleBlockingStore.shared.getActiveSchedules()
        guard !schedules.isEmpty else { return ([], []) }
        var appTokens = Set<ApplicationToken>()
        var categoryTokens = Set<ActivityCategoryToken>()

        for schedule in schedules {
            appTokens.formUnion(decodeBase64AppTokens(schedule.appTokens))
            categoryTokens.formUnion(decodeBase64CategoryTokens(schedule.categoryTokens))
        }

        return (appTokens, categoryTokens)
    }

    private func decodeBase64AppTokens(_ base64Tokens: [String]) -> Set<ApplicationToken> {
        var tokens = Set<ApplicationToken>()
        for base64 in base64Tokens {
            guard let data = Data(base64Encoded: base64),
                  let token = try? JSONDecoder().decode(ApplicationToken.self, from: data) else { continue }
            tokens.insert(token)
        }
        return tokens
    }

    private func decodeBase64CategoryTokens(_ base64Tokens: [String]) -> Set<ActivityCategoryToken> {
        var tokens = Set<ActivityCategoryToken>()
        for base64 in base64Tokens {
            guard let data = Data(base64Encoded: base64),
                  let token = try? JSONDecoder().decode(ActivityCategoryToken.self, from: data) else { continue }
            tokens.insert(token)
        }
        return tokens
    }
    
    private func scheduleAutoStop(habitId: UUID, after duration: TimeInterval) {
        cancelAutoStop(for: habitId)
        
        // Capture the session start time to verify we're stopping the correct session
        let sessionStartTime = activeSessions[habitId]?.startedAt ?? Date()
        
        autoStopTasks[habitId] = Task { @MainActor in
            if duration > 0 {
            try? await Task.sleep(for: .seconds(duration))
            }
            
            // Verify this is still the same session before stopping
            // (prevents stale tasks from stopping newly started sessions)
            guard let currentSession = activeSessions[habitId],
                  currentSession.startedAt == sessionStartTime else {
                #if DEBUG
                print("⏭️ [AppBlockingManager] Auto-stop skipped: session changed for habit \(habitId)")
                #endif
                autoStopTasks[habitId] = nil
                return
            }
            
            autoStopTasks[habitId] = nil
            stopBlocking(habitId: habitId)
            
            #if DEBUG
            print("⏰ [AppBlockingManager] Auto-stopped blocking for habit \(habitId)")
            #endif
        }
    }
    
    private func cancelAutoStop(for habitId: UUID) {
        if let task = autoStopTasks[habitId] {
            task.cancel()
            autoStopTasks[habitId] = nil
            }
        }
    
    private func cancelAllAutoStops() {
        for (_, task) in autoStopTasks {
            task.cancel()
        }
        autoStopTasks.removeAll()
    }
}

// ✅ Removed named store - using default store for shield persistence across app death
