import SwiftUI

/// Wrapper view that loads a habit by ID and presents HabitDetailView.
/// Used for deep linking from shield "Leave the flow" action.
struct HabitDetailViewFromDeepLink: View {
    let habitId: UUID
    
    @State private var habitKind: HabitDetailViewModel.HabitKind?
    @State private var isLoading = true
    @State private var error: String?
    
    var body: some View {
        Group {
            if isLoading {
                loadingView
            } else if let habitKind {
                HabitDetailView(habitId: habitId, kind: habitKind, date: Date())
            } else if let error {
                errorView(error)
            } else {
                errorView("Habit not found")
            }
        }
        .task {
            await loadHabitKind()
        }
    }
    
    // MARK: - Subviews
    
    private var loadingView: some View {
        VStack(spacing: 16) {
            ProgressView()
                .scaleEffect(1.2)
            Text("Loading habit...")
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    private func errorView(_ message: String) -> some View {
        VStack(spacing: 16) {
            Image(systemName: "exclamationmark.triangle")
                .font(.largeTitle)
                .foregroundStyle(.orange)
            Text(message)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    // MARK: - Data Loading
    
    private func loadHabitKind() async {
        defer { isLoading = false }
        
        do {
            let habitRepository = SupabaseManager.shared.repositoryRegistry.habitRepository
            
            guard let row = try await habitRepository.fetchHabit(id: habitId) else {
                self.error = "Habit not found"
                return
            }
            
            // Map to HabitKind
            switch row.habit_type {
            case "timer":
                habitKind = .timer
            case "schedule":
                habitKind = .schedule
            default:
                habitKind = .track
            }
            
        } catch {
            #if DEBUG
            print("❌ [HabitDetailViewFromDeepLink] Failed to load habit: \(error)")
            #endif
            self.error = error.localizedDescription
        }
    }
}

#Preview {
    HabitDetailViewFromDeepLink(habitId: UUID())
}
