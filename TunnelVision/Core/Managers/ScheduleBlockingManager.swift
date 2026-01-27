import Foundation
import DeviceActivity
import FamilyControls
import ManagedSettings
import UserNotifications
import Observation

/// Manages system-driven schedule blocking via DeviceActivityCenter.
/// Syncs scheduled habit windows to the DeviceActivityMonitor extension.
/// Also schedules daily start-time reminders for scheduled habits.
@MainActor
@Observable
final class ScheduleBlockingManager {
    private(set) var registeredSchedules: Int = 0
    
    // Dependencies
    private let center: DeviceActivityCenter
    private let store: ScheduleBlockingStore
    private let habitRepository: HabitRepositoryProtocol
    private let authStore: AuthStore
    private let tokenService: FamilyTokenService
    private let managedStore: ManagedSettingsStore
    private let notificationCenter: UNUserNotificationCenter
    private let shieldRepository: ShieldRepository
    private let persistedTimerRepository: PersistedTimerRepository
    
    init(
        center: DeviceActivityCenter = DeviceActivityCenter(),
        store: ScheduleBlockingStore = .shared,
        tokenService: FamilyTokenService = FamilyTokenService(),
        managedStore: ManagedSettingsStore = ManagedSettingsStore(),
        notificationCenter: UNUserNotificationCenter = .current(),
        shieldRepository: ShieldRepository,
        persistedTimerRepository: PersistedTimerRepository,
        habitRepository: HabitRepositoryProtocol,
        authStore: AuthStore
    ) {
        self.center = center
        self.store = store
        self.tokenService = tokenService
        self.managedStore = managedStore
        self.notificationCenter = notificationCenter
        self.shieldRepository = shieldRepository
        self.persistedTimerRepository = persistedTimerRepository
        self.habitRepository = habitRepository
        self.authStore = authStore
        
        // Always enabled
        store.isEnabled = true
    }
    
    // MARK: - Public API
    
    /// Syncs all scheduled habits to DeviceActivityCenter and schedules notifications.
    func syncSchedules() async {
        do {
            let schedules = try await buildSchedulesFromHabits()
            
            // Save to shared store for monitor extension
            store.saveSchedules(schedules)
            
            // Register with DeviceActivityCenter
            await registerDeviceActivities(schedules)
            
            // Apply shields immediately if any schedule is currently active
            let activeSchedules = store.getActiveSchedules()
            if !activeSchedules.isEmpty {
                await applyMergedShields(activeSchedules: activeSchedules)
                if let first = activeSchedules.first {
                    shieldRepository.setActiveHabit(first.habitName, emoji: first.habitEmoji)
                }
            }
            
            // Schedule daily start-time notifications
            await scheduleNotifications(for: schedules)
            
            let isAuthorized = AuthorizationCenter.shared.authorizationStatus == .approved
            registeredSchedules = isAuthorized ? schedules.count : 0
            
            #if DEBUG
            print("📅 [ScheduleBlockingManager] Synced \(schedules.count) schedules")
            #endif
        } catch {
            #if DEBUG
            print("⚠️ [ScheduleBlockingManager] Sync failed: \(error)")
            #endif
        }
    }
    
    /// Clears all registered schedules
    func clearAllSchedules() {
        center.stopMonitoring()
        store.clearAll()
        registeredSchedules = 0
        
        let hasActiveTimers = !persistedTimerRepository.getValidActiveTimers().isEmpty
        if !hasActiveTimers {
            managedStore.shield.applications = nil
            managedStore.shield.applicationCategories = nil
        }
    }
    
    /// Removes schedule for a specific habit
    func removeSchedule(habitId: UUID) {
        let activityName = DeviceActivityName("habit_\(habitId.uuidString)")
        center.stopMonitoring([activityName])
        store.removeSchedule(habitId: habitId)
        registeredSchedules = store.getSchedules().count
    }
    
    /// Checks if any schedules are currently active and applies shields if app was launched mid-window
    func reconcileOnLaunch() async {
        let activeSchedules = store.getActiveSchedules()
        let hasActiveTimers = !persistedTimerRepository.getValidActiveTimers().isEmpty
        
        if activeSchedules.isEmpty {
            if !hasActiveTimers {
                managedStore.shield.applications = nil
                managedStore.shield.applicationCategories = nil
                shieldRepository.clearContext()
            }
        } else {
            await applyMergedShields(activeSchedules: activeSchedules)
            if let first = activeSchedules.first {
                shieldRepository.setActiveHabit(first.habitName, emoji: first.habitEmoji)
            }
        }
    }
    
    // MARK: - Private Helpers
    
