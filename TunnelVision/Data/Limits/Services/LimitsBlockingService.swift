import Foundation
import DeviceActivity
import FamilyControls

/// Coordinates Screen Time blocking for the Limits feature.
/// Converts limits data into FocusSession/ScheduledBlock objects and
/// delegates to the existing FocusOrchestrator and ScheduleBlockingStore.
/// Keeps `synchronize()`: the monitor extension reads the monitored ids as soon as they change.
@MainActor
public final class LimitsBlockingService {
    private struct DailyLimitThresholdConfiguration: Codable, Identifiable, Equatable {
        let id: UUID
        let minutesPerDay: Int
        let activeDays: Set<Int>
        let appTokens: [String]
        let categoryTokens: [String]
        let webDomainTokens: [String]

        enum CodingKeys: String, CodingKey {
            case id, minutesPerDay, activeDays, appTokens, categoryTokens, webDomainTokens
        }

        init(id: UUID, minutesPerDay: Int, activeDays: Set<Int>, appTokens: [String], categoryTokens: [String], webDomainTokens: [String] = []) {
            self.id = id
            self.minutesPerDay = minutesPerDay
            self.activeDays = activeDays
            self.appTokens = appTokens
            self.categoryTokens = categoryTokens
            self.webDomainTokens = webDomainTokens
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            id = try container.decode(UUID.self, forKey: .id)
            minutesPerDay = try container.decode(Int.self, forKey: .minutesPerDay)
            activeDays = try container.decode(Set<Int>.self, forKey: .activeDays)
            appTokens = try container.decode([String].self, forKey: .appTokens)
            categoryTokens = try container.decode([String].self, forKey: .categoryTokens)
            webDomainTokens = try container.decodeIfPresent([String].self, forKey: .webDomainTokens) ?? []
        }
    }

    private struct PersistentLimitBlock: Codable, Identifiable {
        let id: UUID
        let appTokens: [String]
        let categoryTokens: [String]
        let webDomainTokens: [String]

        enum CodingKeys: String, CodingKey {
            case id, appTokens, categoryTokens, webDomainTokens
        }

        init(id: UUID, appTokens: [String], categoryTokens: [String], webDomainTokens: [String] = []) {
            self.id = id
            self.appTokens = appTokens
            self.categoryTokens = categoryTokens
            self.webDomainTokens = webDomainTokens
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            id = try container.decode(UUID.self, forKey: .id)
            appTokens = try container.decode([String].self, forKey: .appTokens)
            categoryTokens = try container.decode([String].self, forKey: .categoryTokens)
            webDomainTokens = try container.decodeIfPresent([String].self, forKey: .webDomainTokens) ?? []
        }
    }

    private struct TemporaryAccessGrant: Codable, Identifiable {
        let id: UUID
        let requestedApplicationToken: String?
        let requestedCategoryToken: String?
        let expiry: Date

        var isActive: Bool { expiry > .now }
    }

    private struct ActiveDailyLimitBlock: Codable, Identifiable {
        let id: UUID
        let appTokens: [String]
        let categoryTokens: [String]
        let webDomainTokens: [String]
        let expiry: Date

        var isActive: Bool { expiry > .now }

        enum CodingKeys: String, CodingKey {
            case id, appTokens, categoryTokens, webDomainTokens, expiry
        }

        init(id: UUID, appTokens: [String], categoryTokens: [String], webDomainTokens: [String] = [], expiry: Date) {
            self.id = id
            self.appTokens = appTokens
            self.categoryTokens = categoryTokens
            self.webDomainTokens = webDomainTokens
            self.expiry = expiry
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            id = try container.decode(UUID.self, forKey: .id)
            appTokens = try container.decode([String].self, forKey: .appTokens)
            categoryTokens = try container.decode([String].self, forKey: .categoryTokens)
            webDomainTokens = try container.decodeIfPresent([String].self, forKey: .webDomainTokens) ?? []
            expiry = try container.decode(Date.self, forKey: .expiry)
        }
    }

    private enum StorageKeys {
        static let appGroupId = "group.com.davidpukha.TunnelVision"
        // Permanent limit blocks are mirrored into app-group storage so the
        // DeviceActivity monitor can compose the same final shield set while
        // the app process is suspended.
        static let persistentLimitBlocks = "limits.persistentLimitBlocks"
        static let dailyLimitThresholdConfigurations = "limits.dailyLimitThresholdConfigurations"
        static let activeDailyLimitBlocks = "limits.activeDailyLimitBlocks"
        static let monitoredDailyLimitIds = "limits.monitoredDailyLimitIds"
        static let temporaryAccessGrants = "limits.temporaryAccessGrants"
        static let monitoredTemporaryAccessGrantIds = "limits.monitoredTemporaryAccessGrantIds"
    }

    private let limitsRepository: LimitsRepositoryProtocol
    private let unlockRequestRepository: UnlockRequestRepositoryProtocol
    private let focusOrchestrator: FocusServiceProtocol
    private let scheduleBlockingStore: ScheduleBlockingStore
    private let sessionProvider: AuthSessionProviding
    private let deviceActivityCenter: DeviceActivityCenter
    /// Tracks which approved requests have already been granted to avoid double-granting in a session.
    private var grantedRequestIds: Set<UUID> = []
    /// Monotonic token used to discard stale overlapping refresh results.
    private var latestRefreshSequence: UInt64 = 0

