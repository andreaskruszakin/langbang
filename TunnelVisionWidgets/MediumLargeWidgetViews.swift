import SwiftUI
import WidgetKit
import AppIntents

// MARK: - Design Tokens

private enum WidgetDesignTokens {
    // Colors
    static let accentBlue = Color(red: 0/255, green: 122/255, blue: 255/255)
    static let accentBlueLight = Color(red: 45/255, green: 155/255, blue: 255/255)
    static let cardBackground = Color(red: 38/255, green: 38/255, blue: 40/255)
    static let widgetBackground = Color(red: 18/255, green: 18/255, blue: 18/255)
    
    // Status Colors
    static let statusActive = Color(red: 50/255, green: 173/255, blue: 230/255)
    static let statusUpcoming = Color(red: 142/255, green: 142/255, blue: 147/255)
    static let statusDone = Color(red: 52/255, green: 199/255, blue: 89/255)
    
    // Dimensions
    static let sidebarWidth: CGFloat = 100
    static let cardCornerRadius: CGFloat = 16
    static let sidebarCornerRadius: CGFloat = 20
    static let cardSpacing: CGFloat = 2
}

// MARK: - Medium Widget Layout

struct MediumHabitWidgetView: View {
    let entry: HabitWidgetEntry
    
    /// Maximum number of habits to display in medium widget
    private static let maxItems = 3
    
    /// Display items: active first, then upcoming, limited to max capacity
    private var displayItems: [HabitWidgetItem] {
        let active = entry.snapshot.items.filter { $0.state == .now && !$0.isCompleted }
        let upcoming = entry.snapshot.items.filter { $0.state == .upcoming }
        return Array((active + upcoming).prefix(Self.maxItems))
    }
    
    var body: some View {
        HStack(alignment: .top, spacing: 4) {
            // Left: Habits Sidebar
            HabitsSidebarView(completedCount: nil, totalCount: nil)
            
            // Right: Habit Cards (up to 3)
            VStack(spacing: WidgetDesignTokens.cardSpacing) {
                if displayItems.isEmpty {
                    emptyCardState
                } else {
                    ForEach(displayItems) { item in
                        HabitCardView(item: item, dayKey: entry.snapshot.dayKey, isLarge: false)
                    }
                }
                Spacer(minLength: 0)
            }
        }
        .padding(8)
    }
    
    private var emptyCardState: some View {
        VStack(spacing: 8) {
            Image(systemName: "environments.fill")
                .font(.system(size: 32))
                .foregroundStyle(.secondary)
            Text("All done for today!")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            RoundedRectangle(cornerRadius: WidgetDesignTokens.cardCornerRadius)
                .fill(WidgetDesignTokens.cardBackground)
        )
    }
}

// MARK: - Large Widget Layout

struct LargeHabitWidgetView: View {
    let entry: HabitWidgetEntry
    
    /// Maximum number of habits to display in large widget
    private static let maxItems = 6
    
    /// Display items: active first, then upcoming, limited to max capacity
    private var displayItems: [HabitWidgetItem] {
        let active = entry.snapshot.items.filter { $0.state == .now && !$0.isCompleted }
        let upcoming = entry.snapshot.items.filter { $0.state == .upcoming }
        return Array((active + upcoming).prefix(Self.maxItems))
    }
    
    var body: some View {
        HStack(alignment: .top, spacing: 4) {
            // Left: Habits Sidebar
            HabitsSidebarView(
                completedCount: entry.snapshot.completedCount,
                totalCount: entry.snapshot.totalCount
            )
            
            // Right: Habit Cards Stack (top-aligned)
            VStack(spacing: 4) { // Larger spacing for large widget
                if displayItems.isEmpty {
                    emptyCardState
                } else {
                    ForEach(displayItems) { item in
                        HabitCardView(item: item, dayKey: entry.snapshot.dayKey, isLarge: true)
                    }
                }
                Spacer(minLength: 0)
            }
        }
        .padding(8)
    }
    
