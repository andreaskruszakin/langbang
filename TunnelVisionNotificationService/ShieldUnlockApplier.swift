import Foundation
import FamilyControls
import ManagedSettings
import os.log

enum ShieldUnlockError: Error {
    case appGroupUnavailable
    case tokenDecodingFailed
    case storeAuthorizationMissing
}

/// Handles a single approved-unlock push by:
///   1. Persisting a TemporaryAccessGrant into the shared app-group UserDefaults
///      (using the same schema the main app + DeviceActivityMonitor already read).
///   2. Recomputing the current shield set and writing it to ManagedSettings,
///      so the requested app becomes accessible before the user taps the banner.
///
/// The shield-merge logic mirrors `DeviceActivityMonitorExtension.applyMergedShields`.
/// If you change one, change both — otherwise shields will drift between DAM refreshes
/// and NSE-driven unlocks.
final class ShieldUnlockApplier {

    static let shared = ShieldUnlockApplier()

    private let logger = Logger(subsystem: "com.davidpukha.TunnelVision.NotificationService", category: "Shield")
    private let store = ManagedSettingsStore(named: .init("TunnelVision.Blocking"))
    private let legacyStore = ManagedSettingsStore()

    private var defaults: UserDefaults? {
        UserDefaults(suiteName: BlockingStorageKeys.appGroupId)
    }

    func apply(approval: ApprovalPayload) throws {
        guard defaults != nil else { throw ShieldUnlockError.appGroupUnavailable }

        // Family Controls authorization is app-wide and inherited by extensions.
        // If the user has never approved it, the store writes are silent no-ops.
        guard AuthorizationCenter.shared.authorizationStatus == .approved else {
            throw ShieldUnlockError.storeAuthorizationMissing
        }

        persistGrant(for: approval)
        recomposeShields()
    }

    // MARK: - Grant Persistence

    private func persistGrant(for approval: ApprovalPayload) {
        let expiry = Date().addingTimeInterval(TimeInterval(approval.durationMinutes * 60))
        let grant = TemporaryAccessGrantData(
            id: approval.requestId,                               // match main app's id = request.id for dedupe
            requestedApplicationToken: approval.appToken,
            requestedCategoryToken: approval.categoryToken,
            expiry: expiry
        )

        var grants = loadTemporaryAccessGrants().filter(\.isActive)
        grants.removeAll { $0.id == grant.id }                     // idempotent: main app may also persist this
        grants.append(grant)
        saveTemporaryAccessGrants(grants)
    }

    private func loadTemporaryAccessGrants() -> [TemporaryAccessGrantData] {
        guard let data = defaults?.data(forKey: BlockingStorageKeys.temporaryAccessGrants),
              let grants = try? JSONDecoder().decode([TemporaryAccessGrantData].self, from: data)
        else { return [] }
        return grants
    }

    private func saveTemporaryAccessGrants(_ grants: [TemporaryAccessGrantData]) {
        guard let defaults else { return }
        if grants.isEmpty {
            defaults.removeObject(forKey: BlockingStorageKeys.temporaryAccessGrants)
            defaults.synchronize()
            return
        }
        guard let encoded = try? JSONEncoder().encode(grants) else { return }
        defaults.set(encoded, forKey: BlockingStorageKeys.temporaryAccessGrants)
        defaults.synchronize()
    }

    // MARK: - Shield Recomposition

    /// Mirrors `DeviceActivityMonitorExtension.applyMergedShields`. Computes the full blocked
    /// set from every source of truth in app-group storage, subtracts exempted tokens from
    /// active temporary-access grants, and writes the result to the shared ManagedSettingsStore.
    private func recomposeShields() {
        var appTokens = Set<ApplicationToken>()
        var categoryTokens = Set<ActivityCategoryToken>()
        var exemptedAppTokens = Set<ApplicationToken>()
        var exemptedCategoryTokens = Set<ActivityCategoryToken>()

        let persistent = persistentLimitTokens()
        appTokens.formUnion(persistent.appTokens)
        categoryTokens.formUnion(persistent.categoryTokens)

        for schedule in activeScheduledBlocks() {
            appTokens.formUnion(decodeAppTokens(from: schedule.appTokens))
            categoryTokens.formUnion(decodeCategoryTokens(from: schedule.categoryTokens))
        }

        let activeDaily = activeDailyLimitTokens()
        appTokens.formUnion(activeDaily.appTokens)
        categoryTokens.formUnion(activeDaily.categoryTokens)

        let timer = activeTimerTokens()
        appTokens.formUnion(timer.appTokens)
        categoryTokens.formUnion(timer.categoryTokens)

        for grant in loadTemporaryAccessGrants().filter(\.isActive) {
            if let base64 = grant.requestedApplicationToken {
                exemptedAppTokens.formUnion(decodeAppTokens(from: [base64]))
            }
            if let base64 = grant.requestedCategoryToken {
                exemptedCategoryTokens.formUnion(decodeCategoryTokens(from: [base64]))
            }
        }

        appTokens.subtract(exemptedAppTokens)
        categoryTokens.subtract(exemptedCategoryTokens)

        logger.info("🛡️ NSE applying shields: \(appTokens.count) apps, \(categoryTokens.count) categories")
        legacyStore.clearAllSettings()
        store.shield.applications = appTokens.isEmpty ? nil : appTokens
        store.shield.applicationCategories = categoryTokens.isEmpty
            ? nil
            : .specific(categoryTokens, except: exemptedAppTokens)
    }

