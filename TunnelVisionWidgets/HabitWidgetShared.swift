import Foundation

// MARK: - Constants

enum HabitWidgetConstants {
    static let kind = "TunnelVisionWidgets"
    static let appGroupId = "group.com.davidpukha.TunnelVision"
    static let snapshotKey = "habit_widget_snapshot_v2"
    static let actionQueueKey = "habit_widget_actions_v1"
}

// MARK: - Models

struct HabitWidgetSnapshot: Codable, Equatable {
    let generatedAt: Date
    let dayKey: String
    let totalCount: Int
    let completedCount: Int
    var items: [HabitWidgetItem]

    static func placeholder() -> HabitWidgetSnapshot {
        HabitWidgetSnapshot(
            generatedAt: Date(),
            dayKey: "2026-01-27",
            totalCount: 4,
            completedCount: 2,
            items: [
                HabitWidgetItem(
                    id: UUID().uuidString,
                    name: "Hydrate",
                    emoji: "💧",
                    progress: 0.5,
                    isCompleted: false,
                    state: .now,
                    stats: HabitWidgetStats(timeText: "30m", points: 62),
                    isCompletable: true
                ),
                HabitWidgetItem(
                    id: UUID().uuidString,
                    name: "Read",
                    emoji: "📚",
                    progress: 1.0,
                    isCompleted: true,
                    state: .completed,
                    stats: HabitWidgetStats(timeText: "3/3 times", points: 0),
                    isCompletable: false
                ),
                HabitWidgetItem(
                    id: UUID().uuidString,
                    name: "Walk",
                    emoji: "🚶",
                    progress: 0.0,
                    isCompleted: false,
                    state: .upcoming,
                    stats: HabitWidgetStats(timeText: "21:30 - 06:00", points: 0),
                    isCompletable: false
                )
            ]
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
}

enum HabitWidgetItemState: String, Codable {
    case now
    case upcoming
    case completed
}

struct HabitWidgetStats: Codable, Equatable {
    /// Display text for time (e.g., "30m" or "21:30 - 06:00")
    var timeText: String?
    
    /// Momentum value shown with a bolt
    var points: Int
    
    static func placeholder() -> HabitWidgetStats {
        HabitWidgetStats(timeText: "30m", points: 62)
    }
}

struct HabitWidgetAction: Codable, Equatable, Identifiable {
    let id: String
    let type: HabitWidgetActionType
    let habitId: String
    let dayKey: String
    let createdAt: Date
}

enum HabitWidgetActionType: String, Codable {
    case complete
}

// MARK: - Storage

enum HabitWidgetStorage {
    private static var defaults: UserDefaults? {
        UserDefaults(suiteName: HabitWidgetConstants.appGroupId)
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

    static func loadSnapshot() -> HabitWidgetSnapshot? {
        guard let data = defaults?.data(forKey: HabitWidgetConstants.snapshotKey) else { return nil }
        return try? decoder.decode(HabitWidgetSnapshot.self, from: data)
    }

    static func saveSnapshot(_ snapshot: HabitWidgetSnapshot) {
        guard let data = try? encoder.encode(snapshot) else { return }
        defaults?.set(data, forKey: HabitWidgetConstants.snapshotKey)
        defaults?.synchronize()
    }

    static func loadActions() -> [HabitWidgetAction] {
        guard let data = defaults?.data(forKey: HabitWidgetConstants.actionQueueKey) else { return [] }
        return (try? decoder.decode([HabitWidgetAction].self, from: data)) ?? []
    }

    static func enqueueAction(_ action: HabitWidgetAction) {
        var actions = loadActions()
        actions.append(action)
        saveActions(actions)
    }

    private static func saveActions(_ actions: [HabitWidgetAction]) {
        guard let data = try? encoder.encode(actions) else { return }
        defaults?.set(data, forKey: HabitWidgetConstants.actionQueueKey)
        defaults?.synchronize()
    }
}
