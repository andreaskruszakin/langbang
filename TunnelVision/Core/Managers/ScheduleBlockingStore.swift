import Foundation

/// Shared storage for scheduled habit blocking data.
/// Uses App Group UserDefaults for cross-process communication between app and DeviceActivityMonitor extension.
final class ScheduleBlockingStore {
    static let shared = ScheduleBlockingStore()
    
    // MARK: - Constants
    
    private static let schedulesKey = "scheduledHabitBlocks"
    private static let enabledKey = "scheduleBlockingEnabled"
    
    // MARK: - Data Model
    
    /// Represents a scheduled habit blocking window
    struct ScheduledBlock: Codable, Equatable, Identifiable {
        let id: UUID // habitId
        let habitName: String
        let habitEmoji: String
        /// Vision group ID (optional, kept for informational purposes)
        let visionGroupId: UUID?
        let startHour: Int
        let startMinute: Int
        let endHour: Int
        let endMinute: Int
        /// Days of week (1 = Monday, 7 = Sunday in our app domain) on which this schedule is active
        /// Note: DeviceActivityMonitor uses 1=Sunday, 7=Saturday. We must reconcile.
        let recurrenceDays: Set<Int>
        /// Encoded app/category tokens as base64 strings
        let appTokens: [String]
        let categoryTokens: [String]
    }
    
    // MARK: - Private Properties
    
    private let appGroup: AppGroupManager
    
    private init(appGroup: AppGroupManager = .shared) {
        self.appGroup = appGroup
    }
    
    // MARK: - Public API
    
    /// Whether schedule-based blocking is enabled
    var isEnabled: Bool {
        get { 
            let val = appGroup.getRaw(forKey: Self.enabledKey) as? Bool
            return val ?? true
        }
        set {
            appGroup.setRaw(newValue, forKey: Self.enabledKey)
        }
    }
    
    /// Gets all scheduled blocks
    func getSchedules() -> [ScheduledBlock] {
        appGroup.get(forKey: Self.schedulesKey) ?? []
    }
    
    /// Saves all scheduled blocks (replaces existing)
    func saveSchedules(_ schedules: [ScheduledBlock]) {
        appGroup.set(schedules, forKey: Self.schedulesKey)
        #if DEBUG
        print("📅 [ScheduleBlockingStore] Saved \(schedules.count) schedules")
        #endif
    }
    
    /// Adds or updates a single schedule
    func upsertSchedule(_ schedule: ScheduledBlock) {
        var schedules = getSchedules()
        if let idx = schedules.firstIndex(where: { $0.id == schedule.id }) {
            schedules[idx] = schedule
        } else {
            schedules.append(schedule)
        }
        saveSchedules(schedules)
    }
    
    /// Removes a schedule by habit ID
    func removeSchedule(habitId: UUID) {
        var schedules = getSchedules()
        schedules.removeAll { $0.id == habitId }
        saveSchedules(schedules)
    }
    
    /// Clears all schedules
    func clearAll() {
        appGroup.remove(forKey: Self.schedulesKey)
        #if DEBUG
        print("📅 [ScheduleBlockingStore] Cleared all schedules")
        #endif
    }
    
    /// Gets schedule for a specific habit
    func getSchedule(habitId: UUID) -> ScheduledBlock? {
        getSchedules().first { $0.id == habitId }
    }
    
    /// Checks if a schedule is currently active (within its time window)
    func isScheduleActive(_ schedule: ScheduledBlock, at date: Date = Date()) -> Bool {
        let calendar = Calendar.current
        let components = calendar.dateComponents([.hour, .minute, .weekday], from: date)
        
        guard let hour = components.hour,
              let minute = components.minute,
              let weekday = components.weekday else { return false }
        
        // Reconcile weekday: app domain (1=Mon...7=Sun) vs iOS (1=Sun...7=Sat)
        // If your app already uses iOS format in recurrenceDays, this is simpler.
        // Assuming app uses 1=Mon...7=Sun based on existing Managers.
        let iosWeekdayToAppWeekday = [1: 7, 2: 1, 3: 2, 4: 3, 5: 4, 6: 5, 7: 6]
        let appWeekday = iosWeekdayToAppWeekday[weekday] ?? weekday
        
        guard schedule.recurrenceDays.contains(appWeekday) else { return false }
        
        let currentMinutes = hour * 60 + minute
        let startMinutes = schedule.startHour * 60 + schedule.startMinute
        let endMinutes = schedule.endHour * 60 + schedule.endMinute
        
        if endMinutes <= startMinutes {
            return currentMinutes >= startMinutes || currentMinutes < endMinutes
        }
        
        return currentMinutes >= startMinutes && currentMinutes < endMinutes
    }
    
    /// Gets all currently active schedules
    func getActiveSchedules(at date: Date = Date()) -> [ScheduledBlock] {
        getSchedules().filter { isScheduleActive($0, at: date) }
    }
}