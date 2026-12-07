import Foundation

enum HabitWidgetConstants {
    static let kind = "TunnelVisionWidgets"
    static let snapshotKey = "habit_widget_snapshot_v4"
    static let actionQueueKey = "habit_widget_actions_v1"
    static let premiumStatusKey = "habit_widget_premium_status_v1"
    static let widgetPushTokenKey = "habit_widget_push_token_v1"
    static let widgetPushTokenRegisteredKey = "habit_widget_push_token_registered_v1"
}

struct HabitWidgetSnapshot: Codable, Equatable {
    let generatedAt: Date
    let dayKey: String
    let totalCount: Int
    let completedCount: Int
    var items: [HabitWidgetItem]

    static func empty(dayKey: String) -> HabitWidgetSnapshot {
        HabitWidgetSnapshot(
            generatedAt: Date.now,
            dayKey: dayKey,
            totalCount: 0,
            completedCount: 0,
            items: []
        )
    }
}

struct HabitWidgetItem: Codable, Equatable, Identifiable {
    let id: String
    let name: String
    let emoji: String
    var progress: Double
    var isCompleted: Bool
    var state: HabitWidgetItemState
    var stats: HabitWidgetStats
    var isCompletable: Bool
    var actionKind: HabitWidgetActionKind = .complete
    var trackDone: Int? = nil
    var trackTotal: Int? = nil
    var timerTotalSeconds: Double? = nil
    var timerRemainingSeconds: Double? = nil
    var timerIsRunning: Bool = false
}

enum HabitWidgetItemState: String, Codable {
    case now
    case upcoming
    case completed
}

enum HabitWidgetActionKind: String, Codable {
    case complete
    case add
    case start
}

struct HabitWidgetStats: Codable, Equatable {
    /// Display text for time (e.g., "30m" or "21:30 - 06:00")
    var timeText: String?

    /// Momentum value shown with a bolt
    var points: Int
}

struct HabitWidgetAction: Codable, Equatable, Identifiable {
    let id: String
    let type: HabitWidgetActionType
    let habitId: String
    let dayKey: String
    let createdAt: Date
    let trackDone: Int?
    let trackTotal: Int?
}

enum HabitWidgetActionType: String, Codable {
    case complete
    case start
    case trackAdd
}

enum HabitWidgetStorage {
    private static var defaults: UserDefaults? {
        UserDefaults(suiteName: AppGroupManager.appGroupId)
    }

    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }()

    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()

    // Keeps `synchronize()`: the widget reloads right after a save and must see the new snapshot.
    static func loadSnapshot() -> HabitWidgetSnapshot? {
        guard let data = defaults?.data(forKey: HabitWidgetConstants.snapshotKey) else { return nil }
        return try? decoder.decode(HabitWidgetSnapshot.self, from: data)
    }

    static func saveSnapshot(_ snapshot: HabitWidgetSnapshot) {
        guard let data = try? encoder.encode(snapshot) else { return }
        defaults?.set(data, forKey: HabitWidgetConstants.snapshotKey)
        defaults?.synchronize()
    }

    static func clearSnapshot() {
        defaults?.removeObject(forKey: HabitWidgetConstants.snapshotKey)
        defaults?.synchronize()
    }

    static func loadActions() -> [HabitWidgetAction] {
        guard let data = defaults?.data(forKey: HabitWidgetConstants.actionQueueKey) else { return [] }
        return (try? decoder.decode([HabitWidgetAction].self, from: data)) ?? []
    }

    static func saveActions(_ actions: [HabitWidgetAction]) {
        guard let data = try? encoder.encode(actions) else { return }
        defaults?.set(data, forKey: HabitWidgetConstants.actionQueueKey)
        defaults?.synchronize()
    }

    static func saveIsPremium(_ isPremium: Bool) {
        defaults?.set(isPremium, forKey: HabitWidgetConstants.premiumStatusKey)
        defaults?.synchronize()
    }

    static func loadIsPremium() -> Bool {
        defaults?.bool(forKey: HabitWidgetConstants.premiumStatusKey) ?? false
    }

    static func loadWidgetPushToken() -> String? {
        defaults?.string(forKey: HabitWidgetConstants.widgetPushTokenKey)
    }

    static func saveWidgetPushToken(_ token: String) {
        defaults?.set(token, forKey: HabitWidgetConstants.widgetPushTokenKey)
        defaults?.synchronize()
    }

    static func loadWidgetPushTokenRegistered() -> String? {
        defaults?.string(forKey: HabitWidgetConstants.widgetPushTokenRegisteredKey)
    }

    static func saveWidgetPushTokenRegistered(_ token: String) {
        defaults?.set(token, forKey: HabitWidgetConstants.widgetPushTokenRegisteredKey)
        defaults?.synchronize()
    }
}