    public init(
        limitsRepository: LimitsRepositoryProtocol,
        unlockRequestRepository: UnlockRequestRepositoryProtocol,
        focusOrchestrator: FocusServiceProtocol,
        scheduleBlockingStore: ScheduleBlockingStore,
        sessionProvider: AuthSessionProviding,
        deviceActivityCenter: DeviceActivityCenter = DeviceActivityCenter()
    ) {
        self.limitsRepository = limitsRepository
        self.unlockRequestRepository = unlockRequestRepository
        self.focusOrchestrator = focusOrchestrator
        self.scheduleBlockingStore = scheduleBlockingStore
        self.sessionProvider = sessionProvider
        self.deviceActivityCenter = deviceActivityCenter
    }

    // MARK: - Public API

    /// Refreshes all limits-based blocking. Call on app launch and after limits changes.
    public func refreshBlocking() async {
        guard let userId = sessionProvider.getCurrentSession()?.userId else { return }
        latestRefreshSequence &+= 1
        let refreshSequence = latestRefreshSequence
        pruneExpiredTemporaryAccessGrants()

        do {
            async let blockedApps = limitsRepository.fetchAlwaysBlockedApps(userId: userId)
            async let dailyLimitsResult = limitsRepository.fetchDailyLimits(userId: userId)
            async let schedules = limitsRepository.fetchFocusSchedules(userId: userId)

            let (blocked, dailyLimits, focusSchedules) = try await (blockedApps, dailyLimitsResult, schedules)
            guard refreshSequence == latestRefreshSequence else {
                #if DEBUG
                print("⏭️ [LimitsBlockingService] Discarding stale refresh #\(refreshSequence)")
                #endif
                return
            }
            let positiveDailyLimits = dailyLimits.filter { $0.minutesPerDay > 0 }

            // 0-minute daily limits are treated as permanent blocks (same as always-blocked)
            let alwaysBlockedFromLimits = dailyLimits.filter { $0.minutesPerDay == 0 }
            let persistentLimitBlocks = buildPersistentLimitBlocks(
                blockedApps: blocked,
                alwaysBlockedDailyLimits: alwaysBlockedFromLimits
            )
            let previousDailyLimitIds = monitoredDailyLimitIds()
            let previousThresholdConfigurations = Dictionary(
                uniqueKeysWithValues: loadDailyLimitThresholdConfigurations().map { ($0.id, $0) }
            )
            let previousTemporaryAccessGrantIds = monitoredTemporaryAccessGrantIds()
            let previousLimitScheduleIds = currentLimitScheduleIds()
            let thresholdConfigurations = buildDailyLimitThresholdConfigurations(positiveDailyLimits)
            reconcileActiveDailyLimitBlocks(validIDs: Set(thresholdConfigurations.map(\.id)))
            let activeDailyLimitBlocks = loadActiveDailyLimitBlocks().filter(\.isActive)
            let temporaryAccessGrants = loadTemporaryAccessGrants().filter(\.isActive)

            let sessions = buildLimitSessions(blockedApps: blocked, focusSchedules: focusSchedules)
                + buildAlwaysBlockedFromDailyLimits(alwaysBlockedFromLimits)
                + buildActiveDailyLimitSessions(activeDailyLimitBlocks)
                + buildTemporaryAccessSessions(temporaryAccessGrants)
            rebuildLimitSchedules(blockedApps: blocked, focusSchedules: focusSchedules)
            savePersistentLimitBlocks(persistentLimitBlocks)
            saveDailyLimitThresholdConfigurations(thresholdConfigurations)
            syncLimitScheduleMonitoring(previousLimitScheduleIds: previousLimitScheduleIds)
            syncDailyLimitMonitoring(
                previousLimitIds: previousDailyLimitIds,
                previousConfigurations: previousThresholdConfigurations,
                configurations: thresholdConfigurations
            )
            syncTemporaryAccessMonitoring(
                previousGrantIds: previousTemporaryAccessGrantIds,
                grants: temporaryAccessGrants
            )
            focusOrchestrator.send(.syncLimits(sessions))
        } catch {
            #if DEBUG
            print("⚠️ [LimitsBlockingService] Failed to refresh blocking: \(error)")
            #endif
        }
    }

