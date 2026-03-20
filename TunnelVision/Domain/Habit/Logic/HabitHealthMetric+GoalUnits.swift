import Foundation

public extension HabitHealthMetric {
    /// Supported goal units exposed in the creation UI for this metric.
    var supportedGoalUnits: [String] {
        switch self {
        case .stepCount:
            return ["steps"]
        case .distanceWalkingRunning, .distanceCycling:
            return ["km", "mi", "m"]
        case .distanceSwimming, .distanceRowing:
            return ["m", "km", "mi"]
        case .flightsClimbed:
            return ["floors"]
        case .activeEnergyBurned:
            return ["kcal"]
        case .exerciseMinutes, .mindfulMinutes:
            return ["min"]
        case .sleepHours:
            return ["h"]
        case .dietaryWater:
            return ["ml", "l"]
        }
    }

    /// Normalized unit used by the app for this metric.
    func normalizedGoalUnit(_ unit: String?) -> String {
        let normalized = (unit ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()

        let mapped: String
        switch normalized {
        case "step", "steps":
            mapped = "steps"
        case "meter", "meters", "metre", "metres", "m":
            mapped = "m"
        case "kilometer", "kilometers", "kilometre", "kilometres", "km":
            mapped = "km"
        case "mile", "miles", "mi":
            mapped = "mi"
        case "flight", "flights", "floor", "floors":
            mapped = "floors"
        case "kcal", "calorie", "calories":
            mapped = "kcal"
        case "minute", "minutes", "min":
            mapped = "min"
        case "hour", "hours", "h":
            mapped = "h"
        case "milliliter", "milliliters", "millilitre", "millilitres", "ml":
            mapped = "ml"
        case "liter", "liters", "litre", "litres", "l":
            mapped = "l"
        default:
            mapped = normalized
        }

        if supportedGoalUnits.contains(mapped) {
            return mapped
        }

        return supportedGoalUnits.first ?? "steps"
    }

    /// Default target value used when a health habit is initialized for this metric.
    func defaultGoalValue(for unit: String? = nil) -> Int {
        let normalizedUnit = normalizedGoalUnit(unit)
        switch self {
        case .stepCount:
            return 5_000
        case .distanceWalkingRunning:
            return normalizedUnit == "mi" ? 2 : (normalizedUnit == "m" ? 3_000 : 3)
        case .distanceCycling:
            return normalizedUnit == "mi" ? 3 : (normalizedUnit == "m" ? 5_000 : 5)
        case .distanceSwimming:
            return normalizedUnit == "mi" ? 1 : (normalizedUnit == "km" ? 1 : 1_000)
        case .distanceRowing:
            return normalizedUnit == "mi" ? 1 : (normalizedUnit == "km" ? 2 : 2_000)
        case .flightsClimbed:
            return 10
        case .activeEnergyBurned:
            return 500
        case .exerciseMinutes:
            return 15
        case .mindfulMinutes:
            return 10
        case .sleepHours:
            return 8
        case .dietaryWater:
            return normalizedUnit == "l" ? 2 : 2_000
        }
    }

    /// Converts the HealthKit base value returned by sync reads into the chosen goal unit.
    func convertDailyValueFromHealthBase(_ value: Double, goalUnit: String?) -> Double {
        let unit = normalizedGoalUnit(goalUnit)
        switch self {
        case .distanceWalkingRunning, .distanceCycling, .distanceSwimming, .distanceRowing:
            switch unit {
            case "km":
                return value / 1_000.0
            case "mi":
                return value / 1_609.344
            default:
                return value
            }
        case .dietaryWater:
            switch unit {
            case "l":
                return value / 1_000.0
            default:
                return value
            }
        default:
            return value
        }
    }
}