    private var emptyCardState: some View {
        VStack(spacing: 8) {
            Image(systemName: "environments.fill")
                .font(.system(size: 32))
                .foregroundStyle(.secondary)
            Text("All done for today!")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            RoundedRectangle(cornerRadius: WidgetDesignTokens.cardCornerRadius)
                .fill(WidgetDesignTokens.cardBackground)
        )
    }
}

// MARK: - Sidebar Component

struct HabitsSidebarView: View {
    let completedCount: Int?
    let totalCount: Int?
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Title
            Text("Habits")
                .font(.footnote.bold())
                .foregroundStyle(.white)
                .padding(.top, 12)
                .padding(.leading, 8)
            
            Spacer()
            
            // Progress (Optional, used in Large widget)
            if let completed = completedCount, let total = totalCount {
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(completed)/\(total)")
                        .font(.system(size: 24, weight: .bold))
                        .foregroundStyle(.white)
                    Text("completed")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.white.opacity(0.7))
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 12)
            }
            
            // Add Habit Button
            Link(destination: URL(string: "tunnelvision://create")!) {
                HStack(spacing: 2) {
                    Image(systemName: "plus")
                        .font(.system(size: 10, weight: .semibold))
                    Text("Habit")
                        .font(.system(size: 10, weight: .semibold))
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Color.white.opacity(0.18))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color.white.opacity(0.25), lineWidth: 1)
                )
            }
            .accessibilityLabel("Add new habit")
            .padding(8)
        }
        .frame(width: WidgetDesignTokens.sidebarWidth)
        .background(
            LinearGradient(
                colors: [
                    WidgetDesignTokens.accentBlue,
                    WidgetDesignTokens.accentBlueLight
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: WidgetDesignTokens.sidebarCornerRadius))
    }
}

// MARK: - Habit Card View (matching main app design)

struct HabitCardView: View {
    let item: HabitWidgetItem
    let dayKey: String
    var isLarge: Bool = false // Large widget uses more padding
    
    // MARK: - Computed Display Properties
    
    /// Title color: white for active, gray for completed
    private var titleColor: Color {
        item.isCompleted ? .gray : .white
    }
    
    /// Emoji opacity: reduced for completed items
    private var emojiOpacity: Double {
        item.isCompleted ? 0.7 : 1.0
    }
    
    /// Whether to show the action button
    private var showsAction: Bool {
        !item.isCompleted && item.isCompletable
    }
    
    /// Action button symbol (always checkmark for widgets)
    private var actionSymbol: String { "checkmark" }
    
    var body: some View {
        HStack(spacing: 8) {
            // Emoji (compact for widget)
            Text(item.emoji)
                .font(.system(size: 18))
                .opacity(emojiOpacity)
            
            // Content
            VStack(alignment: .leading, spacing: 1) {
                // Title
                Text(item.name)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(titleColor)
                    .lineLimit(1)
                    .strikethrough(item.isCompleted, color: .gray)
                
                // Subtitle
                subtitleView
            }
            
            Spacer(minLength: 0)
            
            // Action Button
            if showsAction {
                Button(intent: CompleteHabitIntent(habitId: item.id, dayKey: dayKey)) {
                    actionButtonContent
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Complete \(item.name)")
            } else if item.isCompleted {
                completedIndicator
                    .accessibilityLabel("\(item.name) completed")
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, isLarge ? 12 : 10)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(WidgetDesignTokens.cardBackground)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.white.opacity(0.08), lineWidth: 1)
        )
    }
    
    // MARK: - Subtitle View
    