    private func buildSchedulesFromHabits() async throws -> [ScheduleBlockingStore.ScheduledBlock] {
        guard let userId = authStore.currentUser?.id else {
            return []
        }

        let habitsWithBlocks = try await habitRepository.fetchHabitsWithBlocks(userId: userId)
        
        return habitsWithBlocks.compactMap { (habit: Habit, blocks: [HabitBlock]) -> ScheduleBlockingStore.ScheduledBlock? in
            // Only process schedule-type habits with valid schedules and blocks
            guard habit.habitType == HabitType.schedule,
                  let schedule = habit.schedule,
                  !blocks.isEmpty else {
                return nil
            }
            
            let appTokens = blocks
                .filter { $0.itemType == "app" }
                .flatMap { $0.identifiers }
            
            let categoryTokens = blocks
                .filter { $0.itemType == "category" }
                .flatMap { $0.identifiers }
            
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
            
            let appTokens = tokenService.decodeAppTokens(from: schedule.appTokens)
            let categoryTokens = tokenService.decodeCategoryTokens(from: schedule.categoryTokens)
            
            var events: [DeviceActivityEvent.Name: DeviceActivityEvent] = [:]
            if !appTokens.isEmpty || !categoryTokens.isEmpty {
                let eventName = DeviceActivityEvent.Name("block_\(schedule.id.uuidString)")
                let event = DeviceActivityEvent(
                    applications: appTokens,
                    categories: categoryTokens,
                    webDomains: [],
                    threshold: DateComponents(second: 1)
                )
                events[eventName] = event
            }
            
            do {
                try center.startMonitoring(activityName, during: deviceSchedule, events: events)
            } catch {
                #if DEBUG
                print("⚠️ [ScheduleBlockingManager] Failed to register \(activityName.rawValue): \(error)")
                #endif
            }
        }
    }
    
    private func applyMergedShields(activeSchedules: [ScheduleBlockingStore.ScheduledBlock]) async {
        var appTokens = Set<ApplicationToken>()
        var categoryTokens = Set<ActivityCategoryToken>()

        for schedule in activeSchedules {
            appTokens.formUnion(tokenService.decodeAppTokens(from: schedule.appTokens))
            categoryTokens.formUnion(tokenService.decodeCategoryTokens(from: schedule.categoryTokens))
        }

        let timerTokens = activeTimerTokens()
        appTokens.formUnion(timerTokens.appTokens)
        categoryTokens.formUnion(timerTokens.categoryTokens)
        
        managedStore.shield.applications = appTokens.isEmpty ? nil : appTokens
        managedStore.shield.applicationCategories = categoryTokens.isEmpty ? nil : .specific(categoryTokens)
    }

    private func activeTimerTokens() -> (appTokens: Set<ApplicationToken>, categoryTokens: Set<ActivityCategoryToken>) {
        let timers = persistedTimerRepository.getValidActiveTimers()
        guard !timers.isEmpty else { return ([], []) }
        var appTokens = Set<ApplicationToken>()
        var categoryTokens = Set<ActivityCategoryToken>()
        
        for timer in timers {
            appTokens.formUnion(tokenService.decodeAppTokens(from: timer.appTokens))
            categoryTokens.formUnion(tokenService.decodeCategoryTokens(from: timer.categoryTokens))
        }
        
        return (appTokens, categoryTokens)
    }
    
    // MARK: - Notifications
    
    private func scheduleNotifications(for schedules: [ScheduleBlockingStore.ScheduledBlock]) async {
        await cancelAllScheduleNotifications()
        
        for schedule in schedules {
            let content = UNMutableNotificationContent()
            content.title = "🔒 \(schedule.habitName) starting"
            content.body = "Your focus session is beginning. Apps will be blocked."
            content.sound = .default
            content.categoryIdentifier = "SCHEDULE_HABIT_START"
            
            for day in schedule.recurrenceDays {
                // Convert from our format (1=Mon...7=Sun) to iOS format (1=Sun...7=Sat)
                let iosWeekday = (day % 7) + 1
                
                var dateComponents = DateComponents()
                dateComponents.weekday = iosWeekday
                dateComponents.hour = schedule.startHour
                dateComponents.minute = schedule.startMinute
                
                let trigger = UNCalendarNotificationTrigger(dateMatching: dateComponents, repeats: true)
                let identifier = "schedule_\(schedule.id.uuidString)_\(day)"
                let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
                
                try? await notificationCenter.add(request)
            }
        }
    }
    
    private func cancelAllScheduleNotifications() async {
        let requests = await notificationCenter.pendingNotificationRequests()
        let scheduleIds = requests
            .filter { $0.identifier.hasPrefix("schedule_") }
            .map { $0.identifier }
        
        if !scheduleIds.isEmpty {
            notificationCenter.removePendingNotificationRequests(withIdentifiers: scheduleIds)
        }
    }
    
    func cancelNotifications(habitId: UUID) {
        Task {
            let requests = await notificationCenter.pendingNotificationRequests()
            let habitIds = requests
                .filter { $0.identifier.hasPrefix("schedule_\(habitId.uuidString)") }
                .map { $0.identifier }
            
            if !habitIds.isEmpty {
                notificationCenter.removePendingNotificationRequests(withIdentifiers: habitIds)
            }
        }
    }
}
