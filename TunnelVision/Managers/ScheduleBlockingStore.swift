import Foundation

/// Shared storage for scheduled habit blocking data.
/// Uses App Group UserDefaults for cross-process communication between app and DeviceActivityMonitor extension.
final class ScheduleBlockingStore {
    static let shared = ScheduleBlockingStore()
    
    // MARK: - Constants
    
    private static let appGroupId = "group.com.davidpukha.TunnelVision"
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
        /// Days of week (1 = Sunday, 7 = Saturday) on which this schedule is active
        let recurrenceDays: Set<Int>
        /// Encoded app/category tokens as base64 strings
        let appTokens: [String]
        let categoryTokens: [String]
    }
    
    // MARK: - Private Properties
    
    private let defaults: UserDefaults?
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()
    
    private init() {
        defaults = UserDefaults(suiteName: Self.appGroupId)
        #if DEBUG
        if defaults == nil {
            print("⚠️ [ScheduleBlockingStore] Failed to access App Group UserDefaults")
        }
        #endif
    }
    
    // MARK: - Public API
    
    /// Whether schedule-based blocking is enabled
    var isEnabled: Bool {
        get { defaults?.bool(forKey: Self.enabledKey) ?? true }
        set {
            defaults?.set(newValue, forKey: Self.enabledKey)
            defaults?.synchronize()
        }
    }
    
    /// Gets all scheduled blocks
    func getSchedules() -> [ScheduledBlock] {
        guard let data = defaults?.data(forKey: Self.schedulesKey) else { return [] }
        return (try? decoder.decode([ScheduledBlock].self, from: data)) ?? []
    }
    
    /// Saves all scheduled blocks (replaces existing)
    func saveSchedules(_ schedules: [ScheduledBlock]) {
        guard let data = try? encoder.encode(schedules) else {
            #if DEBUG
            print("⚠️ [ScheduleBlockingStore] Failed to encode schedules")
            #endif
            return
        }
        defaults?.set(data, forKey: Self.schedulesKey)
        defaults?.synchronize()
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
        defaults?.removeObject(forKey: Self.schedulesKey)
        defaults?.synchronize()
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
        
        // Check if today is a recurrence day
        guard schedule.recurrenceDays.contains(weekday) else { return false }
        
        let currentMinutes = hour * 60 + minute
        let startMinutes = schedule.startHour * 60 + schedule.startMinute
        let endMinutes = schedule.endHour * 60 + schedule.endMinute
        
        // Handle overnight schedules (e.g., 23:00 - 01:00)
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
