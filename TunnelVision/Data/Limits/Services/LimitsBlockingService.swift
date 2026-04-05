import Foundation

/// Coordinates Screen Time blocking for the Limits feature.
/// Converts limits data into FocusSession/ScheduledBlock objects and
/// delegates to the existing FocusOrchestrator and ScheduleBlockingStore.
@MainActor
public final class LimitsBlockingService {
    private let limitsRepository: LimitsRepositoryProtocol
    private let focusOrchestrator: FocusServiceProtocol
    private let scheduleBlockingStore: ScheduleBlockingStore
    private let sessionProvider: AuthSessionProviding

    public init(
        limitsRepository: LimitsRepositoryProtocol,
        focusOrchestrator: FocusServiceProtocol,
        scheduleBlockingStore: ScheduleBlockingStore,
        sessionProvider: AuthSessionProviding
    ) {
        self.limitsRepository = limitsRepository
        self.focusOrchestrator = focusOrchestrator
        self.scheduleBlockingStore = scheduleBlockingStore
        self.sessionProvider = sessionProvider
    }

    // MARK: - Public API

    /// Refreshes all limits-based blocking. Call on app launch and after limits changes.
    public func refreshBlocking() async {
        guard let userId = sessionProvider.getCurrentSession()?.userId else { return }

        do {
            async let blockedApps = limitsRepository.fetchAlwaysBlockedApps(userId: userId)
            async let schedules = limitsRepository.fetchFocusSchedules(userId: userId)

            let (blocked, focusSchedules) = try await (blockedApps, schedules)

            applyAlwaysBlockedApps(blocked)
            applyFocusSchedules(focusSchedules)
        } catch {
            #if DEBUG
            print("⚠️ [LimitsBlockingService] Failed to refresh blocking: \(error)")
            #endif
        }
    }

    /// Activates blocking for a newly created always-blocked app immediately.
    public func activateAlwaysBlocked(_ app: BlockedAppInfo) {
        let session = makeFocusSession(
            id: app.id,
            name: app.appName,
            emoji: "🚫",
            appTokens: app.appTokens,
            categoryTokens: app.categoryTokens,
            expiry: nil
        )
        guard session.appTokens.isEmpty == false || session.categoryTokens.isEmpty == false else { return }
        focusOrchestrator.send(.start(session))
    }

    /// Removes blocking for a removed always-blocked app.
    public func deactivateAlwaysBlocked(id: UUID) {
        focusOrchestrator.send(.stop(id: id))
    }

    /// Activates a newly created focus schedule.
    public func activateFocusSchedule(_ schedule: FocusSchedule) {
        let block = makeScheduledBlock(from: schedule)
        guard block.appTokens.isEmpty == false || block.categoryTokens.isEmpty == false else { return }
        scheduleBlockingStore.upsertSchedule(block)

        // If currently in the active window, start blocking now
        if scheduleBlockingStore.isScheduleActive(block) {
            let session = makeFocusSessionFromSchedule(schedule)
            focusOrchestrator.send(.start(session))
        }
    }

    /// Removes a focus schedule from blocking.
    public func deactivateFocusSchedule(id: UUID) {
        focusOrchestrator.send(.stop(id: id))
        var schedules = scheduleBlockingStore.getSchedules()
        schedules.removeAll { $0.id == id }
        scheduleBlockingStore.saveSchedules(schedules)
    }

    // MARK: - Private

    private func applyAlwaysBlockedApps(_ apps: [BlockedAppInfo]) {
        var sessions: [FocusSession] = []
        for app in apps {
            let session = makeFocusSession(
                id: app.id,
                name: app.appName,
                emoji: "🚫",
                appTokens: app.appTokens,
                categoryTokens: app.categoryTokens,
                expiry: nil
            )
            if !session.appTokens.isEmpty || !session.categoryTokens.isEmpty {
                sessions.append(session)
            }
        }

        // Start each always-blocked session
        for session in sessions {
            focusOrchestrator.send(.start(session))
        }
    }

    private func applyFocusSchedules(_ schedules: [FocusSchedule]) {
        let activeSchedules = schedules.filter(\.isActive)
        let blocks = activeSchedules.map { makeScheduledBlock(from: $0) }
            .filter { !$0.appTokens.isEmpty || !$0.categoryTokens.isEmpty }

        // Merge with existing habit-based schedules (don't overwrite them)
        var existingSchedules = scheduleBlockingStore.getSchedules()
        // Remove old limits-based schedules (re-add fresh)
        let limitsScheduleIds = Set(blocks.map(\.id))
        existingSchedules.removeAll { limitsScheduleIds.contains($0.id) }
        existingSchedules.append(contentsOf: blocks)
        scheduleBlockingStore.saveSchedules(existingSchedules)

        // For schedules currently in their active window, start blocking now
        for schedule in activeSchedules {
            let block = makeScheduledBlock(from: schedule)
            if scheduleBlockingStore.isScheduleActive(block) {
                let session = makeFocusSessionFromSchedule(schedule)
                focusOrchestrator.send(.start(session))
            }
        }
    }

    private func makeFocusSession(
        id: UUID, name: String, emoji: String,
        appTokens: [String], categoryTokens: [String],
        expiry: Date?
    ) -> FocusSession {
        FocusSession(
            id: id,
            name: name,
            emoji: emoji,
            type: expiry != nil ? .timer : .schedule,
            expiry: expiry,
            appTokens: appTokens.compactMap { Data(base64Encoded: $0) },
            categoryTokens: categoryTokens.compactMap { Data(base64Encoded: $0) }
        )
    }

    private func makeFocusSessionFromSchedule(_ schedule: FocusSchedule) -> FocusSession {
        let allAppTokens = schedule.blockedApps.flatMap(\.appTokens)
        let allCategoryTokens = schedule.blockedApps.flatMap(\.categoryTokens)
        return makeFocusSession(
            id: schedule.id,
            name: schedule.name,
            emoji: schedule.emoji.isEmpty ? "🔒" : schedule.emoji,
            appTokens: allAppTokens,
            categoryTokens: allCategoryTokens,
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
            categoryTokens: schedule.blockedApps.flatMap(\.categoryTokens)
        )
    }
}