    /// Checks for approved outgoing unlock requests and grants temporary access.
    /// Called on app foreground so the user doesn't need to open the Limits tab.
    public func processApprovedRequests() async {
        guard let userId = sessionProvider.getCurrentSession()?.userId else { return }
        pruneExpiredTemporaryAccessGrants()
        var grantedAny = false

        do {
            let outgoing = try await unlockRequestRepository.fetchOutgoingRequests(requesterId: userId)

            for row in outgoing where row.status == "approved" {
                guard !grantedRequestIds.contains(row.id) else { continue }
                guard row.requestedApplicationToken != nil || row.requestedCategoryToken != nil else { continue }

                // Access window starts from approval time (updatedAt), not creation time
                let approvalTime = row.updatedAt
                let accessExpiry = approvalTime.addingTimeInterval(TimeInterval(row.timeRequestedMinutes * 60))
                guard accessExpiry > Date.now else { continue }

                let didGrant = grantTemporaryAccess(
                    requestId: row.id,
                    appToken: row.requestedApplicationToken,
                    categoryToken: row.requestedCategoryToken,
                    expiry: accessExpiry
                )

                if didGrant {
                    grantedRequestIds.insert(row.id)
                    grantedAny = true
                }
            }

            if grantedAny {
                await refreshBlocking()
            }
        } catch {
            #if DEBUG
            print("⚠️ [LimitsBlockingService] Failed to process approved requests: \(error)")
            #endif
        }
    }

    /// Activates blocking for a newly created always-blocked app immediately.
    public func activateAlwaysBlocked(_ app: BlockedAppInfo) {
        let previousLimitScheduleIds = currentLimitScheduleIds()
        if app.activeDays == Set(Weekday.allCases) {
            removeLimitSchedule(id: app.id)
            upsertPersistentLimitBlock(
                PersistentLimitBlock(
                    id: app.id,
                    appTokens: app.appTokens,
                    categoryTokens: app.categoryTokens,
                    webDomainTokens: app.webDomainTokens
                )
            )
            let session = makeFocusSession(
                id: app.id,
                name: app.appName,
                emoji: "🚫",
                type: .limit,
                appTokens: app.appTokens,
                categoryTokens: app.categoryTokens,
                webDomainTokens: app.webDomainTokens,
                expiry: nil
            )
            guard !session.appTokens.isEmpty || !session.categoryTokens.isEmpty || !session.webDomainTokens.isEmpty else { return }
            focusOrchestrator.send(.start(session))
        } else {
            removePersistentLimitBlock(id: app.id)
            let block = makeScheduledBlock(from: app)
            guard !block.appTokens.isEmpty || !block.categoryTokens.isEmpty || !block.webDomainTokens.isEmpty else { return }
            scheduleBlockingStore.upsertSchedule(block)
            if scheduleBlockingStore.isScheduleActive(block) {
                let session = makeFocusSession(
                    id: app.id,
                    name: app.appName,
                    emoji: "🚫",
                    type: .limitSchedule,
                    appTokens: app.appTokens,
                    categoryTokens: app.categoryTokens,
                    webDomainTokens: app.webDomainTokens,
                    expiry: nil
                )
                focusOrchestrator.send(.start(session))
            } else {
                focusOrchestrator.send(.stop(id: app.id))
            }
        }
        syncLimitScheduleMonitoring(previousLimitScheduleIds: previousLimitScheduleIds)
    }

    /// Grants temporary access by creating an exemption session that subtracts tokens from shields.
    /// Expiry is mirrored into app-group storage and monitored by DeviceActivity so the shield
    /// can be recomposed even if the host app is later suspended or terminated.
    @discardableResult
    public func grantTemporaryAccess(
        requestId: UUID,
        appToken: String?,
        categoryToken: String?,
        durationMinutes: Int
    ) -> Bool {
        let expiry = Date.now.addingTimeInterval(TimeInterval(durationMinutes * 60))
        return grantTemporaryAccess(
            requestId: requestId,
            appToken: appToken,
            categoryToken: categoryToken,
            expiry: expiry
        )
    }

    @discardableResult
    private func grantTemporaryAccess(
        requestId: UUID,
        appToken: String?,
        categoryToken: String?,
        expiry: Date
    ) -> Bool {
        let appTokens: [Data] = appToken.flatMap { Data(base64Encoded: $0) }.map { [$0] } ?? []
        let categoryTokens: [Data] = categoryToken.flatMap { Data(base64Encoded: $0) }.map { [$0] } ?? []

        guard !appTokens.isEmpty || !categoryTokens.isEmpty else {
            #if DEBUG
            print("⚠️ [LimitsBlockingService] grantTemporaryAccess: no tokens to exempt")
            #endif
            return false
        }

        let exemption = FocusSession(
            id: requestId,
            name: "Temporary Access",
            emoji: "🔓",
            type: .exemption,
            expiry: expiry,
            appTokens: appTokens,
            categoryTokens: categoryTokens
        )

        #if DEBUG
        print("🔓 [LimitsBlockingService] Granting temporary access until \(expiry)")
        #endif

        persistTemporaryAccessGrant(
            TemporaryAccessGrant(
                id: requestId,
                requestedApplicationToken: appToken,
                requestedCategoryToken: categoryToken,
                expiry: expiry
            )
        )
        focusOrchestrator.send(.grantAccess(exemption))
        return true
    }

    /// Removes blocking for a removed always-blocked app.
    public func deactivateAlwaysBlocked(id: UUID) {
        let previousLimitScheduleIds = currentLimitScheduleIds()
        removePersistentLimitBlock(id: id)
        focusOrchestrator.send(.stop(id: id))
        removeLimitSchedule(id: id)
        syncLimitScheduleMonitoring(previousLimitScheduleIds: previousLimitScheduleIds)
    }

