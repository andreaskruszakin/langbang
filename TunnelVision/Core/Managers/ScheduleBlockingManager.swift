import Foundation
import DeviceActivity
import FamilyControls
import ManagedSettings
import UserNotifications

/// Manages system-driven schedule blocking via DeviceActivityCenter.
/// Syncs scheduled habit windows to the DeviceActivityMonitor extension.
/// Also schedules daily start-time reminders for scheduled habits.
/// Always enabled - no user toggle.
@MainActor
final class ScheduleBlockingManager: ObservableObject {
    static let shared = ScheduleBlockingManager()
    
    @Published private(set) var registeredSchedules: Int = 0
    
    private let center = DeviceActivityCenter()
    private let store = ScheduleBlockingStore.shared
    private let blockConfigService: HabitBlockConfigService
    private let managedStore = ManagedSettingsStore()
    private let notificationCenter = UNUserNotificationCenter.current()
    
    private init() {
        self.blockConfigService = SupabaseManager.shared.blockConfigService
        // Always enabled
        store.isEnabled = true
    }
    
    // MARK: - Public API
    
    /// Syncs all scheduled habits to DeviceActivityCenter and schedules notifications.
    /// Call on app launch and when habits change.
    func syncSchedules() async {
        do {
            let schedules = try await buildSchedulesFromHabits()
            
            // Save to shared store for monitor extension
            store.saveSchedules(schedules)
            
            // Register with DeviceActivityCenter
            await registerDeviceActivities(schedules)
            
            // IMPORTANT: Apply shields immediately if any schedule is currently active
            // This ensures blocking works even if the extension callback didn't fire
            let activeSchedules = store.getActiveSchedules()
            if !activeSchedules.isEmpty {
                for active in activeSchedules {
                    await applyShields(from: active)
                }
                if let first = activeSchedules.first {
                    ShieldContextStore.shared.setActiveHabit(first.habitName, emoji: first.habitEmoji)
                }
                #if DEBUG
                print("🛡️ [ScheduleBlockingManager] Applied shields immediately for \(activeSchedules.count) active schedule(s)")
                #endif
            }
            
            // Schedule daily start-time notifications
            await scheduleNotifications(for: schedules)
            
            registeredSchedules = schedules.count
            
            #if DEBUG
            print("📅 [ScheduleBlockingManager] Synced \(schedules.count) schedules")
            debugPrintRegisteredActivities()
            #endif
        } catch {
            #if DEBUG
            print("⚠️ [ScheduleBlockingManager] Sync failed: \(error)")
            #endif
        }
    }
    
    #if DEBUG
    /// Debug helper to see what's registered
    private func debugPrintRegisteredActivities() {
        let activities = center.activities
        print("📊 [Debug] Currently monitored activities: \(activities.count)")
        for activity in activities {
            print("   → \(activity.rawValue)")
        }
        
        let storedSchedules = store.getSchedules()
        print("📊 [Debug] Stored schedules: \(storedSchedules.count)")
        for s in storedSchedules {
            print("   → \(s.habitName): \(s.startHour):\(String(format: "%02d", s.startMinute)) - \(s.endHour):\(String(format: "%02d", s.endMinute))")
            print("     Apps: \(s.appTokens.count), Categories: \(s.categoryTokens.count)")
        }
    }
    
    /// Debug: Read the monitor extension's debug log
    func readExtensionDebugLog() -> String {
        guard let containerURL = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: "group.com.davidpukha.TunnelVision") else {
            return "ERROR: Cannot access App Group container"
        }
        let logURL = containerURL.appendingPathComponent("monitor_debug.log")
        
