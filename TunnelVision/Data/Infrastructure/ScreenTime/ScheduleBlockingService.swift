import Foundation
import DeviceActivity
import FamilyControls
import ManagedSettings
import UserNotifications

/// Core implementation of the ScheduleBlockingServiceProtocol protocol.
/// Manages system-driven schedule blocking via DeviceActivityCenter.
@MainActor
public final class ScheduleBlockingService: ScheduleBlockingServiceProtocol {
    private let center: DeviceActivityCenter
    private let store: ScheduleBlockingStore
    private let habitRepository: HabitRepositoryProtocol
    private let authStore: AuthStore
    private let notificationCenter: UNUserNotificationCenter
    private let shieldRepository: ShieldRepositoryProtocol
    private let focusOrchestrator: FocusServiceProtocol
    
    public init(
        center: DeviceActivityCenter = DeviceActivityCenter(),
        store: ScheduleBlockingStore,
        notificationCenter: UNUserNotificationCenter = .current(),
        habitRepository: HabitRepositoryProtocol,
        authStore: AuthStore,
        shieldRepository: ShieldRepositoryProtocol,
        focusOrchestrator: FocusServiceProtocol
    ) {
        self.center = center
        self.store = store
        self.notificationCenter = notificationCenter
        self.habitRepository = habitRepository
        self.authStore = authStore
        self.shieldRepository = shieldRepository
        self.focusOrchestrator = focusOrchestrator
        
        // Ensure store is enabled
        store.isEnabled = true
    }
    
    // MARK: - ScheduleBlockingServiceProtocol
    
    /// Syncs all scheduled habits to DeviceActivityCenter and notifies Orchestrator.
    public func refreshSchedules() async {
        let previousHabitScheduleIds = Set(
            store
                .getSchedules()
                .filter { $0.source == .habit }
                .map(\.id)
        )
        let limitSchedules = store.getSchedules().filter { $0.source == .limit }

        // Limits is the only source of schedule-based app blocking. Keep limit schedules
        // in the shared store and aggressively clear any legacy habit schedules.
        store.saveSchedules(limitSchedules)

        if !previousHabitScheduleIds.isEmpty {
            let activityNames = previousHabitScheduleIds.map { DeviceActivityName("habit_\($0.uuidString)") }
            center.stopMonitoring(activityNames)
        }

        await cancelAllScheduleNotifications()
        focusOrchestrator.send(.syncSchedules([]))
    }
    
    /// Clears all registered schedules
    public func clearAllSchedules() {
        let habitSchedules = store.getSchedules().filter { $0.source == .habit }
        let habitActivityNames = habitSchedules.map { DeviceActivityName("habit_\($0.id.uuidString)") }
        if !habitActivityNames.isEmpty {
            center.stopMonitoring(habitActivityNames)
        }
        let limitSchedules = store.getSchedules().filter { $0.source == .limit }
        store.saveSchedules(limitSchedules)
        Task { await cancelAllScheduleNotifications() }
        // Notify orchestrator that schedules are gone
        focusOrchestrator.send(.syncSchedules([]))
    }
    
    /// Removes schedule for a specific habit
    public func removeSchedule(habitId: UUID) {
        let activityName = DeviceActivityName("habit_\(habitId.uuidString)")
        center.stopMonitoring([activityName])
        var schedules = store.getSchedules()
        schedules.removeAll { $0.id == habitId && $0.source == .habit }
        store.saveSchedules(schedules)
        notificationCenter.removePendingNotificationRequests(withIdentifiers: [
            "schedule_\(habitId.uuidString)_1",
            "schedule_\(habitId.uuidString)_2",
            "schedule_\(habitId.uuidString)_3",
            "schedule_\(habitId.uuidString)_4",
            "schedule_\(habitId.uuidString)_5",
            "schedule_\(habitId.uuidString)_6",
            "schedule_\(habitId.uuidString)_7"
        ])
        
        // Refresh orchestrator state
        let activeSchedules = store.getActiveSchedules().filter { $0.source == .habit }
        Task { await syncActiveSessions(activeSchedules) }
    }
    
    // MARK: - Private Helpers
    
    private func syncActiveSessions(_ activeSchedules: [ScheduleBlockingStore.ScheduledBlock]) async {
        let sessions = activeSchedules.map { schedule in
            FocusSession(
                id: schedule.id,
                name: schedule.habitName,
                emoji: schedule.habitEmoji,
                type: .schedule,
                visionGroupId: schedule.visionGroupId,
                appTokens: schedule.appTokens.compactMap { Data(base64Encoded: $0) },
                categoryTokens: schedule.categoryTokens.compactMap { Data(base64Encoded: $0) }
            )
        }
        
        focusOrchestrator.send(.syncSchedules(sessions))
        
        // Update legacy shield context for the extension to display habit name
        if let first = activeSchedules.first {
            shieldRepository.setActiveHabit(id: first.id, name: first.habitName, emoji: first.habitEmoji)
        }
    }

