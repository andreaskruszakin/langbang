import SwiftUI

// MARK: - Actions Extension

extension HabitsView {
    
    /// Opens the detail sheet for a habit.
    func openDetail(for item: HabitInstance) {
        detailRoute = HabitDetailRoute(item: item, date: viewModel.selectedDate)
    }
    
    /// Opens the edit sheet for a habit, loading full data first.
    func openEdit(for item: HabitInstance) {
        Task { @MainActor in
            let supabase = SupabaseManager.shared
            let authStore = supabase.authStore
            let habitService = HabitService(
                habitRepository: supabase.repositoryRegistry.habitRepository,
                visionRepository: supabase.repositoryRegistry.visionRepository,
                sessionProvider: authStore
            )
            
            do {
                let draft = try await habitService.loadHabitForEdit(id: item.id)
                let viewModel = HabitCreationViewModel(habitService: habitService, initial: draft)
                editRoute = HabitEditRoute(id: item.id, viewModel: viewModel)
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
                let viewModel = HabitCreationViewModel(habitService: habitService, initial: draft)
                editRoute = HabitEditRoute(id: item.id, viewModel: viewModel)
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

