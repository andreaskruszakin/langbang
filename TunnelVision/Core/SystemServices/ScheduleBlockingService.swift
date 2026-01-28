import Foundation
import DeviceActivity
import FamilyControls
import ManagedSettings
import UserNotifications

@MainActor
public protocol ScheduleBlockingService: AnyObject {
    func refreshSchedules() async
    func clearAllSchedules()
    func removeSchedule(habitId: UUID)
}

/// Core implementation of the ScheduleBlockingService protocol.
/// Manages system-driven schedule blocking via DeviceActivityCenter.
@MainActor
public final class ScheduleBlockingServiceImpl: ScheduleBlockingService {
    private let center: DeviceActivityCenter
    private let store: ScheduleBlockingStore
    private let habitRepository: HabitRepositoryProtocol
    private let authStore: AuthStore
    private let tokenService: FamilyTokenService
    private let notificationCenter: UNUserNotificationCenter
    private let shieldRepository: ShieldRepository
    private let focusOrchestrator: FocusOrchestrator
    
    public init(
        center: DeviceActivityCenter = DeviceActivityCenter(),
        store: ScheduleBlockingStore = .shared,
        tokenService: FamilyTokenService = FamilyTokenService(),
        notificationCenter: UNUserNotificationCenter = .current(),
        habitRepository: HabitRepositoryProtocol,
        authStore: AuthStore,
        shieldRepository: ShieldRepository,
        focusOrchestrator: FocusOrchestrator
    ) {
        self.center = center
        self.store = store
        self.tokenService = tokenService
        self.notificationCenter = notificationCenter
        self.habitRepository = habitRepository
        self.authStore = authStore
        self.shieldRepository = shieldRepository
        self.focusOrchestrator = focusOrchestrator
        
        // Ensure store is enabled
        store.isEnabled = true
    }
    
    // MARK: - ScheduleBlockingService
    
    /// Syncs all scheduled habits to DeviceActivityCenter and notifies Orchestrator.
    public func refreshSchedules() async {
        do {
            let schedules = try await buildSchedulesFromHabits()
            
            // Save to shared store for monitor extension
            store.saveSchedules(schedules)
            
            // Register with DeviceActivityCenter
            await registerDeviceActivities(schedules)
            
            // Sync active sessions with Orchestrator
            let activeSchedules = store.getActiveSchedules()
            await syncActiveSessions(activeSchedules)
            
            // Schedule daily start-time notifications
            await scheduleNotifications(for: schedules)
            
            #if DEBUG
            print("📅 [ScheduleBlockingService] Synced \(schedules.count) schedules")
            #endif
        } catch {
            #if DEBUG
            print("⚠️ [ScheduleBlockingService] Sync failed: \(error)")
            #endif
        }
    }
    
    /// Clears all registered schedules
    public func clearAllSchedules() {
        center.stopMonitoring()
        store.clearAll()
        // Notify orchestrator that schedules are gone
        focusOrchestrator.send(.syncSchedules([]))
    }
    
    /// Removes schedule for a specific habit
    public func removeSchedule(habitId: UUID) {
        let activityName = DeviceActivityName("habit_\(habitId.uuidString)")
        center.stopMonitoring([activityName])
        store.removeSchedule(habitId: habitId)
        
        // Refresh orchestrator state
        let activeSchedules = store.getActiveSchedules()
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
        guard let userId = authStore.currentUser?.id else { return [] }
        let habitsWithBlocks = try await habitRepository.fetchHabitsWithBlocks(userId: userId)
        
        return habitsWithBlocks.compactMap { (habit: Habit, blocks: [HabitBlock]) -> ScheduleBlockingStore.ScheduledBlock? in
            guard habit.habitType == HabitType.schedule,
                  let schedule = habit.schedule,
                  !blocks.isEmpty else {
                return nil
            }
            
            let appTokens = blocks.filter { $0.itemType == "app" }.flatMap { $0.identifiers }
            let categoryTokens = blocks.filter { $0.itemType == "category" }.flatMap { $0.identifiers }
            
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
                categoryTokens: categoryTokens
            )
        }
    }
    
    private func registerDeviceActivities(_ schedules: [ScheduleBlockingStore.ScheduledBlock]) async {
        guard AuthorizationCenter.shared.authorizationStatus == .approved else { return }
        center.stopMonitoring()
        
        for schedule in schedules {
            let activityName = DeviceActivityName("habit_\(schedule.id.uuidString)")
            
            var startComponents = DateComponents(); startComponents.hour = schedule.startHour; startComponents.minute = schedule.startMinute
            var endComponents = DateComponents(); endComponents.hour = schedule.endHour; endComponents.minute = schedule.endMinute
            
            let deviceSchedule = DeviceActivitySchedule(intervalStart: startComponents, intervalEnd: endComponents, repeats: true, warningTime: DateComponents(minute: 5))
            
            let appTokens = tokenService.decodeAppTokens(from: schedule.appTokens)
            let categoryTokens = tokenService.decodeCategoryTokens(from: schedule.categoryTokens)
            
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
