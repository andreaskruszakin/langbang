import SwiftUI

/// Loading placeholder for the Habits screen.
struct HabitsLoadingView: View {
    var body: some View {
        VStack(spacing: 12) {
            AppSpinner(size: 28, lineWidth: 3)
            Text("Loading habits...")
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
    }
}

/// Error placeholder with retry action.
struct HabitsErrorView: View {
    let message: String
    let onRetry: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "exclamationmark.triangle")
                .font(.largeTitle)
                .foregroundStyle(.orange)
            Text("Couldn't load habits")
                .font(.headline)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button(action: { onRetry() }) {
                Text("Try Again")
                    .fontWeight(.semibold)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 10)
                    .background(Color.white.opacity(0.15))
                    .cornerRadius(20)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 32)
        .padding(.vertical, 40)
    }
}

/// Empty state prompting the user to add their first habit.
struct HabitsEmptyView: View {
    let onAdd: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "sparkles")
                .font(.system(size: 48))
                .foregroundStyle(.yellow)
            Text("No habits yet")
                .font(.title2)
                .fontWeight(.semibold)
            Text("Create your first habit to start tracking your progress")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button(action: { onAdd() }) {
                HStack {
                    Image(systemName: "plus")
                    Text("Add Habit")
                }
                .fontWeight(.semibold)
                .padding(.horizontal, 24)
                .padding(.vertical, 12)
                .background(Color.white)
                .foregroundStyle(.black)
                .cornerRadius(24)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 32)
        .padding(.vertical, 40)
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