    /// Activates a newly created focus schedule.
    public func activateFocusSchedule(_ schedule: FocusSchedule) {
        let previousLimitScheduleIds = currentLimitScheduleIds()
        let block = makeScheduledBlock(from: schedule)
        guard block.appTokens.isEmpty == false || block.categoryTokens.isEmpty == false else { return }
        scheduleBlockingStore.upsertSchedule(block)

        // If currently in the active window, start blocking now
        if scheduleBlockingStore.isScheduleActive(block) {
            let session = makeFocusSessionFromSchedule(schedule)
            focusOrchestrator.send(.start(session))
        }
        syncLimitScheduleMonitoring(previousLimitScheduleIds: previousLimitScheduleIds)
    }

    /// Removes a focus schedule from blocking.
    public func deactivateFocusSchedule(id: UUID) {
        let previousLimitScheduleIds = currentLimitScheduleIds()
        focusOrchestrator.send(.stop(id: id))
        var schedules = scheduleBlockingStore.getSchedules()
        schedules.removeAll { $0.id == id && $0.source == .limit }
        scheduleBlockingStore.saveSchedules(schedules)
        syncLimitScheduleMonitoring(previousLimitScheduleIds: previousLimitScheduleIds)
    }

    /// Returns the expiry (midnight today) if the daily limit has been exhausted and is currently
    /// blocking, otherwise `nil`. Used by the edit sheet to show a disabled "delete after midnight" notice.
    public func activeDailyLimitExpiry(for id: UUID) -> Date? {
        loadActiveDailyLimitBlocks()
            .first { $0.id == id && $0.isActive }?
            .expiry
    }

    // MARK: - Private

    /// Converts 0-minute daily limits into permanent blocking sessions.
    private func buildAlwaysBlockedFromDailyLimits(_ limits: [DailyLimit]) -> [FocusSession] {
        limits.compactMap { limit in
            let session = makeFocusSession(
                id: limit.id,
                name: limit.appName,
                emoji: "🚫",
                type: .limit,
                appTokens: limit.appTokens,
                categoryTokens: limit.categoryTokens,
                webDomainTokens: limit.webDomainTokens,
                expiry: nil
            )
            return session.appTokens.isEmpty && session.categoryTokens.isEmpty && session.webDomainTokens.isEmpty ? nil : session
        }
    }

    private func buildActiveDailyLimitSessions(_ blocks: [ActiveDailyLimitBlock]) -> [FocusSession] {
        blocks.compactMap { block in
            let session = makeFocusSession(
                id: block.id,
                name: "Daily Limit Reached",
                emoji: "⏳",
                type: .limitThreshold,
                appTokens: block.appTokens,
                categoryTokens: block.categoryTokens,
                webDomainTokens: block.webDomainTokens,
                expiry: block.expiry
            )
            return session.appTokens.isEmpty && session.categoryTokens.isEmpty && session.webDomainTokens.isEmpty ? nil : session
        }
    }

    private func buildTemporaryAccessSessions(_ grants: [TemporaryAccessGrant]) -> [FocusSession] {
        grants.compactMap { grant in
            let session = makeFocusSession(
                id: grant.id,
                name: "Temporary Access",
                emoji: "🔓",
                type: .exemption,
                appTokens: grant.requestedApplicationToken.map { [$0] } ?? [],
                categoryTokens: grant.requestedCategoryToken.map { [$0] } ?? [],
                expiry: grant.expiry
            )
            return session.appTokens.isEmpty && session.categoryTokens.isEmpty ? nil : session
        }
    }

    private func buildDailyLimitThresholdConfigurations(_ limits: [DailyLimit]) -> [DailyLimitThresholdConfiguration] {
        limits.compactMap { limit in
            guard !limit.appTokens.isEmpty || !limit.categoryTokens.isEmpty || !limit.webDomainTokens.isEmpty else { return nil }
            return DailyLimitThresholdConfiguration(
                id: limit.id,
                minutesPerDay: limit.minutesPerDay,
                activeDays: Set(limit.activeDays.map(\.rawValue)),
                appTokens: limit.appTokens,
                categoryTokens: limit.categoryTokens,
                webDomainTokens: limit.webDomainTokens
            )
        }
    }

    private func buildPersistentLimitBlocks(
        blockedApps: [BlockedAppInfo],
        alwaysBlockedDailyLimits: [DailyLimit]
    ) -> [PersistentLimitBlock] {
        let blockedAppItems = blockedApps.compactMap { app -> PersistentLimitBlock? in
            guard app.activeDays == Set(Weekday.allCases) else { return nil }
            guard !app.appTokens.isEmpty || !app.categoryTokens.isEmpty || !app.webDomainTokens.isEmpty else { return nil }
            return PersistentLimitBlock(
                id: app.id,
                appTokens: app.appTokens,
                categoryTokens: app.categoryTokens,
                webDomainTokens: app.webDomainTokens
            )
        }

        let dailyLimitItems = alwaysBlockedDailyLimits.compactMap { limit -> PersistentLimitBlock? in
            guard !limit.appTokens.isEmpty || !limit.categoryTokens.isEmpty || !limit.webDomainTokens.isEmpty else { return nil }
            return PersistentLimitBlock(
                id: limit.id,
                appTokens: limit.appTokens,
                categoryTokens: limit.categoryTokens,
                webDomainTokens: limit.webDomainTokens
            )
        }

        return blockedAppItems + dailyLimitItems
    }

