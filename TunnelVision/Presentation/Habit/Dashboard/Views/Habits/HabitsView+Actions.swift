import SwiftUI

// MARK: - Actions Extension

extension HabitsView {
    
    /// Opens the actions sheet for a habit.
    func openActions(for item: HabitInstance) {
        let date = viewModel.occurrenceDate(for: item)
        actionsRoute = HabitActionsRoute(item: item, date: date)
    }
    
    /// Opens the detail sheet for a habit.
    func openDetail(for item: HabitInstance, date overrideDate: Date? = nil) {
        let date = overrideDate ?? viewModel.occurrenceDate(for: item)
        detailRoute = HabitDetailRoute(item: item, date: date)
    }

    /// Opens the reflections list sheet for a habit.
    func openReflections(for item: HabitInstance, date overrideDate: Date? = nil) {
        guard viewModel.reflectionGate() == .reflections else {
            paywallContext = .habitReflections
            showPaywall = true
            return
        }

        let date = overrideDate ?? viewModel.occurrenceDate(for: item)
        reflectionsRoute = HabitReflectionsRoute(item: item, date: date)
    }
    
    /// Opens the edit sheet for a habit, loading full data first.
    func openEdit(for item: HabitInstance) {
        Task { @MainActor in
            do {
                let draft = try await factory.habits.loadHabitDraft(id: item.id)
                editRoute = HabitEditRoute(id: item.id, draft: draft)
            } catch {
                #if DEBUG
                print("❌ [HabitsView] Failed to load habit for edit: \(error.localizedDescription)")
                #endif
                // Fallback: create minimal draft with available info
                let draft = HabitDraft(
                    existingHabitId: item.id,
                    name: item.name,
                    emoji: item.emoji,
                    type: item.type,
                    selectedDays: Set(1...7),
                    reminderOn: false
                )
                editRoute = HabitEditRoute(id: item.id, draft: draft)
            }
        }
    }
    
    /// Deletes a habit after confirmation.
    func deleteHabit(_ item: HabitInstance) {
        // Clear confirmItem first to let SwiftUI dismiss alert before async work
        // This prevents "release paused property animator" crash from double-dismissal
        deleteConfirmItem = nil
        isDeleting = true
        Task {
            do {
                try await viewModel.deleteHabit(habitId: item.id)
            } catch {
                viewModel.error = error.localizedDescription
            }
            isDeleting = false
        }
    }
}
