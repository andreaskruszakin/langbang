import SwiftUI

// Habit-specific state views now wrap the centralized DesignSystem components.

/// Loading placeholder for the Habits screen.
/// Shows skeleton habit cards with shimmer animation for perceived instant loading.
struct HabitsLoadingView: View {
    @State private var isAnimating = false
    
    var body: some View {
        VStack(spacing: 16) {
            ForEach(0..<4, id: \.self) { index in
                HabitSkeletonRow()
                    .opacity(isAnimating ? 0.6 : 0.3)
                    .animation(
                        .easeInOut(duration: 0.8)
                        .repeatForever(autoreverses: true)
                        .delay(Double(index) * 0.1),
                        value: isAnimating
                    )
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .onAppear {
            isAnimating = true
        }
    }
}

/// Skeleton placeholder for a single habit row with shimmer effect.
private struct HabitSkeletonRow: View {
    var body: some View {
        HStack(spacing: 12) {
            // Emoji placeholder
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.gray.opacity(0.3))
                .frame(width: 40, height: 40)
            
            VStack(alignment: .leading, spacing: 6) {
                // Title placeholder
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.gray.opacity(0.3))
                    .frame(width: 120, height: 16)
                
                // Subtitle placeholder
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.gray.opacity(0.2))
                    .frame(width: 80, height: 12)
            }
            
            Spacer()
            
            // Action button placeholder
            Circle()
                .fill(Color.gray.opacity(0.3))
                .frame(width: 44, height: 44)
        }
        .padding(16)
        .background {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.gray.opacity(0.1))
        }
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