    private func applyAlwaysBlockedApps(_ apps: [BlockedAppInfo]) {
        let sessions = buildAlwaysBlockedSessions(apps)
        rebuildLimitSchedules(blockedApps: apps, focusSchedules: [])
        focusOrchestrator.send(.syncLimits(sessions))
    }

    private func applyFocusSchedules(_ schedules: [FocusSchedule]) {
        let sessions = buildFocusScheduleSessions(schedules)
        rebuildLimitSchedules(blockedApps: [], focusSchedules: schedules)
        focusOrchestrator.send(.syncLimits(sessions))
    }

    private func buildLimitSessions(
        blockedApps: [BlockedAppInfo],
        focusSchedules: [FocusSchedule]
    ) -> [FocusSession] {
        buildAlwaysBlockedSessions(blockedApps) + buildFocusScheduleSessions(focusSchedules)
    }

    private func buildAlwaysBlockedSessions(_ apps: [BlockedAppInfo]) -> [FocusSession] {
        apps.compactMap { app in
            if app.activeDays == Set(Weekday.allCases) {
                let session = makeFocusSession(
                    id: app.id,
                    name: app.appName,
                    emoji: "🚫",
                    type: .limit,
                    appTokens: app.appTokens,
                    categoryTokens: app.categoryTokens,
                    webDomainTokens: app.webDomainTokens,
                    expiry: nil
                )
                return session.appTokens.isEmpty && session.categoryTokens.isEmpty && session.webDomainTokens.isEmpty ? nil : session
            }

            let block = makeScheduledBlock(from: app)
            guard scheduleBlockingStore.isScheduleActive(block) else { return nil }

            let session = makeFocusSession(
                id: app.id,
                name: app.appName,
                emoji: "🚫",
                type: .limitSchedule,
                appTokens: app.appTokens,
                categoryTokens: app.categoryTokens,
                webDomainTokens: app.webDomainTokens,
                expiry: nil
            )
            return session.appTokens.isEmpty && session.categoryTokens.isEmpty && session.webDomainTokens.isEmpty ? nil : session
        }
    }

    private func buildFocusScheduleSessions(_ schedules: [FocusSchedule]) -> [FocusSession] {
        schedules
            .filter(\.isActive)
            .compactMap { schedule in
                let block = makeScheduledBlock(from: schedule)
                guard scheduleBlockingStore.isScheduleActive(block) else { return nil }
                let session = makeFocusSessionFromSchedule(schedule)
                return session.appTokens.isEmpty && session.categoryTokens.isEmpty && session.webDomainTokens.isEmpty ? nil : session
            }
    }

    private func rebuildLimitSchedules(
        blockedApps: [BlockedAppInfo],
        focusSchedules: [FocusSchedule]
    ) {
        var schedules = scheduleBlockingStore.getSchedules()
        schedules.removeAll { $0.source == .limit }

        let alwaysBlockedSchedules = blockedApps
            .filter { $0.activeDays != Set(Weekday.allCases) }
            .map(makeScheduledBlock(from:))
            .filter { !$0.appTokens.isEmpty || !$0.categoryTokens.isEmpty }

        let focusBlocks = focusSchedules
            .filter(\.isActive)
            .map(makeScheduledBlock(from:))
            .filter { !$0.appTokens.isEmpty || !$0.categoryTokens.isEmpty }

        schedules.append(contentsOf: alwaysBlockedSchedules)
        schedules.append(contentsOf: focusBlocks)
        scheduleBlockingStore.saveSchedules(schedules)
    }

    private func makeFocusSession(
        id: UUID, name: String, emoji: String,
        type: FocusSession.SessionType,
        appTokens: [String], categoryTokens: [String], webDomainTokens: [String] = [],
        expiry: Date?
    ) -> FocusSession {
        FocusSession(
            id: id,
            name: name,
            emoji: emoji,
            type: type,
            expiry: expiry,
            appTokens: appTokens.compactMap { Data(base64Encoded: $0) },
            categoryTokens: categoryTokens.compactMap { Data(base64Encoded: $0) },
            webDomainTokens: webDomainTokens.compactMap { Data(base64Encoded: $0) }
        )
    }

    private func makeFocusSessionFromSchedule(_ schedule: FocusSchedule) -> FocusSession {
        let allAppTokens = schedule.blockedApps.flatMap(\.appTokens)
        let allCategoryTokens = schedule.blockedApps.flatMap(\.categoryTokens)
        let allWebDomainTokens = schedule.blockedApps.flatMap(\.webDomainTokens)
        return makeFocusSession(
            id: schedule.id,
            name: schedule.name,
            emoji: schedule.emoji.isEmpty ? "🔒" : schedule.emoji,
            type: .limitSchedule,
            appTokens: allAppTokens,
            categoryTokens: allCategoryTokens,
            webDomainTokens: allWebDomainTokens,
            expiry: nil
        )
    }

