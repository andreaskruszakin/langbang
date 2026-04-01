import Foundation

public enum HabitHealthMetric: String, CaseIterable, Codable, Sendable {
    case stepCount = "step_count"
    case distanceWalkingRunning = "distance_walking_running"
    case distanceCycling = "distance_cycling"
    case distanceSwimming = "distance_swimming"
    case distanceRowing = "distance_rowing"
    case flightsClimbed = "flights_climbed"
    case activeEnergyBurned = "active_energy_burned"
    case exerciseMinutes = "exercise_minutes"
    case mindfulMinutes = "mindful_minutes"
    case sleepHours = "sleep_hours"
    case dietaryWater = "dietary_water"

    public var displayName: String {
        switch self {
        case .stepCount: return "Steps"
        case .distanceWalkingRunning: return "Distance"
        case .distanceCycling: return "Cycling Distance"
        case .distanceSwimming: return "Swimming Distance"
        case .distanceRowing: return "Rowing Distance"
        case .flightsClimbed: return "Flights Climbed"
        case .activeEnergyBurned: return "Active Calories"
        case .exerciseMinutes: return "Exercise Minutes"
        case .mindfulMinutes: return "Mindful Minutes"
        case .sleepHours: return "Sleep"
        case .dietaryWater: return "Water"
        }
    }
}

public struct HabitHealthSyncDraft: Equatable, Codable, Sendable {
    public var metric: HabitHealthMetric
    public var isEnabled: Bool

    public init(metric: HabitHealthMetric, isEnabled: Bool = true) {
        self.metric = metric
        self.isEnabled = isEnabled
    }
}

public struct HabitHealthLink: Identifiable, Equatable, Sendable {
    public let habitId: UUID
    public let userId: UUID
    public let metric: HabitHealthMetric
    public let source: String
    public let isActive: Bool
    public let createdAt: Date
    public let updatedAt: Date

    public var id: UUID { habitId }

    public init(
        habitId: UUID,
        userId: UUID,
        metric: HabitHealthMetric,
        source: String = "apple_health",
        isActive: Bool = true,
        createdAt: Date = Date.now,
        updatedAt: Date = Date.now
    ) {
        self.habitId = habitId
        self.userId = userId
        self.metric = metric
        self.source = source
        self.isActive = isActive
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

public enum HabitHealthAuthorizationStatus: Sendable {
    case notDetermined
    case denied
    case authorized
}
