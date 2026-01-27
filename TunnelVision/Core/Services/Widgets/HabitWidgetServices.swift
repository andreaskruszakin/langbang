import Foundation
import WidgetKit

@MainActor
final class HabitWidgetSnapshotWriter {
    private let queryService: HabitQueryServiceType
    private let sessionProvider: AuthSessionProviding

    init(queryService: HabitQueryServiceType, sessionProvider: AuthSessionProviding) {
        self.queryService = queryService
        self.sessionProvider = sessionProvider
    }

    func refreshToday() async {
        guard sessionProvider.getCurrentSession()?.userId != nil else {
            HabitWidgetStorage.clearSnapshot()
            WidgetCenter.shared.reloadTimelines(ofKind: HabitWidgetConstants.kind)
            return
        }

        let snapshot = await makeSnapshot(for: Date())
        HabitWidgetStorage.saveSnapshot(snapshot)
        WidgetCenter.shared.reloadTimelines(ofKind: HabitWidgetConstants.kind)
    }

    private func makeSnapshot(for date: Date) async -> HabitWidgetSnapshot {
        let dayKey = date.tv_dayKey()
        do {
            let (bundle, _) = try await queryService.loadDayWithProgress(date: date)
            return mapSnapshot(from: bundle)
        } catch {
            return HabitWidgetSnapshot.empty(dayKey: dayKey)
        }
    }

    private func mapSnapshot(from bundle: HabitDayBundle) -> HabitWidgetSnapshot {
        let nowItems = bundle.now.map { mapItem($0, state: .now) }
        let upcomingItems = bundle.upcoming.map { mapItem($0, state: .upcoming) }
        let completedItems = bundle.completed.map { mapItem($0, state: .completed) }
        let skippedItems = bundle.skipped.map { mapItem($0, state: .completed, forceCompleted: true) }
        let allItems = nowItems + upcomingItems + completedItems + skippedItems
        let limitedItems = Array(allItems.prefix(6))
        let completedCount = allItems.filter { $0.isCompleted }.count

        return HabitWidgetSnapshot(
            generatedAt: Date(),
            dayKey: bundle.dateKey,
            totalCount: allItems.count,
            completedCount: completedCount,
            items: limitedItems
        )
    }

    private func mapItem(
        _ instance: HabitInstance,
        state: HabitWidgetItemState,
        forceCompleted: Bool = false
    ) -> HabitWidgetItem {
        let emoji = instance.emoji.isEmpty ? "🔥" : instance.emoji
        let isCompleted = forceCompleted || instance.completed || instance.skipped
        let progress = isCompleted ? 1 : instance.progress.ratio
        return HabitWidgetItem(
            id: instance.id.uuidString,
            name: instance.name,
            emoji: emoji,
            progress: progress,
            isCompleted: isCompleted,
            state: state
        )
    }
}

@MainActor
final class HabitWidgetActionProcessor {
    private let occurrenceService: OccurrenceServiceType
    private let sessionProvider: AuthSessionProviding
    private let snapshotWriter: HabitWidgetSnapshotWriter

    init(
        occurrenceService: OccurrenceServiceType,
        sessionProvider: AuthSessionProviding,
        snapshotWriter: HabitWidgetSnapshotWriter
    ) {
        self.occurrenceService = occurrenceService
        self.sessionProvider = sessionProvider
        self.snapshotWriter = snapshotWriter
    }

    func processPendingActions() async {
        guard sessionProvider.getCurrentSession()?.userId != nil else { return }

        let actions = HabitWidgetStorage.loadActions()
        guard !actions.isEmpty else { return }

        var remaining: [HabitWidgetAction] = []

        for action in actions {
            guard let habitId = UUID(uuidString: action.habitId) else { continue }
            let actionDate = action.dayKey.dayKeyToDate() ?? Date()

            do {
                switch action.type {
                case .complete:
                    _ = try await occurrenceService.complete(habitId: habitId, date: actionDate, ifUnchangedSince: nil)
                }
            } catch {
                remaining.append(action)
            }
        }

        HabitWidgetStorage.saveActions(remaining)

        if remaining.count != actions.count {
            await snapshotWriter.refreshToday()
        }
    }
}
