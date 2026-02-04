import ActivityKit
import Foundation

@MainActor
final class HabitLiveActivityService: HabitLiveActivityManaging {
    private let resolver: HabitLiveActivityTimeResolver

    init(resolver: HabitLiveActivityTimeResolver = HabitLiveActivityTimeResolver()) {
        self.resolver = resolver
    }

    func startOrUpdate(for instance: HabitInstance) async {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        guard instance.type == .timer || instance.type == .schedule else { return }
        guard let timing = resolver.resolve(for: instance) else { return }

        let emoji = instance.emoji.isEmpty ? "🔥" : instance.emoji
        let attributes = HabitLiveActivityAttributes(
            habitId: instance.id,
            habitName: instance.name,
            emoji: emoji,
            kind: instance.type == .timer ? .timer : .schedule
        )
        let contentState = HabitLiveActivityAttributes.ContentState(
            startDate: timing.start,
            endDate: timing.end,
            isPaused: false
        )
        let content = ActivityContent(state: contentState, staleDate: timing.end)

        let activities = Activity<HabitLiveActivityAttributes>.activities
        let matching = activities.first { $0.attributes.habitId == instance.id }
        for activity in activities where activity.attributes.habitId != instance.id {
            await activity.end(content, dismissalPolicy: .immediate)
        }

        if let activity = matching {
            await activity.update(content)
        } else {
            _ = try? Activity.request(
                attributes: attributes,
                content: content,
                pushType: nil
            )
        }
    }

    func end(habitId: UUID) async {
        let activities = Activity<HabitLiveActivityAttributes>.activities
        for activity in activities where activity.attributes.habitId == habitId {
            let content = ActivityContent(state: activity.content.state, staleDate: activity.content.staleDate)
            await activity.end(content, dismissalPolicy: .immediate)
        }
    }

    func endAll() async {
        let activities = Activity<HabitLiveActivityAttributes>.activities
        for activity in activities {
            let content = ActivityContent(state: activity.content.state, staleDate: activity.content.staleDate)
            await activity.end(content, dismissalPolicy: .immediate)
        }
    }
}