    private func makeScheduledBlock(from schedule: FocusSchedule) -> ScheduleBlockingStore.ScheduledBlock {
        ScheduleBlockingStore.ScheduledBlock(
            id: schedule.id,
            habitName: schedule.name,
            habitEmoji: schedule.emoji.isEmpty ? "🔒" : schedule.emoji,
            visionGroupId: nil,
            startHour: schedule.startTime.hour ?? 0,
            startMinute: schedule.startTime.minute ?? 0,
            endHour: schedule.endTime.hour ?? 0,
            endMinute: schedule.endTime.minute ?? 0,
            recurrenceDays: Set(schedule.activeDays.map(\.rawValue)),
            appTokens: schedule.blockedApps.flatMap(\.appTokens),
            categoryTokens: schedule.blockedApps.flatMap(\.categoryTokens),
            webDomainTokens: schedule.blockedApps.flatMap(\.webDomainTokens),
            source: .limit
        )
    }

    private func makeScheduledBlock(from app: BlockedAppInfo) -> ScheduleBlockingStore.ScheduledBlock {
        ScheduleBlockingStore.ScheduledBlock(
            id: app.id,
            habitName: app.appName,
            habitEmoji: "🚫",
            visionGroupId: nil,
            startHour: 0,
            startMinute: 0,
            endHour: 23,
            endMinute: 59,
            recurrenceDays: Set(app.activeDays.map(\.rawValue)),
            appTokens: app.appTokens,
            categoryTokens: app.categoryTokens,
            webDomainTokens: app.webDomainTokens,
            source: .limit
        )
    }

    private func persistTemporaryAccessGrant(_ grant: TemporaryAccessGrant) {
        var grants = loadTemporaryAccessGrants()
        grants.removeAll { $0.id == grant.id }
        grants.append(grant)
        saveTemporaryAccessGrants(grants)
    }

    private func upsertPersistentLimitBlock(_ block: PersistentLimitBlock) {
        var blocks = loadPersistentLimitBlocks()
        blocks.removeAll { $0.id == block.id }
        guard !block.appTokens.isEmpty || !block.categoryTokens.isEmpty || !block.webDomainTokens.isEmpty else {
            savePersistentLimitBlocks(blocks)
            return
        }
        blocks.append(block)
        savePersistentLimitBlocks(blocks)
    }

    private func removePersistentLimitBlock(id: UUID) {
        var blocks = loadPersistentLimitBlocks()
        blocks.removeAll { $0.id == id }
        savePersistentLimitBlocks(blocks)
    }

    private func loadPersistentLimitBlocks() -> [PersistentLimitBlock] {
        guard
            let defaults = UserDefaults(suiteName: StorageKeys.appGroupId),
            let data = defaults.data(forKey: StorageKeys.persistentLimitBlocks),
            let blocks = try? JSONDecoder().decode([PersistentLimitBlock].self, from: data)
        else {
            return []
        }

        return blocks
    }

    private func savePersistentLimitBlocks(_ blocks: [PersistentLimitBlock]) {
        guard let defaults = UserDefaults(suiteName: StorageKeys.appGroupId) else {
            return
        }

        if blocks.isEmpty {
            defaults.removeObject(forKey: StorageKeys.persistentLimitBlocks)
            defaults.synchronize()
            return
        }

        guard let data = try? JSONEncoder().encode(blocks) else {
            return
        }

        defaults.set(data, forKey: StorageKeys.persistentLimitBlocks)
        defaults.synchronize()
    }

    private func pruneExpiredTemporaryAccessGrants() {
        saveTemporaryAccessGrants(loadTemporaryAccessGrants().filter(\.isActive))
    }

    private func reconcileActiveDailyLimitBlocks(validIDs: Set<UUID>) {
        let activeBlocks = loadActiveDailyLimitBlocks()
            .filter(\.isActive)
            .filter { validIDs.contains($0.id) }
        saveActiveDailyLimitBlocks(activeBlocks)
    }

    private func loadTemporaryAccessGrants() -> [TemporaryAccessGrant] {
        guard
            let defaults = UserDefaults(suiteName: StorageKeys.appGroupId),
            let data = defaults.data(forKey: StorageKeys.temporaryAccessGrants),
            let grants = try? JSONDecoder().decode([TemporaryAccessGrant].self, from: data)
        else {
            return []
        }

        return grants
    }

    private func saveTemporaryAccessGrants(_ grants: [TemporaryAccessGrant]) {
        guard
            let defaults = UserDefaults(suiteName: StorageKeys.appGroupId),
            let data = try? JSONEncoder().encode(grants)
        else {
            return
        }

        defaults.set(data, forKey: StorageKeys.temporaryAccessGrants)
        defaults.synchronize()
    }

    private func loadActiveDailyLimitBlocks() -> [ActiveDailyLimitBlock] {
        guard
            let defaults = UserDefaults(suiteName: StorageKeys.appGroupId),
            let data = defaults.data(forKey: StorageKeys.activeDailyLimitBlocks),
            let blocks = try? JSONDecoder().decode([ActiveDailyLimitBlock].self, from: data)
        else {
            return []
        }

        return blocks
    }

