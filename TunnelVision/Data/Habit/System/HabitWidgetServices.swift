import Foundation
import WidgetKit

@MainActor
final class HabitWidgetSnapshotWriter: HabitWidgetSnapshotWriting {
    private let queryService: HabitQueryServiceProtocol
    private let sessionProvider: AuthSessionProviding
    private let momentumService: HabitMomentumService
    private let habitOrderStore: HabitOrderStoringProtocol
    private let shieldRepository: ShieldRepositoryProtocol
    private let subscriptionManager: SubscriptionManagerProtocol
    private let disableState: HabitDisableStateProtocol

    init(
        queryService: HabitQueryServiceProtocol,
        sessionProvider: AuthSessionProviding,
        habitRepository: HabitRepositoryProtocol,
        habitOrderStore: HabitOrderStoringProtocol,
        shieldRepository: ShieldRepositoryProtocol,
        subscriptionManager: SubscriptionManagerProtocol,
        disableState: HabitDisableStateProtocol
    ) {
        self.queryService = queryService
        self.sessionProvider = sessionProvider
        self.momentumService = HabitMomentumService(habitRepository: habitRepository)
        self.habitOrderStore = habitOrderStore
        self.shieldRepository = shieldRepository
        self.subscriptionManager = subscriptionManager
        self.disableState = disableState
    }

    func refreshToday() async {
        HabitWidgetStorage.saveIsPremium(subscriptionManager.isPremium)
        guard sessionProvider.getCurrentSession()?.userId != nil else {
            HabitWidgetStorage.clearSnapshot()
            WidgetCenter.shared.reloadTimelines(ofKind: HabitWidgetConstants.kind)
            return
        }

        let snapshot = await makeSnapshot(for: Date.now)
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
        let nowDate = Date.now
        let dayKey = bundle.dateKey
        let isDisabled: (HabitInstance) -> Bool = { habit in
            self.disableState.isDisabled(habitId: habit.id, dayKey: dayKey)
        }
        let nowFiltered = bundle.now.filter { !isDisabled($0) }
        let upcomingFiltered = bundle.upcoming.filter { !isDisabled($0) }
        let completedFiltered = bundle.completed.filter { !isDisabled($0) }
        let skippedFiltered = bundle.skipped.filter { !isDisabled($0) }
        let allItemsRaw = nowFiltered + upcomingFiltered + completedFiltered + skippedFiltered
        let orderedAll = habitOrderStore.sortedByOrder(allItemsRaw, idKeyPath: \.id)
        let activeIds = Set(nowFiltered.map(\.id) + upcomingFiltered.map(\.id))
        let orderedActive = orderedAll.filter { activeIds.contains($0.id) }
        let mainActive = orderedActive

        let activeRows = HabitsMainRowMapper.rows(
            active: mainActive,
            completed: [],
            dayKey: dayKey,
            now: nowDate,
            shieldRepository: self.shieldRepository
        )
        let rowMap = Dictionary(activeRows.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })

        let focusCompletableId = mainActive.first(where: { item in
            guard let row = rowMap[item.id] else { return false }
            return row.actionStyle.symbolName == "checkmark"
        })?.id

        let focusMomentum: Int
        if let focusCompletableId {
            focusMomentum = (try? await momentumService.loadMomentum(habitId: focusCompletableId)) ?? 0
        } else {
            focusMomentum = 0
        }

        let nowIds = Set(nowFiltered.map(\.id))
        let completedIds = Set(completedFiltered.map(\.id))
        let skippedIds = Set(skippedFiltered.map(\.id))

        let allItems = orderedAll.map { instance in
            let isSkipped = skippedIds.contains(instance.id)
            let isCompletedState = completedIds.contains(instance.id) || isSkipped
            let state: HabitWidgetItemState
            if isCompletedState {
                state = .completed
            } else if nowIds.contains(instance.id) {
                state = .now
            } else {
                state = .upcoming
            }
            return mapItem(
                instance,
                state: state,
                focusId: focusCompletableId,
                focusMomentum: focusMomentum,
                dayKey: dayKey,
                now: nowDate,
                rowMap: rowMap,
                forceCompleted: isSkipped
            )
        }
        let limitedItems = Array(allItems.prefix(6))
        let completedCount = allItems.filter { $0.isCompleted }.count

