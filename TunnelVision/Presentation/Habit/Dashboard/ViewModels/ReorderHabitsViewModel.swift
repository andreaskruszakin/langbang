import Foundation
import SwiftUI
import Observation

@MainActor
@Observable
final class ReorderHabitsViewModel {
    private(set) var orderedHabits: [HabitOrderItem] = []
    private(set) var hasChanges: Bool = false
    private(set) var isLoading: Bool = false
    private(set) var rowFrames: [UUID: CGRect] = [:]
    private(set) var draggingId: UUID?
    private(set) var currentDragMidY: CGFloat = 0
    private(set) var isSettling: Bool = false

    private let initialHabits: [HabitOrderItem]
    private let loadHabits: (() async -> [HabitOrderItem])?
    private var dragStartMidY: CGFloat = 0

    init(
        habits: [HabitOrderItem],
        loadHabits: (() async -> [HabitOrderItem])? = nil
    ) {
        self.initialHabits = habits
        self.loadHabits = loadHabits
    }

    func onAppear() {
        guard let loadHabits else {
            orderedHabits = initialHabits
            return
        }
        isLoading = true
        Task {
            let loaded = await loadHabits()
            orderedHabits = loaded.isEmpty ? initialHabits : loaded
            isLoading = false
        }
    }

    func refreshHabits() async {
        guard let loadHabits else { return }
        isLoading = true
        orderedHabits = dedupe(await loadHabits())
        isLoading = false
    }

    func updateRowFrames(_ frames: [UUID: CGRect]) {
        rowFrames = frames
    }

    func dragOffset(for itemId: UUID) -> CGFloat {
        guard draggingId == itemId,
              let frame = rowFrames[itemId]
        else { return 0 }
        return currentDragMidY - frame.midY
    }

    func handleDragChanged(itemId: UUID, locationY: CGFloat, translationHeight: CGFloat) {
        if draggingId == nil {
            draggingId = itemId
            isSettling = false
            let startMidY = rowFrames[itemId]?.midY ?? locationY
            dragStartMidY = startMidY
            currentDragMidY = startMidY
        }
        currentDragMidY = dragStartMidY + translationHeight
        reorderIfNeeded()
    }

    func handleDragEnded() {
        finishDrag()
    }

    func moveHabitToStart(_ draggedId: UUID) {
        guard let fromIndex = orderedHabits.firstIndex(where: { $0.id == draggedId }) else { return }
        if fromIndex == 0 { return }
        withAnimation(.spring(response: 0.45, dampingFraction: 0.95)) {
            orderedHabits.move(fromOffsets: IndexSet(integer: fromIndex), toOffset: 0)
        }
        hasChanges = true
    }

    func moveHabitToEnd(_ draggedId: UUID) {
        guard let fromIndex = orderedHabits.firstIndex(where: { $0.id == draggedId }) else { return }
        if fromIndex == orderedHabits.count - 1 { return }
        withAnimation(.spring(response: 0.45, dampingFraction: 0.95)) {
            orderedHabits.move(fromOffsets: IndexSet(integer: fromIndex), toOffset: orderedHabits.count)
        }
        hasChanges = true
    }

    func saveOrderIfNeeded(_ onSave: ([UUID]) -> Void) {
        guard hasChanges else { return }
        onSave(orderedHabits.map { $0.id })
    }

    // MARK: - Internal reorder logic

    private func reorderIfNeeded() {
        guard let draggingId else { return }
        let orderedFrames = orderedHabits.compactMap { item in
            rowFrames[item.id].map { (item.id, $0) }
        }
        guard !orderedFrames.isEmpty else { return }

        let sorted = orderedFrames.sorted { $0.1.midY < $1.1.midY }

        if let first = sorted.first, currentDragMidY < first.1.minY {
            moveHabitToStart(draggingId)
            return
        }
        if let last = sorted.last, currentDragMidY > last.1.maxY {
            moveHabitToEnd(draggingId)
            return
        }

        let closest = sorted.min { lhs, rhs in
            abs(lhs.1.midY - currentDragMidY) < abs(rhs.1.midY - currentDragMidY)
        }
        if let targetId = closest?.0, targetId != draggingId {
            moveHabit(draggingId, to: targetId)
        }
    }

    private func moveHabit(_ draggedId: UUID, to targetId: UUID) {
        guard draggedId != targetId,
              let fromIndex = orderedHabits.firstIndex(where: { $0.id == draggedId }),
              let targetIndex = orderedHabits.firstIndex(where: { $0.id == targetId })
        else { return }

        withAnimation(.spring(response: 0.45, dampingFraction: 0.95)) {
            orderedHabits.move(fromOffsets: IndexSet(integer: fromIndex), toOffset: targetIndex)
        }
        hasChanges = true
    }

    private func finishDrag() {
        guard let currentId = draggingId else {
            dragStartMidY = 0
            currentDragMidY = 0
            return
        }
        if let frame = rowFrames[currentId] {
            withAnimation(.spring(response: 0.4, dampingFraction: 0.9)) {
                isSettling = true
                currentDragMidY = frame.midY
            }
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(0.18))
                self.draggingId = nil
                self.isSettling = false
                self.dragStartMidY = 0
                self.currentDragMidY = 0
            }
        } else {
            draggingId = nil
            isSettling = false
            dragStartMidY = 0
            currentDragMidY = 0
        }
    }

    private func dedupe(_ items: [HabitOrderItem]) -> [HabitOrderItem] {
        var seen = Set<UUID>()
        var result: [HabitOrderItem] = []
        result.reserveCapacity(items.count)
        for item in items where seen.insert(item.id).inserted {
            result.append(item)
        }
        return result
    }
}