    private func loadDailyLimitThresholdConfigurations() -> [DailyLimitThresholdConfiguration] {
        guard
            let defaults = UserDefaults(suiteName: StorageKeys.appGroupId),
            let data = defaults.data(forKey: StorageKeys.dailyLimitThresholdConfigurations),
            let configurations = try? JSONDecoder().decode([DailyLimitThresholdConfiguration].self, from: data)
        else {
            return []
        }

        return configurations
    }

    private func saveActiveDailyLimitBlocks(_ blocks: [ActiveDailyLimitBlock]) {
        guard let defaults = UserDefaults(suiteName: StorageKeys.appGroupId) else {
            return
        }

        if blocks.isEmpty {
            defaults.removeObject(forKey: StorageKeys.activeDailyLimitBlocks)
            defaults.synchronize()
            return
        }

        guard let data = try? JSONEncoder().encode(blocks) else {
            return
        }

        defaults.set(data, forKey: StorageKeys.activeDailyLimitBlocks)
        defaults.synchronize()
    }

    private func saveDailyLimitThresholdConfigurations(_ configs: [DailyLimitThresholdConfiguration]) {
        guard let defaults = UserDefaults(suiteName: StorageKeys.appGroupId) else {
            return
        }

        if configs.isEmpty {
            defaults.removeObject(forKey: StorageKeys.dailyLimitThresholdConfigurations)
            defaults.synchronize()
            return
        }

        guard let data = try? JSONEncoder().encode(configs) else {
            return
        }

        defaults.set(data, forKey: StorageKeys.dailyLimitThresholdConfigurations)
        defaults.synchronize()
    }

    private func currentLimitScheduleIds() -> Set<UUID> {
        Set(
            scheduleBlockingStore
                .getSchedules()
                .filter { $0.source == .limit }
                .map(\.id)
        )
    }

    private func monitoredDailyLimitIds() -> Set<UUID> {
        guard
            let defaults = UserDefaults(suiteName: StorageKeys.appGroupId),
            let rawIds = defaults.array(forKey: StorageKeys.monitoredDailyLimitIds) as? [String]
        else {
            return []
        }

        return Set(rawIds.compactMap(UUID.init(uuidString:)))
    }

    private func saveMonitoredDailyLimitIds(_ ids: Set<UUID>) {
        guard let defaults = UserDefaults(suiteName: StorageKeys.appGroupId) else {
            return
        }

        defaults.set(ids.map(\.uuidString), forKey: StorageKeys.monitoredDailyLimitIds)
        defaults.synchronize()
    }

    private func monitoredTemporaryAccessGrantIds() -> Set<UUID> {
        guard
            let defaults = UserDefaults(suiteName: StorageKeys.appGroupId),
            let rawIds = defaults.array(forKey: StorageKeys.monitoredTemporaryAccessGrantIds) as? [String]
        else {
            return []
        }

        return Set(rawIds.compactMap(UUID.init(uuidString:)))
    }

    private func saveMonitoredTemporaryAccessGrantIds(_ ids: Set<UUID>) {
        guard let defaults = UserDefaults(suiteName: StorageKeys.appGroupId) else {
            return
        }

        defaults.set(ids.map(\.uuidString), forKey: StorageKeys.monitoredTemporaryAccessGrantIds)
        defaults.synchronize()
    }

    private func syncLimitScheduleMonitoring(previousLimitScheduleIds: Set<UUID>) {
        let currentLimitSchedules = scheduleBlockingStore
            .getSchedules()
            .filter { $0.source == .limit }

        let idsToStop = previousLimitScheduleIds.union(currentLimitSchedules.map(\.id))
        if !idsToStop.isEmpty {
            let activityNames = idsToStop.map { DeviceActivityName("habit_\($0.uuidString)") }
            deviceActivityCenter.stopMonitoring(activityNames)
        }

        guard AuthorizationCenter.shared.authorizationStatus == .approved else { return }

        for schedule in currentLimitSchedules {
            registerLimitSchedule(schedule)
        }
    }

    private func syncDailyLimitMonitoring(
        previousLimitIds: Set<UUID>,
        previousConfigurations: [UUID: DailyLimitThresholdConfiguration],
        configurations: [DailyLimitThresholdConfiguration]
    ) {
        let currentLimitIds = Set(configurations.map(\.id))
        let changedOrAddedConfigurations = configurations.filter { configuration in
            guard previousLimitIds.contains(configuration.id) else { return true }
            return previousConfigurations[configuration.id] != configuration
        }
        let idsToStop = previousLimitIds.subtracting(currentLimitIds).union(
            changedOrAddedConfigurations.map { $0.id }
        )
        if !idsToStop.isEmpty {
            let activityNames = idsToStop.map(dailyLimitActivityName(for:))
            deviceActivityCenter.stopMonitoring(activityNames)
        }

        guard AuthorizationCenter.shared.authorizationStatus == .approved else {
            saveMonitoredDailyLimitIds(currentLimitIds)
            return
        }

        for configuration in changedOrAddedConfigurations {
            registerDailyLimit(configuration)
        }

        saveMonitoredDailyLimitIds(currentLimitIds)
    }