    @ViewBuilder
    private var subtitleView: some View {
        if let timeText = item.stats.timeText {
            Text(timeText)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.gray)
        }
    }
    
    // MARK: - Action Button Content
    
    /// Compact ring-style action button
    private var actionButtonContent: some View {
        ZStack {
            // Base ring (dashed or solid based on progress)
            Circle()
                .stroke(
                    Color.white.opacity(0.3),
                    style: StrokeStyle(
                        lineWidth: 1.5,
                        lineCap: .round,
                        dash: item.progress > 0 ? [] : [2, 2]
                    )
                )
                .frame(width: 22, height: 22)
            
            // Progress ring (if applicable)
            if item.progress > 0 && item.progress < 1.0 {
                Circle()
                    .trim(from: 0, to: item.progress)
                    .stroke(Color.white, style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
                    .frame(width: 22, height: 22)
                    .rotationEffect(.degrees(-90))
            }
            
            // Center symbol
            Image(systemName: actionSymbol)
                .font(.system(size: 8, weight: .heavy))
                .foregroundStyle(.white)
        }
    }
    
    // MARK: - Completed Indicator
    
    private var completedIndicator: some View {
        ZStack {
            Circle()
                .fill(WidgetDesignTokens.statusDone)
                .frame(width: 22, height: 22)
            
            Image(systemName: "checkmark")
                .font(.system(size: 8, weight: .heavy))
                .foregroundStyle(.white)
        }
    }
}

// MARK: - Previews

/// Preview placeholder with all possible habit states
private enum PreviewData {
    /// All possible habit states for comprehensive preview
    static func allStatesSnapshot() -> HabitWidgetSnapshot {
        HabitWidgetSnapshot(
            generatedAt: Date(),
            dayKey: "2026-01-29",
            totalCount: 6,
            completedCount: 2,
            items: [
                // 1. Active habit (completable, no progress) - shows dashed ring
                HabitWidgetItem(
                    id: "preview-1",
                    name: "Meditate",
                    emoji: "🧘",
                    progress: 0.0,
                    isCompleted: false,
                    state: .now,
                    stats: HabitWidgetStats(timeText: "Daily", points: 45),
                    isCompletable: true
                ),
                // 2. In-progress habit - shows solid ring with progress
                HabitWidgetItem(
                    id: "preview-2",
                    name: "Workout",
                    emoji: "💪",
                    progress: 0.66,
                    isCompleted: false,
                    state: .now,
                    stats: HabitWidgetStats(timeText: "2/3 sets", points: 30),
                    isCompletable: true
                ),
                // 3. Timer-based in progress - shows remaining time
                HabitWidgetItem(
                    id: "preview-3",
                    name: "Deep Work",
                    emoji: "🎯",
                    progress: 0.4,
                    isCompleted: false,
                    state: .now,
                    stats: HabitWidgetStats(timeText: "Remaining 18:30", points: 50),
                    isCompletable: true
                ),
                // 4. Completed habit - shows green checkmark, strikethrough
                HabitWidgetItem(
                    id: "preview-4",
                    name: "Read",
                    emoji: "📚",
                    progress: 1.0,
                    isCompleted: true,
                    state: .completed,
                    stats: HabitWidgetStats(timeText: "3/3 chapters", points: 0),
                    isCompletable: false
                ),
                // 5. Upcoming habit (time window not started) - no action button
                HabitWidgetItem(
                    id: "preview-5",
                    name: "Evening Walk",
                    emoji: "🚶",
                    progress: 0.0,
                    isCompleted: false,
                    state: .upcoming,
                    stats: HabitWidgetStats(timeText: "18:00 – 20:00", points: 0),
                    isCompletable: false
                ),
                // 6. Active count-based habit
                HabitWidgetItem(
                    id: "preview-6",
                    name: "Hydrate",
                    emoji: "💧",
                    progress: 0.5,
                    isCompleted: false,
                    state: .now,
                    stats: HabitWidgetStats(timeText: "4/8 glasses", points: 20),
                    isCompletable: true
                )
            ]
        )
    }
    
