import AppIntents
import WidgetKit

// MARK: - Complete Habit Intent

struct CompleteHabitIntent: AppIntent {
    static let title: LocalizedStringResource = "Complete Habit"
    static let description = IntentDescription("Mark a habit as completed from the widget.")

    @Parameter(title: "Habit ID")
    var habitId: String

    @Parameter(title: "Day Key")
    var dayKey: String

    // MARK: - Initialization

    init() {}

    init(habitId: String, dayKey: String) {
        self.habitId = habitId
        self.dayKey = dayKey
    }

    // MARK: - Intent Execution

    func perform() async throws -> some IntentResult {
        let action = HabitWidgetAction(
            id: UUID().uuidString,
            type: .complete,
            habitId: habitId,
            dayKey: dayKey,
            createdAt: Date(),
            trackDone: nil,
            trackTotal: nil
        )
        HabitWidgetStorage.enqueueAction(action)
        optimisticallyCompleteHabit()
        WidgetCenter.shared.reloadTimelines(ofKind: HabitWidgetConstants.kind)
        return .result()
    }

    // MARK: - Private Helpers

    private func optimisticallyCompleteHabit() {
        guard var snapshot = HabitWidgetStorage.loadSnapshot() else { return }
        guard let index = snapshot.items.firstIndex(where: { $0.id == habitId }) else { return }
        if snapshot.items[index].isCompleted { return }

        snapshot.items[index].isCompleted = true
        snapshot.items[index].progress = 1
        snapshot.items[index].state = .completed
        snapshot.items[index].isCompletable = false
        snapshot.items[index].actionKind = .complete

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

struct StartHabitIntent: AppIntent {
    static let title: LocalizedStringResource = "Start Habit"
    static let description = IntentDescription("Start a habit from the widget.")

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
            type: .start,
            habitId: habitId,
            dayKey: dayKey,
            createdAt: Date(),
            trackDone: nil,
            trackTotal: nil
        )
        HabitWidgetStorage.enqueueAction(action)
        optimisticallyStartHabit()
        WidgetCenter.shared.reloadTimelines(ofKind: HabitWidgetConstants.kind)
        return .result()
    }

    private func optimisticallyStartHabit() {
        guard var snapshot = HabitWidgetStorage.loadSnapshot() else { return }
        guard let index = snapshot.items.firstIndex(where: { $0.id == habitId }) else { return }
        if snapshot.items[index].isCompleted { return }

        snapshot.items[index].actionKind = .complete
        snapshot.items[index].isCompletable = true

        HabitWidgetStorage.saveSnapshot(snapshot)
    }
}

struct AddHabitProgressIntent: AppIntent {
    static let title: LocalizedStringResource = "Add Progress"
    static let description = IntentDescription("Add progress to a habit from the widget.")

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
        guard let snapshot = HabitWidgetStorage.loadSnapshot(),
              let item = snapshot.items.first(where: { $0.id == habitId }),
              let done = item.trackDone,
              let total = item.trackTotal else {
            return .result()
        }

        let action = HabitWidgetAction(
            id: UUID().uuidString,
            type: .trackAdd,
            habitId: habitId,
            dayKey: dayKey,
            createdAt: Date(),
            trackDone: done,
            trackTotal: total
        )
        HabitWidgetStorage.enqueueAction(action)
        optimisticallyAddProgress(done: done, total: total)
        WidgetCenter.shared.reloadTimelines(ofKind: HabitWidgetConstants.kind)
        return .result()
    }

    private func optimisticallyAddProgress(done: Int, total: Int) {
        guard var snapshot = HabitWidgetStorage.loadSnapshot() else { return }
        guard let index = snapshot.items.firstIndex(where: { $0.id == habitId }) else { return }
        if snapshot.items[index].isCompleted { return }

        let normalizedTotal = max(total, 1)
        let next = min(normalizedTotal, done + 1)
        let ratio = Double(next) / Double(normalizedTotal)

        snapshot.items[index].trackDone = next
        snapshot.items[index].trackTotal = normalizedTotal
        snapshot.items[index].progress = ratio
        snapshot.items[index].stats.timeText = "\(next)/\(normalizedTotal) times"

        if next >= normalizedTotal {
            snapshot.items[index].isCompleted = true
            snapshot.items[index].state = .completed
            snapshot.items[index].isCompletable = false
            snapshot.items[index].actionKind = .complete
        } else {
            snapshot.items[index].actionKind = .add
            snapshot.items[index].isCompletable = false
        }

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
