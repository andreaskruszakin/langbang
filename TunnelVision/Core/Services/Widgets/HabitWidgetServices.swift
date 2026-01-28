import Foundation
import WidgetKit

@MainActor
final class HabitWidgetSnapshotWriter {
    private let queryService: HabitQueryServiceType
    private let sessionProvider: AuthSessionProviding
    private let momentumService: HabitMomentumService
    private let habitOrderStore: HabitOrderStoring
    private let shieldRepository: ShieldRepository

    init(
        queryService: HabitQueryServiceType,
        sessionProvider: AuthSessionProviding,
        habitRepository: HabitRepositoryProtocol,
        habitOrderStore: HabitOrderStoring,
        shieldRepository: ShieldRepository
    ) {
        self.queryService = queryService
        self.sessionProvider = sessionProvider
        self.momentumService = HabitMomentumService(habitRepository: habitRepository)
        self.habitOrderStore = habitOrderStore
        self.shieldRepository = shieldRepository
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
            return await mapSnapshot(from: bundle)
        } catch {
            return HabitWidgetSnapshot.empty(dayKey: dayKey)
        }
    }

    private func mapSnapshot(from bundle: HabitDayBundle) async -> HabitWidgetSnapshot {
        let nowDate = Date()
        let dayKey = bundle.dateKey
        let allItemsRaw = bundle.now + bundle.upcoming + bundle.completed + bundle.skipped
        let orderedAll = habitOrderStore.sortedByOrder(allItemsRaw, idKeyPath: \.id)
        let activeIds = Set(bundle.now.map(\.id) + bundle.upcoming.map(\.id))
        let orderedActive = orderedAll.filter { activeIds.contains($0.id) }
        let mainActive = orderedActive.filter { !HabitDisableStateStore.isDisabled(habitId: $0.id, dayKey: dayKey) }

        let activeRows = HabitsMainRowMapper.rows(
            active: mainActive,
            completed: [],
            dayKey: dayKey,
            now: nowDate,
            shieldRepository: shieldRepository
        )
        let rowMap = Dictionary(uniqueKeysWithValues: activeRows.map { ($0.id, $0) })

        let focusCompletableId = mainActive.first { item in
            guard let row = rowMap[item.id] else { return false }
            return row.actionStyle.symbolName == "checkmark"
        }?.id

        let focusMomentum: Int
        if let focusCompletableId {
            focusMomentum = (try? await momentumService.loadMomentum(habitId: focusCompletableId)) ?? 0
        } else {
            focusMomentum = 0
        }

        let nowItems = bundle.now.map {
            mapItem(
                $0,
                state: .now,
                focusId: focusCompletableId,
                focusMomentum: focusMomentum,
                dayKey: dayKey,
                now: nowDate,
                rowMap: rowMap
            )
        }
        let upcomingItems = bundle.upcoming.map {
            mapItem(
                $0,
                state: .upcoming,
                focusId: focusCompletableId,
                focusMomentum: focusMomentum,
                dayKey: dayKey,
                now: nowDate,
                rowMap: rowMap
            )
        }
        let completedItems = bundle.completed.map {
            mapItem(
                $0,
                state: .completed,
                focusId: focusCompletableId,
                focusMomentum: focusMomentum,
                dayKey: dayKey,
                now: nowDate,
                rowMap: rowMap
            )
        }
        let skippedItems = bundle.skipped.map {
            mapItem(
                $0,
                state: .completed,
                focusId: focusCompletableId,
                focusMomentum: focusMomentum,
                dayKey: dayKey,
                now: nowDate,
                rowMap: rowMap,
                forceCompleted: true
            )
        }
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
        focusId: UUID?,
        focusMomentum: Int,
        dayKey: String,
        now: Date,
        rowMap: [UUID: HabitsMainRow],
        forceCompleted: Bool = false
    ) -> HabitWidgetItem {
        let emoji = instance.emoji.isEmpty ? "🔥" : instance.emoji
        let isCompleted = forceCompleted || instance.completed || instance.skipped
        let progress = isCompleted ? 1 : instance.progress.ratio
        let row = rowMap[instance.id] ?? HabitsMainRowMapper.rows(
            active: [instance],
            completed: [],
            dayKey: dayKey,
            now: now,
            shieldRepository: shieldRepository
        ).first
        let timeText = makeTimeText(for: instance, dayKey: dayKey, row: row)
        let isCompletable = !isCompleted && row?.actionStyle.symbolName == "checkmark"
        let points = instance.id == focusId ? focusMomentum : 0
        return HabitWidgetItem(
            id: instance.id.uuidString,
            name: instance.name,
            emoji: emoji,
            progress: progress,
            isCompleted: isCompleted,
            state: state,
            stats: HabitWidgetStats(timeText: timeText, points: points),
            isCompletable: isCompletable
        )
    }

    private func makeTimeText(
        for instance: HabitInstance,
        dayKey: String,
        row: HabitsMainRow?
    ) -> String? {
        if let row {
            return makeSubtitleText(from: row.subtitleParts)
        }
        let wasReset = shieldRepository.wasResetToday(habitId: instance.id, dayKey: dayKey)
        let parts = HabitRowDetailsFormatter.mainSubtitleParts(
            item: instance,
            showRecurrenceLabel: false,
            dayKey: dayKey,
            wasResetToday: wasReset
        )
        guard !parts.isEmpty else { return nil }
        return makeSubtitleText(from: parts)
    }

    private func makeSubtitleText(from parts: [HabitRowSubtitle.Part]) -> String? {
        let text = parts.map { $0.text }.joined()
        return text.isEmpty ? nil : text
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
