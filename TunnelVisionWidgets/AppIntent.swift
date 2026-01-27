import AppIntents
import WidgetKit

struct CompleteHabitIntent: AppIntent {
    static let title: LocalizedStringResource = "Complete Habit"
    static let description = IntentDescription("Mark a habit as completed from the widget.")

    @Parameter(title: "Habit ID")
    var habitId: String

    @Parameter(title: "Day Key")
    var dayKey: String

    init() {}

    init(habitId: String, dayKey: String) {
        self.habitId = habitId
        self.dayKey = dayKey
    }

    func perform() async throws -> some IntentResult {
        let action = HabitWidgetAction(
            id: UUID().uuidString,
            type: .complete,
            habitId: habitId,
            dayKey: dayKey,
            createdAt: Date()
        )
        HabitWidgetStorage.enqueueAction(action)
        optimisticallyCompleteHabit()
        WidgetCenter.shared.reloadTimelines(ofKind: HabitWidgetConstants.kind)
        return .result()
    }

    private func optimisticallyCompleteHabit() {
        guard var snapshot = HabitWidgetStorage.loadSnapshot() else { return }
        guard let index = snapshot.items.firstIndex(where: { $0.id == habitId }) else { return }
        if snapshot.items[index].isCompleted { return }

        snapshot.items[index].isCompleted = true
        snapshot.items[index].progress = 1
        snapshot.items[index].state = .completed
        snapshot.items[index].isCompletable = false

        let completedCount = snapshot.items.filter { $0.isCompleted }.count
        snapshot = HabitWidgetSnapshot(
            generatedAt: Date(),
            dayKey: snapshot.dayKey,
            totalCount: snapshot.totalCount,
            completedCount: completedCount,
            items: snapshot.items
        )

        HabitWidgetStorage.saveSnapshot(snapshot)
    }
}
