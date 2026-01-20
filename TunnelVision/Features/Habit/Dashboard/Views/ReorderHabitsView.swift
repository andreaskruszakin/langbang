import SwiftUI

// MARK: - Reorder Habits View

/// Sheet view for reordering habits via drag and drop.
/// Top = most important, Bottom = least important.
struct ReorderHabitsView: View {
    @Environment(\.dismiss) private var dismiss
    
    let habits: [HabitOrderItem]
    let onSave: ([UUID]) -> Void
    
    @State private var orderedHabits: [HabitOrderItem] = []
    @State private var hasChanges: Bool = false
    
    var body: some View {
        ZStack {
            AppBackground()
            
            VStack(spacing: 0) {
                headerSection
                
                if orderedHabits.isEmpty {
                    emptyState
                } else {
                    habitsList
                }
            }
        }
        .onAppear {
            orderedHabits = habits
        }
    }
    
    // MARK: - Header
    
    private var headerSection: some View {
        HStack {
            Text("Reorder Habits")
                .font(.title2.bold())
                .foregroundStyle(.white)
            
            Spacer()
            
            Button(action: handleDone) {
                Text("Done")
                    .font(.body.weight(.medium))
                    .foregroundStyle(hasChanges ? .white : .secondary)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(
                        Capsule()
                            .fill(hasChanges ? Color.white.opacity(0.15) : Color.clear)
                    )
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 24)
        .padding(.bottom, 16)
    }
    
    // MARK: - Habits List
    
    private var habitsList: some View {
        List {
            ForEach(orderedHabits) { habit in
                HabitReorderRow(emoji: habit.emoji, title: habit.title)
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                    .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 4, trailing: 16))
            }
            .onMove(perform: moveHabit)
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        // No edit mode - long press to drag still works with onMove
    }
    
    // MARK: - Empty State
    
    private var emptyState: some View {
        VStack(spacing: 12) {
            Spacer()
            Text("No habits yet")
                .font(.headline)
                .foregroundStyle(.secondary)
            Text("Create your first habit to start organizing")
                .font(.subheadline)
                .foregroundStyle(.tertiary)
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }
    
    // MARK: - Actions
    
    private func moveHabit(from source: IndexSet, to destination: Int) {
        orderedHabits.move(fromOffsets: source, toOffset: destination)
        hasChanges = true
    }
    
    private func handleDone() {
        if hasChanges {
            let newOrder = orderedHabits.map { $0.id }
            onSave(newOrder)
        }
        dismiss()
    }
}

// MARK: - Habit Order Item

/// Lightweight model for reordering (avoids coupling to full Habit/HabitInstance)
struct HabitOrderItem: Identifiable, Equatable {
    let id: UUID
    let emoji: String
    let title: String
}

// MARK: - Habit Reorder Row

/// Single row in the reorder list showing emoji, title, and drag handle.
private struct HabitReorderRow: View {
    let emoji: String
    let title: String
    
    var body: some View {
        HStack(spacing: 12) {
            // Emoji
            Text(emoji)
                .font(.title2)
            
            // Title
            Text(title)
                .font(.body.weight(.medium))
                .foregroundStyle(.white)
                .lineLimit(1)
            
            Spacer()
            
            // Drag handle
            Image(systemName: "line.3.horizontal")
                .font(.body.weight(.medium))
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard()
    }
}

// MARK: - Preview

#Preview("Reorder Habits") {
    ReorderHabitsView(
        habits: [
            HabitOrderItem(id: UUID(), emoji: "📖", title: "Read"),
            HabitOrderItem(id: UUID(), emoji: "⭐️", title: "Ccv"),
            HabitOrderItem(id: UUID(), emoji: "🍶", title: "Drink Water"),
            HabitOrderItem(id: UUID(), emoji: "✏️", title: "Journal")
        ],
        onSave: { _ in }
    )
    .preferredColorScheme(.dark)
}
