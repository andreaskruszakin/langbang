import SwiftUI
import WidgetKit
import AppIntents

// MARK: - Small Focused Widget View

/// A single-habit focused widget view matching the design mockup
/// Shows: emoji, habit name, stats, and action buttons
struct SmallHabitFocusedWidgetView: View {
    let item: HabitWidgetItem
    let dayKey: String

    /// Widget background color (shared with other widgets)
    private let widgetBackground = Color(red: 18/255, green: 18/255, blue: 18/255)
    
    var body: some View {
        VStack(spacing: 8) {
            Spacer(minLength: 0)
            
            // Emoji
            Text(item.emoji)
                .font(.system(size: 32))
            
            // Habit Name
            Text(item.name)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.white)
                .lineLimit(1)
            
            // Stats Row
            statsRow
            
            Spacer(minLength: 2)
            
            // Action row
            actionRow
        }
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    // MARK: - Stats Row
    
    private var statsRow: some View {
        HStack(spacing: 4) {
            if let timeText = item.stats.timeText {
                Text(timeText)
                    .foregroundStyle(.secondary)

                Text("/")
                    .foregroundStyle(.tertiary)
            }
            
            HStack(spacing: 1) {
                Text(item.stats.points, format: .number)
                Image(systemName: "bolt.fill")
            }
            .foregroundStyle(.secondary)
        }
        .font(.system(size: 10))
    }
    
    // MARK: - Action Buttons

    private var actionRow: some View {
        HStack(spacing: 10) {
            navigationHint("chevron.left")
            primaryActionButton
            navigationHint("chevron.right")
        }
    }

    /// Visual navigation hint (non-interactive, indicates swipe direction in widget stack)
    private func navigationHint(_ systemName: String) -> some View {
        Circle()
            .fill(Color.white.opacity(0.15))
            .frame(width: 27, height: 27)
            .overlay {
                Image(systemName: systemName)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.secondary)
            }
            .accessibilityHidden(true)
    }
    
    @ViewBuilder
    private var primaryActionButton: some View {
        if item.isCompleted {
            actionCircle(symbolName: "checkmark", fill: .green, symbolColor: .white)
                .accessibilityLabel("\(item.name) completed")
        } else {
            switch item.actionKind {
            case .add:
                Button(intent: AddHabitProgressIntent(habitId: item.id, dayKey: dayKey)) {
                    actionCircle(symbolName: "plus", fill: .white, symbolColor: widgetBackground)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Add progress for \(item.name)")
            case .start:
                Button(intent: StartHabitIntent(habitId: item.id, dayKey: dayKey)) {
                    actionCircle(symbolName: "play.fill", fill: .white, symbolColor: widgetBackground)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Start \(item.name)")
            case .complete:
                Button(intent: CompleteHabitIntent(habitId: item.id, dayKey: dayKey)) {
                    actionCircle(symbolName: "checkmark", fill: .white, symbolColor: widgetBackground)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Complete \(item.name)")
            }
        }
    }

    private func actionCircle(symbolName: String, fill: Color, symbolColor: Color) -> some View {
        Circle()
            .fill(fill)
            .frame(width: 37, height: 37)
            .overlay {
                Image(systemName: symbolName)
                    .font(.system(size: 12, weight: .heavy))
                    .foregroundStyle(symbolColor)
            }
    }
}

// MARK: - Preview

#Preview("Focused Small Widget", as: .systemSmall) {
    TunnelVisionWidgets()
} timeline: {
    HabitWidgetEntry(date: Date(), snapshot: HabitWidgetSnapshot.placeholder())
}
