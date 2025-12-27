import Foundation

/// Aggregates per-vision insights from habit bundles.
struct VisionInsightsService {
    struct Insight: Equatable {
        let visionId: UUID
        let completionRate: Double
        let completedCount: Int
        let totalCount: Int
    }

    func insights(from bundle: HabitDayBundle) -> [Insight] {
        var stats: [UUID: (completed: Int, total: Int)] = [:]
        let all = bundle.now + bundle.upcoming + bundle.completed
        for habit in all {
            guard let vid = habit.visionGroupId else { continue }
            var entry = stats[vid] ?? (0, 0)
            entry.total += 1
            if habit.completed { entry.completed += 1 }
            stats[vid] = entry
        }
        return stats.map { key, value in
            let rate = value.total > 0 ? Double(value.completed) / Double(value.total) : 0
            return Insight(visionId: key, completionRate: rate, completedCount: value.completed, totalCount: value.total)
        }
    }
}