    /// 3 items for medium widget (max capacity)
    static func mediumWidgetSnapshot() -> HabitWidgetSnapshot {
        var snapshot = allStatesSnapshot()
        let active = snapshot.items.filter { $0.state == .now && !$0.isCompleted }
        let upcoming = snapshot.items.filter { $0.state == .upcoming }
        snapshot.items = Array((active + upcoming).prefix(3))
        return snapshot
    }
    
    /// 6 items for large widget (max capacity)
    static func largeWidgetSnapshot() -> HabitWidgetSnapshot {
        var snapshot = allStatesSnapshot()
        let active = snapshot.items.filter { $0.state == .now && !$0.isCompleted }
        let upcoming = snapshot.items.filter { $0.state == .upcoming }
        snapshot.items = Array((active + upcoming).prefix(6))
        return snapshot
    }
}

#Preview("Medium - Active", as: .systemMedium) {
    TunnelVisionWidgets()
} timeline: {
    HabitWidgetEntry(date: Date(), snapshot: PreviewData.mediumWidgetSnapshot())
}

#Preview("Medium - In Progress", as: .systemMedium) {
    TunnelVisionWidgets()
} timeline: {
    let snapshot = HabitWidgetSnapshot(
        generatedAt: Date(),
        dayKey: "2026-01-29",
        totalCount: 3,
        completedCount: 1,
        items: [
            HabitWidgetItem(
                id: "preview-progress",
                name: "Workout",
                emoji: "💪",
                progress: 0.66,
                isCompleted: false,
                state: .now,
                stats: HabitWidgetStats(timeText: "2/3 sets", points: 30),
                isCompletable: true
            )
        ]
    )
    HabitWidgetEntry(date: Date(), snapshot: snapshot)
}

#Preview("Medium - Completed", as: .systemMedium) {
    TunnelVisionWidgets()
} timeline: {
    let snapshot = HabitWidgetSnapshot(
        generatedAt: Date(),
        dayKey: "2026-01-29",
        totalCount: 3,
        completedCount: 3,
        items: [
            HabitWidgetItem(
                id: "preview-completed",
                name: "Read",
                emoji: "📚",
                progress: 1.0,
                isCompleted: true,
                state: .completed,
                stats: HabitWidgetStats(timeText: "3/3 chapters", points: 0),
                isCompletable: false
            )
        ]
    )
    HabitWidgetEntry(date: Date(), snapshot: snapshot)
}

#Preview("Medium - Upcoming", as: .systemMedium) {
    TunnelVisionWidgets()
} timeline: {
    let snapshot = HabitWidgetSnapshot(
        generatedAt: Date(),
        dayKey: "2026-01-29",
        totalCount: 2,
        completedCount: 0,
        items: [
            HabitWidgetItem(
                id: "preview-upcoming",
                name: "Evening Walk",
                emoji: "🚶",
                progress: 0.0,
                isCompleted: false,
                state: .upcoming,
                stats: HabitWidgetStats(timeText: "18:00 – 20:00", points: 0),
                isCompletable: false
            )
        ]
    )
    HabitWidgetEntry(date: Date(), snapshot: snapshot)
}

#Preview("Large - Mixed States", as: .systemLarge) {
    TunnelVisionWidgets()
} timeline: {
    HabitWidgetEntry(date: Date(), snapshot: PreviewData.allStatesSnapshot())
}

#Preview("Large - All Completed", as: .systemLarge) {
    TunnelVisionWidgets()
} timeline: {
    let snapshot = HabitWidgetSnapshot(
        generatedAt: Date(),
        dayKey: "2026-01-29",
        totalCount: 3,
        completedCount: 3,
        items: [
            HabitWidgetItem(
                id: "preview-done-1",
                name: "Meditate",
                emoji: "🧘",
                progress: 1.0,
                isCompleted: true,
                state: .completed,
                stats: HabitWidgetStats(timeText: "10 min", points: 0),
                isCompletable: false
            ),
            HabitWidgetItem(
                id: "preview-done-2",
                name: "Workout",
                emoji: "💪",
                progress: 1.0,
                isCompleted: true,
                state: .completed,
                stats: HabitWidgetStats(timeText: "3/3 sets", points: 0),
                isCompletable: false
            )
        ]
    )
    HabitWidgetEntry(date: Date(), snapshot: snapshot)
}