    // MARK: - Source Readers (mirrors DAM)

    private func activeScheduledBlocks(at date: Date = .now) -> [ScheduledBlockData] {
        loadScheduledBlocks().filter { isScheduleActive($0, at: date) }
    }

    private func loadScheduledBlocks() -> [ScheduledBlockData] {
        guard let data = defaults?.data(forKey: BlockingStorageKeys.scheduledHabitBlocks),
              let schedules = try? JSONDecoder().decode([ScheduledBlockData].self, from: data)
        else { return [] }
        return schedules
    }

    private func isScheduleActive(_ schedule: ScheduledBlockData, at date: Date) -> Bool {
        let calendar = Calendar.current
        let components = calendar.dateComponents([.hour, .minute, .weekday], from: date)
        guard let hour = components.hour,
              let minute = components.minute,
              let weekday = components.weekday else { return false }

        let isoWeekday = weekday == 1 ? 7 : weekday - 1
        guard schedule.recurrenceDays.contains(isoWeekday) else { return false }

        let currentMinutes = hour * 60 + minute
        let startMinutes = schedule.startHour * 60 + schedule.startMinute
        let endMinutes = schedule.endHour * 60 + schedule.endMinute

        if endMinutes <= startMinutes {
            return currentMinutes >= startMinutes || currentMinutes < endMinutes
        }
        return currentMinutes >= startMinutes && currentMinutes < endMinutes
    }

    private func persistentLimitTokens() -> (appTokens: Set<ApplicationToken>, categoryTokens: Set<ActivityCategoryToken>) {
        guard let data = defaults?.data(forKey: BlockingStorageKeys.persistentLimitBlocks),
              let blocks = try? JSONDecoder().decode([PersistentLimitBlockData].self, from: data)
        else { return ([], []) }

        var apps = Set<ApplicationToken>()
        var categories = Set<ActivityCategoryToken>()
        for block in blocks {
            apps.formUnion(decodeAppTokens(from: block.appTokens))
            categories.formUnion(decodeCategoryTokens(from: block.categoryTokens))
        }
        return (apps, categories)
    }

    private func activeDailyLimitTokens() -> (appTokens: Set<ApplicationToken>, categoryTokens: Set<ActivityCategoryToken>) {
        guard let data = defaults?.data(forKey: BlockingStorageKeys.activeDailyLimitBlocks),
              let blocks = try? JSONDecoder().decode([ActiveDailyLimitBlockData].self, from: data)
        else { return ([], []) }

        let active = blocks.filter(\.isActive)
        var apps = Set<ApplicationToken>()
        var categories = Set<ActivityCategoryToken>()
        for block in active {
            apps.formUnion(decodeAppTokens(from: block.appTokens))
            categories.formUnion(decodeCategoryTokens(from: block.categoryTokens))
        }
        return (apps, categories)
    }

    private func activeTimerTokens() -> (appTokens: Set<ApplicationToken>, categoryTokens: Set<ActivityCategoryToken>) {
        guard let data = defaults?.data(forKey: BlockingStorageKeys.activeTimers),
              let timers = try? JSONDecoder().decode([PersistedTimer].self, from: data)
        else { return ([], []) }

        let now = Date()
        var apps = Set<ApplicationToken>()
        var categories = Set<ActivityCategoryToken>()
        for timer in timers where timer.startAt.addingTimeInterval(TimeInterval(timer.durationSeconds)) > now {
            apps.formUnion(decodeAppTokens(from: timer.appTokens))
            categories.formUnion(decodeCategoryTokens(from: timer.categoryTokens))
        }
        return (apps, categories)
    }

    // MARK: - Codec

    private func decodeAppTokens(from base64Tokens: [String]) -> Set<ApplicationToken> {
        var tokens = Set<ApplicationToken>()
        for base64 in base64Tokens {
            guard let data = Data(base64Encoded: base64),
                  let token = try? JSONDecoder().decode(ApplicationToken.self, from: data) else { continue }
            tokens.insert(token)
        }
        return tokens
    }

    private func decodeCategoryTokens(from base64Tokens: [String]) -> Set<ActivityCategoryToken> {
        var tokens = Set<ActivityCategoryToken>()
        for base64 in base64Tokens {
            guard let data = Data(base64Encoded: base64),
                  let token = try? JSONDecoder().decode(ActivityCategoryToken.self, from: data) else { continue }
            tokens.insert(token)
        }
        return tokens
    }
}