    private func buildSchedulesFromHabits() async throws -> [ScheduleBlockingStore.ScheduledBlock] {
        guard let userId = authStore.session?.userId else { return [] }
        let habitsWithBlocks = try await habitRepository.fetchHabitsWithBlocks(userId: userId)
        
        return habitsWithBlocks.compactMap { (habit: Habit, blocks: [HabitBlock]) -> ScheduleBlockingStore.ScheduledBlock? in
            guard habit.habitType == HabitType.schedule,
                  let schedule = habit.schedule,
                  !blocks.isEmpty else {
                return nil
            }
            
            let activeBlocks = blocks.filter { $0.active }
            guard !activeBlocks.isEmpty else { return nil }
            
            let appTokens = activeBlocks.filter { $0.itemType == "app" }.flatMap { $0.identifiers }
            let categoryTokens = activeBlocks.filter { $0.itemType == "category" }.flatMap { $0.identifiers }
            
            return ScheduleBlockingStore.ScheduledBlock(
                id: habit.id,
                habitName: habit.title,
                habitEmoji: habit.emoji,
                visionGroupId: habit.visionGroupId,
                startHour: schedule.fromTime.hour,
                startMinute: schedule.fromTime.minute,
                endHour: schedule.toTime.hour,
                endMinute: schedule.toTime.minute,
                recurrenceDays: habit.recurrence.days,
                appTokens: appTokens,
                categoryTokens: categoryTokens,
                source: .habit
            )
        }
    }
    
    private func registerDeviceActivities(
        _ schedules: [ScheduleBlockingStore.ScheduledBlock],
        previousHabitScheduleIds: Set<UUID>
    ) async {
        guard AuthorizationCenter.shared.authorizationStatus == .approved else { return }

        let currentHabitScheduleIds = Set(schedules.map(\.id))
        let idsToStop = previousHabitScheduleIds.union(currentHabitScheduleIds)
        if !idsToStop.isEmpty {
            let activityNames = idsToStop.map { DeviceActivityName("habit_\($0.uuidString)") }
            center.stopMonitoring(activityNames)
        }
        
        for schedule in schedules {
            let activityName = DeviceActivityName("habit_\(schedule.id.uuidString)")
            
            var startComponents = DateComponents(); startComponents.hour = schedule.startHour; startComponents.minute = schedule.startMinute
            var endComponents = DateComponents(); endComponents.hour = schedule.endHour; endComponents.minute = schedule.endMinute
            
            let deviceSchedule = DeviceActivitySchedule(intervalStart: startComponents, intervalEnd: endComponents, repeats: true, warningTime: DateComponents(minute: 5))
            
            let appTokens = FamilyActivityUtils.decodeAppTokens(from: schedule.appTokens)
            let categoryTokens = FamilyActivityUtils.decodeCategoryTokens(from: schedule.categoryTokens)
            
            var events: [DeviceActivityEvent.Name: DeviceActivityEvent] = [:]
            if !appTokens.isEmpty || !categoryTokens.isEmpty {
                let eventName = DeviceActivityEvent.Name("block_\(schedule.id.uuidString)")
                let event = DeviceActivityEvent(applications: appTokens, categories: categoryTokens, webDomains: [], threshold: DateComponents(second: 1))
                events[eventName] = event
            }
            
            try? center.startMonitoring(activityName, during: deviceSchedule, events: events)
        }
    }
    
    private func scheduleNotifications(for schedules: [ScheduleBlockingStore.ScheduledBlock]) async {
        await cancelAllScheduleNotifications()
        for schedule in schedules {
            let content = UNMutableNotificationContent()
            content.title = "🔒 \(schedule.habitName) starting"; content.body = "Your focus session is beginning. Apps will be blocked."
            content.sound = .default; content.categoryIdentifier = "SCHEDULE_HABIT_START"
            
            for day in schedule.recurrenceDays {
                let iosWeekday = (day % 7) + 1
                var dc = DateComponents(); dc.weekday = iosWeekday; dc.hour = schedule.startHour; dc.minute = schedule.startMinute
                let request = UNNotificationRequest(identifier: "schedule_\(schedule.id.uuidString)_\(day)", content: content, trigger: UNCalendarNotificationTrigger(dateMatching: dc, repeats: true))
                try? await notificationCenter.add(request)
            }
        }
    }
    
    private func cancelAllScheduleNotifications() async {
        let requests = await notificationCenter.pendingNotificationRequests()
        let ids = requests.filter { $0.identifier.hasPrefix("schedule_") }.map { $0.identifier }
        if !ids.isEmpty { notificationCenter.removePendingNotificationRequests(withIdentifiers: ids) }
    }
}
