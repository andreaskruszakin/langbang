import SwiftUI

/// Wrapper view that loads a habit by ID and presents HabitDetailView.
/// Used for deep linking from shield "Leave the flow" action.
struct HabitDetailViewFromDeepLink: View {
    let habitId: UUID
    private let dependencies: AppDependencies
    
    @State private var habitKind: HabitDetailViewModel.HabitKind?
    @State private var isLoading = true
    @State private var error: String?

    init(habitId: UUID, dependencies: AppDependencies) {
        self.habitId = habitId
        self.dependencies = dependencies
    }
    
    var body: some View {
        Group {
            if isLoading {
                loadingView
            } else if let habitKind {
                HabitDetailView(habitId: habitId, kind: habitKind, date: Date(), dependencies: dependencies)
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
        LoadingView(size: .large, message: "Loading habit...")
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    private func errorView(_ message: String) -> some View {
        ErrorView(message: message)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    // MARK: - Data Loading
    
    @MainActor
    private func loadHabitKind() async {
        defer { isLoading = false }
        
        do {
            let services = HabitServices.live(deps: dependencies)
            let habitType = try await services.detailDataService.loadHabitType(habitId: habitId)
            
            // Map to HabitKind
            switch habitType {
            case .timer:
                habitKind = .timer
            case .schedule:
                habitKind = .schedule
            case .track:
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
    let deps = AppDependencies()
    return HabitDetailViewFromDeepLink(habitId: UUID(), dependencies: deps)
}
