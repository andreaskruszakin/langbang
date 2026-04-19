import Foundation

/// Shared storage for scheduled habit blocking data.
/// Uses App Group UserDefaults for cross-process communication between app and DeviceActivityMonitor extension.
public final class ScheduleBlockingStore {
    
    // MARK: - Constants
    
    private static let schedulesKey = "scheduledHabitBlocks"
    private static let enabledKey = "scheduleBlockingEnabled"
    
    // MARK: - Data Model
    
    /// Represents a scheduled habit blocking window
    public struct ScheduledBlock: Codable, Equatable, Identifiable {
        public enum Source: String, Codable, Equatable {
            case habit
            case limit
        }

        public let id: UUID // habitId
        public let habitName: String
        public let habitEmoji: String
        /// Vision group ID (optional, kept for informational purposes)
        public let visionGroupId: UUID?
        public let startHour: Int
        public let startMinute: Int
        public let endHour: Int
        public let endMinute: Int
        /// Days of week (1 = Monday, 7 = Sunday in our app domain) on which this schedule is active
        /// Note: DeviceActivityMonitor uses 1=Sunday, 7=Saturday. We must reconcile.
        public let recurrenceDays: Set<Int>
        /// Encoded app/category/web-domain tokens as base64 strings
        public let appTokens: [String]
        public let categoryTokens: [String]
        public let webDomainTokens: [String]
        public let source: Source

        public init(id: UUID, habitName: String, habitEmoji: String, visionGroupId: UUID?, startHour: Int, startMinute: Int, endHour: Int, endMinute: Int, recurrenceDays: Set<Int>, appTokens: [String], categoryTokens: [String], webDomainTokens: [String] = [], source: Source = .habit) {
            self.id = id
            self.habitName = habitName
            self.habitEmoji = habitEmoji
            self.visionGroupId = visionGroupId
            self.startHour = startHour
            self.startMinute = startMinute
            self.endHour = endHour
            self.endMinute = endMinute
            self.recurrenceDays = recurrenceDays
            self.appTokens = appTokens
            self.categoryTokens = categoryTokens
            self.webDomainTokens = webDomainTokens
            self.source = source
        }

        enum CodingKeys: String, CodingKey {
            case id
            case habitName
            case habitEmoji
            case visionGroupId
            case startHour
            case startMinute
            case endHour
            case endMinute
            case recurrenceDays
            case appTokens
            case categoryTokens
            case webDomainTokens
            case source
        }

        public init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            id = try container.decode(UUID.self, forKey: .id)
            habitName = try container.decode(String.self, forKey: .habitName)
            habitEmoji = try container.decode(String.self, forKey: .habitEmoji)
            visionGroupId = try container.decodeIfPresent(UUID.self, forKey: .visionGroupId)
            startHour = try container.decode(Int.self, forKey: .startHour)
            startMinute = try container.decode(Int.self, forKey: .startMinute)
            endHour = try container.decode(Int.self, forKey: .endHour)
            endMinute = try container.decode(Int.self, forKey: .endMinute)
            recurrenceDays = try container.decode(Set<Int>.self, forKey: .recurrenceDays)
            appTokens = try container.decodeIfPresent([String].self, forKey: .appTokens) ?? []
            categoryTokens = try container.decodeIfPresent([String].self, forKey: .categoryTokens) ?? []
            webDomainTokens = try container.decodeIfPresent([String].self, forKey: .webDomainTokens) ?? []
            source = try container.decodeIfPresent(Source.self, forKey: .source) ?? .habit
        }
    }
    
    // MARK: - Private Properties
    
    private let appGroup: AppGroupManager
    
    public init(appGroup: AppGroupManager) {
        self.appGroup = appGroup
    }
    
    // MARK: - Public API
    
    /// Whether schedule-based blocking is enabled
    public var isEnabled: Bool {
        get { 
            let val = appGroup.getRaw(forKey: Self.enabledKey) as? Bool
            return val ?? true
        }
        set {
            appGroup.setRaw(newValue, forKey: Self.enabledKey)
        }
    }
    
    /// Gets all scheduled blocks
    public func getSchedules() -> [ScheduledBlock] {
        appGroup.get(forKey: Self.schedulesKey) ?? []
    }
    
    /// Saves all scheduled blocks (replaces existing)
    public func saveSchedules(_ schedules: [ScheduledBlock]) {
        appGroup.set(schedules, forKey: Self.schedulesKey)
    }
    
    /// Adds or updates a single schedule
    public func upsertSchedule(_ schedule: ScheduledBlock) {
        var schedules = getSchedules()
        if let idx = schedules.firstIndex(where: { $0.id == schedule.id }) {
            schedules[idx] = schedule
        } else {
            schedules.append(schedule)
        }
        saveSchedules(schedules)
    }
    
    /// Removes a schedule by habit ID
    public func removeSchedule(habitId: UUID) {
        var schedules = getSchedules()
        schedules.removeAll { $0.id == habitId }
        saveSchedules(schedules)
    }
    
    /// Clears all schedules
    public func clearAll() {
        appGroup.remove(forKey: Self.schedulesKey)
    }
    
    /// Gets schedule for a specific habit
    public func getSchedule(habitId: UUID) -> ScheduledBlock? {
        getSchedules().first { $0.id == habitId }
    }
    
    /// Checks if a schedule is currently active (within its time window)
    public func isScheduleActive(_ schedule: ScheduledBlock, at date: Date = Date.now) -> Bool {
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
    public func getActiveSchedules(at date: Date = Date.now) -> [ScheduledBlock] {
        getSchedules().filter { isScheduleActive($0, at: date) }
    }
}