    private func syncTemporaryAccessMonitoring(
        previousGrantIds: Set<UUID>,
        grants: [TemporaryAccessGrant]
    ) {
        let currentGrantIds = Set(grants.map(\.id))
        let idsToStop = previousGrantIds.union(currentGrantIds)
        if !idsToStop.isEmpty {
            let activityNames = idsToStop.map(temporaryAccessActivityName(for:))
            deviceActivityCenter.stopMonitoring(activityNames)
        }

        guard AuthorizationCenter.shared.authorizationStatus == .approved else {
            saveMonitoredTemporaryAccessGrantIds(currentGrantIds)
            return
        }

        for grant in grants {
            registerTemporaryAccessGrant(grant)
        }

        saveMonitoredTemporaryAccessGrantIds(currentGrantIds)
    }

    private func registerLimitSchedule(_ schedule: ScheduleBlockingStore.ScheduledBlock) {
        let activityName = DeviceActivityName("habit_\(schedule.id.uuidString)")

        var startComponents = DateComponents()
        startComponents.hour = schedule.startHour
        startComponents.minute = schedule.startMinute

        var endComponents = DateComponents()
        endComponents.hour = schedule.endHour
        endComponents.minute = schedule.endMinute

        let deviceSchedule = DeviceActivitySchedule(
            intervalStart: startComponents,
            intervalEnd: endComponents,
            repeats: true,
            warningTime: DateComponents(minute: 5)
        )

        let appTokens = FamilyActivityUtils.decodeAppTokens(from: schedule.appTokens)
        let categoryTokens = FamilyActivityUtils.decodeCategoryTokens(from: schedule.categoryTokens)
        let webDomainTokens = FamilyActivityUtils.decodeWebDomainTokens(from: schedule.webDomainTokens)

        var events: [DeviceActivityEvent.Name: DeviceActivityEvent] = [:]
        if !appTokens.isEmpty || !categoryTokens.isEmpty || !webDomainTokens.isEmpty {
            let eventName = DeviceActivityEvent.Name("block_\(schedule.id.uuidString)")
            events[eventName] = DeviceActivityEvent(
                applications: appTokens,
                categories: categoryTokens,
                webDomains: webDomainTokens,
                threshold: DateComponents(second: 1)
            )
        }

        try? deviceActivityCenter.startMonitoring(activityName, during: deviceSchedule, events: events)
    }

    private func registerDailyLimit(_ configuration: DailyLimitThresholdConfiguration) {
        guard configuration.minutesPerDay > 0 else { return }

        let appTokens = FamilyActivityUtils.decodeAppTokens(from: configuration.appTokens)
        let categoryTokens = FamilyActivityUtils.decodeCategoryTokens(from: configuration.categoryTokens)
        let webDomainTokens = FamilyActivityUtils.decodeWebDomainTokens(from: configuration.webDomainTokens)
        guard !appTokens.isEmpty || !categoryTokens.isEmpty || !webDomainTokens.isEmpty else { return }

        var startComponents = DateComponents()
        startComponents.hour = 0
        startComponents.minute = 0

        var endComponents = DateComponents()
        endComponents.hour = 23
        endComponents.minute = 59

        let activityName = dailyLimitActivityName(for: configuration.id)
        let deviceSchedule = DeviceActivitySchedule(
            intervalStart: startComponents,
            intervalEnd: endComponents,
            repeats: true
        )

        let threshold = DateComponents(minute: max(configuration.minutesPerDay, 1))
        let eventName = DeviceActivityEvent.Name("daily_limit_\(configuration.id.uuidString)")
        let event = DeviceActivityEvent(
            applications: appTokens,
            categories: categoryTokens,
            webDomains: webDomainTokens,
            threshold: threshold
        )

        try? deviceActivityCenter.startMonitoring(
            activityName,
            during: deviceSchedule,
            events: [eventName: event]
        )
    }

    private func registerTemporaryAccessGrant(_ grant: TemporaryAccessGrant) {
        guard grant.expiry > .now else { return }

        let activityName = temporaryAccessActivityName(for: grant.id)
        let calendar = Calendar.current

        let startDate = Date.now
        let startComponents = calendar.dateComponents(
            [.year, .month, .day, .hour, .minute, .second],
            from: startDate
        )
        let endComponents = calendar.dateComponents(
            [.year, .month, .day, .hour, .minute, .second],
            from: grant.expiry
        )

        let deviceSchedule = DeviceActivitySchedule(
            intervalStart: startComponents,
            intervalEnd: endComponents,
            repeats: false
        )

        try? deviceActivityCenter.startMonitoring(activityName, during: deviceSchedule)
    }

    private func removeLimitSchedule(id: UUID) {
        var schedules = scheduleBlockingStore.getSchedules()
        schedules.removeAll { $0.id == id && $0.source == .limit }
        scheduleBlockingStore.saveSchedules(schedules)
    }

    private func dailyLimitActivityName(for id: UUID) -> DeviceActivityName {
        DeviceActivityName("daily_limit_\(id.uuidString)")
    }

    private func temporaryAccessActivityName(for id: UUID) -> DeviceActivityName {
        DeviceActivityName("temporary_access_\(id.uuidString)")
    }
}