        return HabitWidgetSnapshot(
            generatedAt: Date.now,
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
        let actionKind = mapActionKind(from: row?.actionStyle, isCompleted: isCompleted, instance: instance)
        let isCompletable = !isCompleted && actionKind == .complete
        let points = instance.id == focusId ? focusMomentum : 0
        let trackValues = trackProgressValues(for: instance)
        let timerValues = timerProgressValues(for: instance)
        let updatedTimeText = updatedTrackTimeText(
            current: timeText,
            instance: instance,
            trackDone: trackValues.done,
            trackTotal: trackValues.total
        )
        return HabitWidgetItem(
            id: instance.id.uuidString,
            name: instance.name,
            emoji: emoji,
            progress: progress,
            isCompleted: isCompleted,
            state: state,
            stats: HabitWidgetStats(timeText: updatedTimeText, points: points),
            isCompletable: isCompletable,
            actionKind: actionKind,
            trackDone: trackValues.done,
            trackTotal: trackValues.total,
            timerTotalSeconds: timerValues.total,
            timerRemainingSeconds: timerValues.remaining,
            timerIsRunning: timerValues.isRunning
        )
    }

    private func mapActionKind(
        from actionStyle: HabitRowActionStyle?,
        isCompleted: Bool,
        instance: HabitInstance
    ) -> HabitWidgetActionKind {
        guard !isCompleted else { return .complete }
        if (instance.type == .timer || instance.type == .schedule), !instance.hasBeenStarted {
            return .start
        }
        switch actionStyle {
        case .start:
            return .start
        case .add, .progressAdd:
            return .add
        case .complete, .progressComplete:
            return .complete
        case .none:
            return .add
        }
    }

    private func trackProgressValues(for instance: HabitInstance) -> (done: Int?, total: Int?) {
        guard case .reps(let done, let total) = instance.progress else {
            return (nil, nil)
        }
        return (done, total)
    }

    private func timerProgressValues(for instance: HabitInstance) -> (total: Double?, remaining: Double?, isRunning: Bool) {
        guard case .time(let total, let remaining) = instance.progress else {
            return (nil, nil, false)
        }
        let normalizedTotal = max(0, total)
        let normalizedRemaining = max(0, min(remaining, total))
        return (normalizedTotal, normalizedRemaining, instance.hasBeenStarted)
    }

    private func updatedTrackTimeText(
        current: String?,
        instance: HabitInstance,
        trackDone: Int?,
        trackTotal: Int?
    ) -> String? {
        guard instance.type == .track,
              let done = trackDone,
              let total = trackTotal,
              total > 0 else {
            return current
        }
        return "\(done)/\(total) times"
    }

    private func makeTimeText(
        for instance: HabitInstance,
        dayKey: String,
        row: HabitsMainRow?
    ) -> String? {
        if instance.type == .timer || instance.type == .schedule {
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

    private func makeSubtitleText(from parts: [HabitRowSubtitlePart]) -> String? {
        let text = parts.map { $0.text }.joined()
        return text.isEmpty ? nil : text
    }
}

@MainActor
final class HabitWidgetActionProcessor: HabitWidgetActionProcessing {
    private let occurrenceService: OccurrenceServiceProtocol
    private let sessionProvider: AuthSessionProviding
    private let snapshotWriter: HabitWidgetSnapshotWriting

    init(
        occurrenceService: OccurrenceServiceProtocol,
        sessionProvider: AuthSessionProviding,
        snapshotWriter: HabitWidgetSnapshotWriting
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
            let actionDate = action.dayKey.dayKeyToDate() ?? Date.now

            do {
                switch action.type {
                case .complete:
                    _ = try await occurrenceService.complete(habitId: habitId, date: actionDate, ifUnchangedSince: nil)
                case .start:
                    try await occurrenceService.start(habitId: habitId, date: actionDate, ifUnchangedSince: nil)
                case .trackAdd:
                    guard let done = action.trackDone, let total = action.trackTotal else { break }
                    let normalizedTotal = max(total, 1)
                    let next = min(normalizedTotal, done + 1)
                    let ratio = Double(next) / Double(normalizedTotal)
                    try await occurrenceService.setTrackProgress(habitId: habitId, date: actionDate, ratio: ratio, ifUnchangedSince: nil)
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