// MARK: - Maximum Capacity Previews

#Preview("Medium - Max Capacity (3 habits)", as: .systemMedium) {
    TunnelVisionWidgets()
} timeline: {
    let snapshot = HabitWidgetSnapshot(
        generatedAt: Date(),
        dayKey: "2026-01-29",
        totalCount: 5,
        completedCount: 1,
        items: [
            // Medium widget shows maximum 3 habit cards
            HabitWidgetItem(
                id: "max-medium-1",
                name: "Morning Meditation",
                emoji: "🧘",
                progress: 0.0,
                isCompleted: false,
                state: .now,
                stats: HabitWidgetStats(timeText: "Daily", points: 45),
                isCompletable: true
            ),
            HabitWidgetItem(
                id: "max-medium-2",
                name: "Workout",
                emoji: "💪",
                progress: 0.66,
                isCompleted: false,
                state: .now,
                stats: HabitWidgetStats(timeText: "2/3 sets", points: 30),
                isCompletable: true
            ),
            HabitWidgetItem(
                id: "max-medium-3",
                name: "Deep Focus",
                emoji: "🎯",
                progress: 0.4,
                isCompleted: false,
                state: .now,
                stats: HabitWidgetStats(timeText: "Remaining 18:30", points: 50),
                isCompletable: true
            )
        ]
    )
    HabitWidgetEntry(date: Date(), snapshot: snapshot)
}

#Preview("Large - Max Capacity (6 habits)", as: .systemLarge) {
    TunnelVisionWidgets()
} timeline: {
    let snapshot = HabitWidgetSnapshot(
        generatedAt: Date(),
        dayKey: "2026-01-29",
        totalCount: 8,
        completedCount: 2,
        items: [
            // Large widget shows maximum 6 habit cards
            HabitWidgetItem(
                id: "max-large-1",
                name: "Morning Meditation",
                emoji: "🧘",
                progress: 0.0,
                isCompleted: false,
                state: .now,
                stats: HabitWidgetStats(timeText: "Daily", points: 45),
                isCompletable: true
            ),
            HabitWidgetItem(
                id: "max-large-2",
                name: "Strength Training",
                emoji: "💪",
                progress: 0.66,
                isCompleted: false,
                state: .now,
                stats: HabitWidgetStats(timeText: "2/3 sets", points: 30),
                isCompletable: true
            ),
            HabitWidgetItem(
                id: "max-large-3",
                name: "Deep Focus Session",
                emoji: "🎯",
                progress: 0.4,
                isCompleted: false,
                state: .now,
                stats: HabitWidgetStats(timeText: "Remaining 18:30", points: 50),
                isCompletable: true
            ),
            HabitWidgetItem(
                id: "max-large-4",
                name: "Hydrate",
                emoji: "💧",
                progress: 0.5,
                isCompleted: false,
                state: .now,
                stats: HabitWidgetStats(timeText: "4/8 glasses", points: 20),
                isCompletable: true
            ),
            HabitWidgetItem(
                id: "max-large-5",
                name: "Read Books",
                emoji: "📚",
                progress: 0.33,
                isCompleted: false,
                state: .now,
                stats: HabitWidgetStats(timeText: "1/3 chapters", points: 15),
                isCompletable: true
            ),
            HabitWidgetItem(
                id: "max-large-6",
                name: "Evening Walk",
                emoji: "🚶",
                progress: 0.0,
                isCompleted: false,
                state: .upcoming,
                stats: HabitWidgetStats(timeText: "18:00 – 20:00", points: 0),
                isCompletable: false
            )
        ]
    )
    HabitWidgetEntry(date: Date(), snapshot: snapshot)
}