        guard let content = try? String(contentsOf: logURL, encoding: .utf8) else {
            return "No extension log found (extension hasn't run yet)"
        }
        return content
    }
    
    /// Debug: Print extension log to console
    func printExtensionLog() {
        print("📋 === Monitor Extension Debug Log ===")
        print(readExtensionDebugLog())
        print("📋 === End Log ===")
    }
    #endif
    
    /// Clears all registered schedules
    func clearAllSchedules() {
        center.stopMonitoring()
        store.clearAll()
        registeredSchedules = 0
        
        // ⚠️ Only clear shields if no timer blocking is active
        let hasActiveTimers = !ShieldContextStore.shared.getValidActiveTimers().isEmpty
        if !hasActiveTimers {
        managedStore.shield.applications = nil
        managedStore.shield.applicationCategories = nil
        }
        
        #if DEBUG
        print("📅 [ScheduleBlockingManager] Cleared all schedules (preserved timer shields: \(hasActiveTimers))")
        #endif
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
        #if DEBUG
        printExtensionLog()
        #endif
        
        let activeSchedules = store.getActiveSchedules()
        
        // ✅ Check if there are any persisted active timers BEFORE clearing shields
        let hasActiveTimers = !ShieldContextStore.shared.getValidActiveTimers().isEmpty
        
        if activeSchedules.isEmpty {
            // No active schedule windows
            // ⚠️ CRITICAL: Only clear shields if NO timer blocking is active!
            // Timer and schedule blocking now share the same DEFAULT store
            if !hasActiveTimers {
            managedStore.shield.applications = nil
            managedStore.shield.applicationCategories = nil
            ShieldContextStore.shared.clearContext()
                
                #if DEBUG
                print("📅 [ScheduleBlockingManager] No active schedules or timers, cleared all shields")
                #endif
            } else {
                #if DEBUG
                print("📅 [ScheduleBlockingManager] No active schedules, but timer blocking is active - preserving shields")
                #endif
            }
        } else {
            // Active window(s) - apply shields
            for schedule in activeSchedules {
                await applyShields(from: schedule)
            }
            
            if let first = activeSchedules.first {
                ShieldContextStore.shared.setActiveHabit(first.habitName, emoji: first.habitEmoji)
            }
        }
        
        #if DEBUG
        print("📅 [ScheduleBlockingManager] Reconciled on launch: \(activeSchedules.count) active schedules, hasActiveTimers=\(hasActiveTimers)")
        #endif
    }
    
    // MARK: - Private Helpers
    
    private struct ScheduleHabitRow: Decodable {
        let id: UUID
        let title: String?
        let emoji: String?
        let habit_type: String?
        let vision_group_id: UUID?
    }
    
    private func buildSchedulesFromHabits() async throws -> [ScheduleBlockingStore.ScheduledBlock] {
        // Fetch all habits for current user with vision_group_id
        guard let userId = AuthStore.shared.currentUser?.id else {
            #if DEBUG
            print("⚠️ [ScheduleBlockingManager] No current user, skipping schedule build")
            #endif
            return []
        }
        
        let res = try await SupabaseManager.shared.client
            .from("habits")
            .select("id,title,emoji,habit_type,vision_group_id")
            .eq("user_id", value: userId.uuidString)
            .eq("habit_type", value: "schedule")
            .execute()
        
        let habits = try JSONDecoder.tv().decode([ScheduleHabitRow].self, from: res.data)
        
        #if DEBUG
        print("📅 [ScheduleBlockingManager] Found \(habits.count) schedule habits to process")
        #endif
        
        var schedules: [ScheduleBlockingStore.ScheduledBlock] = []
        
        for habit in habits {
            #if DEBUG
            print("   📋 Processing: \(habit.title ?? "Untitled") (id: \(habit.id))")
            #endif
            
            // Fetch schedule window
            guard let window = try? await fetchScheduleWindow(habitId: habit.id) else {
                #if DEBUG
                print("      ⏭️ Skipped: no schedule window")
                #endif
                continue
            }
            
            // Fetch habit-level blocks (apps to block)
            let payloads = try await blockConfigService.fetchBlocks(for: habit.id)
            guard !payloads.isEmpty else {
                #if DEBUG
                print("      ⏭️ Skipped: no blocks configured")
                #endif
                continue
            }
            
            // Extract token data
            let appTokens = payloads
                .filter { $0.itemType == .app }
                .flatMap { $0.identifiers }
            let categoryTokens = payloads
                .filter { $0.itemType == .category }
                .flatMap { $0.identifiers }
            
            // Fetch recurrence days
            let recurrenceDays = try await fetchRecurrenceDays(habitId: habit.id)
            
            let habitName = habit.title ?? "Focus Session"
            let habitEmoji = habit.emoji ?? "🎯"
            
            let block = ScheduleBlockingStore.ScheduledBlock(
                id: habit.id,
                habitName: habitName,
                habitEmoji: habitEmoji,
                visionGroupId: habit.vision_group_id,
                startHour: window.fromHour,
                startMinute: window.fromMinute,
                endHour: window.toHour,
                endMinute: window.toMinute,
                recurrenceDays: recurrenceDays,
                appTokens: appTokens,
                categoryTokens: categoryTokens
            )
            
            #if DEBUG
            print("      ✅ Added: \(habitName) (\(window.fromHour):\(String(format: "%02d", window.fromMinute)) - \(window.toHour):\(String(format: "%02d", window.toMinute))) apps=\(appTokens.count)")
            #endif
            
            schedules.append(block)
        }
        
        return schedules
    }
    
    private struct ScheduleWindow {
        let fromHour: Int
        let fromMinute: Int
        let toHour: Int
        let toMinute: Int
    }
    
    private func fetchScheduleWindow(habitId: UUID) async throws -> ScheduleWindow? {
        struct Row: Decodable { let from_time: String; let to_time: String }
        
        let res = try await SupabaseManager.shared.client
            .from("habit_schedule")
            .select("from_time,to_time")
            .eq("habit_id", value: habitId.uuidString)
            .limit(1)
            .execute()
        
        guard let row = try? JSONDecoder.tv().decode([Row].self, from: res.data).first else {
            return nil
        }
        
        // Parse "HH:MM:SS" format
        let fromParts = row.from_time.split(separator: ":").compactMap { Int($0) }
        let toParts = row.to_time.split(separator: ":").compactMap { Int($0) }
        
        guard fromParts.count >= 2, toParts.count >= 2 else { return nil }
        
        return ScheduleWindow(
            fromHour: fromParts[0],
            fromMinute: fromParts[1],
            toHour: toParts[0],
            toMinute: toParts[1]
        )
    }
    
    private func fetchRecurrenceDays(habitId: UUID) async throws -> Set<Int> {
        struct Row: Decodable { let dow: Int }
        
        let res = try await SupabaseManager.shared.client
            .from("habit_recurrence_days")  // Correct table name
            .select("dow")                   // Correct column name
            .eq("habit_id", value: habitId.uuidString)
            .execute()
        
        let rows = (try? JSONDecoder.tv().decode([Row].self, from: res.data)) ?? []
        
        if rows.isEmpty {
            // Default to all days if no recurrence set
            return Set(1...7)
        }
        
        return Set(rows.map { $0.dow })
    }
    
    private func registerDeviceActivities(_ schedules: [ScheduleBlockingStore.ScheduledBlock]) async {
        // Check authorization first
        let authStatus = AuthorizationCenter.shared.authorizationStatus
        guard authStatus == .approved else {
            #if DEBUG
            print("⚠️ [ScheduleBlockingManager] Screen Time not authorized: \(authStatus)")
            #endif
            return
        }
        
        // Stop all existing monitoring first
        center.stopMonitoring()
        
        #if DEBUG
        print("📅 [ScheduleBlockingManager] Registering \(schedules.count) device activities...")
        #endif
        
        for schedule in schedules {
            let activityName = DeviceActivityName("habit_\(schedule.id.uuidString)")
            
            // Create schedule components - just hour and minute for daily repeat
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
                warningTime: DateComponents(minute: 5) // Add 5-minute warning
            )
            
            // Build events with usage thresholds for the apps to block
            var events: [DeviceActivityEvent.Name: DeviceActivityEvent] = [:]
            
            // Decode app tokens
            var appTokens = Set<ApplicationToken>()
            for base64 in schedule.appTokens {
                guard let data = Data(base64Encoded: base64),
                      let token = try? JSONDecoder().decode(ApplicationToken.self, from: data) else {
                    #if DEBUG
                    print("⚠️ Failed to decode app token")
                    #endif
                    continue
                }
                appTokens.insert(token)
            }
            
            var categoryTokens = Set<ActivityCategoryToken>()
            for base64 in schedule.categoryTokens {
                guard let data = Data(base64Encoded: base64),
                      let token = try? JSONDecoder().decode(ActivityCategoryToken.self, from: data) else {
                    #if DEBUG
                    print("⚠️ Failed to decode category token")
                    #endif
                    continue
                }
                categoryTokens.insert(token)
            }
            
            #if DEBUG
            print("   📱 \(schedule.habitName): \(appTokens.count) apps, \(categoryTokens.count) categories")
            #endif
            
            // Create threshold event - triggers when blocked apps are used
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
                #if DEBUG
                print("✅ Registered: \(schedule.habitName) (\(schedule.startHour):\(String(format: "%02d", schedule.startMinute)) - \(schedule.endHour):\(String(format: "%02d", schedule.endMinute)))")
                #endif
            } catch {
                #if DEBUG
                print("❌ Failed to register \(schedule.habitName): \(error.localizedDescription)")
                #endif
            }
        }
        
        #if DEBUG
        // Verify registration
        let registered = center.activities
        print("📊 Activities now registered: \(registered.count)")
        for act in registered {
            print("   → \(act.rawValue)")
        }
        #endif
    }
    
    private func applyShields(from schedule: ScheduleBlockingStore.ScheduledBlock) async {
        // Decode app tokens
        var appTokens = Set<ApplicationToken>()
        for base64 in schedule.appTokens {
            guard let data = Data(base64Encoded: base64),
                  let token = try? JSONDecoder().decode(ApplicationToken.self, from: data) else { continue }
            appTokens.insert(token)
        }
        
        // Decode category tokens
        var categoryTokens = Set<ActivityCategoryToken>()
        for base64 in schedule.categoryTokens {
            guard let data = Data(base64Encoded: base64),
                  let token = try? JSONDecoder().decode(ActivityCategoryToken.self, from: data) else { continue }
            categoryTokens.insert(token)
        }
        
        if !appTokens.isEmpty {
            managedStore.shield.applications = appTokens
        }
        if !categoryTokens.isEmpty {
            managedStore.shield.applicationCategories = .specific(categoryTokens)
        }
        
        #if DEBUG
        print("🛡️ [ScheduleBlockingManager] Applied shields: \(appTokens.count) apps, \(categoryTokens.count) categories")
        #endif
    }
    
    // MARK: - Notifications
    
    /// Schedules daily start-time notifications for scheduled habits
    private func scheduleNotifications(for schedules: [ScheduleBlockingStore.ScheduledBlock]) async {
        // First cancel existing schedule notifications
        cancelAllScheduleNotifications()
        
        for schedule in schedules {
            // Build notification content
            let content = UNMutableNotificationContent()
            content.title = "🔒 \(schedule.habitName) starting"
            content.body = "Your focus session is beginning. Apps will be blocked."
            content.sound = .default
            content.categoryIdentifier = "SCHEDULE_HABIT_START"
            
            // Schedule for each recurrence day
            for day in schedule.recurrenceDays {
                // Convert from our format (1=Mon...7=Sun) to iOS format (1=Sun...7=Sat)
                let iosWeekday = (day % 7) + 1
                
                var dateComponents = DateComponents()
                dateComponents.weekday = iosWeekday
                dateComponents.hour = schedule.startHour
                dateComponents.minute = schedule.startMinute
                
                let trigger = UNCalendarNotificationTrigger(dateMatching: dateComponents, repeats: true)
                let identifier = "schedule_\(schedule.id.uuidString)_\(day)"
                
                let request = UNNotificationRequest(
                    identifier: identifier,
                    content: content,
                    trigger: trigger
                )
                
                do {
                    try await notificationCenter.add(request)
                    #if DEBUG
                    print("🔔 [ScheduleBlockingManager] Scheduled notification: \(schedule.habitName) on day \(day) at \(schedule.startHour):\(String(format: "%02d", schedule.startMinute))")
                    #endif
                } catch {
                    #if DEBUG
                    print("⚠️ [ScheduleBlockingManager] Failed to schedule notification: \(error)")
                    #endif
                }
            }
        }
    }
    
    /// Cancels all schedule-related notifications
    private func cancelAllScheduleNotifications() {
        Task {
            let requests = await notificationCenter.pendingNotificationRequests()
            let scheduleIds = requests
                .filter { $0.identifier.hasPrefix("schedule_") }
                .map { $0.identifier }
            
            if !scheduleIds.isEmpty {
                notificationCenter.removePendingNotificationRequests(withIdentifiers: scheduleIds)
                #if DEBUG
                print("🔔 [ScheduleBlockingManager] Cancelled \(scheduleIds.count) schedule notifications")
                #endif
            }
        }
    }
    
    /// Cancels notifications for a specific habit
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

