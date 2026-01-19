import SwiftUI

// Habit-specific state views now wrap the centralized DesignSystem components.

/// Loading placeholder for the Habits screen.
struct HabitsLoadingView: View {
    var body: some View {
        LoadingView(size: .large, message: "Loading habits...")
    }
}

/// Error placeholder with retry action.
struct HabitsErrorView: View {
    let message: String
    let onRetry: () -> Void

    var body: some View {
        ErrorView(
            title: "Couldn't load habits",
            message: message,
            onRetry: onRetry
        )
    }
}

/// Empty state prompting the user to add their first habit.
struct HabitsEmptyView: View {
    let onAdd: () -> Void

    var body: some View {
        EmptyStateView.habits(onAdd: onAdd)
    }
}

#Preview("States") {
    ScrollView {
        VStack(spacing: 24) {
            HabitsLoadingView()
            HabitsErrorView(message: "Network unavailable. Please try again.") {}
            HabitsEmptyView(onAdd: {})
        }
        .padding()
    }
    .preferredColorScheme(.dark)
}

