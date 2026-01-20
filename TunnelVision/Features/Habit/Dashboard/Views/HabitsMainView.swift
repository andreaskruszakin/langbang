import SwiftUI

struct HabitsMainView: View {
    let titlePrefix: String
    let titleSuffix: String
    let streakCount: Int
    let rows: [HabitsMainRow]
    let onMenuTap: () -> Void
    let onAddTap: () -> Void
    let onRowTap: (HabitsMainRow) -> Void
    let onActionTap: (HabitsMainRow) -> Void
    @State private var showCompleted: Bool = false

    var body: some View {
        ZStack {
            AppBackground()
            let activeRows = rows.enumerated()
                .filter { !$0.element.isCompleted }
                .sorted { $0.offset < $1.offset }
                .map(\.element)
            let completedRows = rows.enumerated()
                .filter { $0.element.isCompleted }
                .sorted { $0.offset < $1.offset }
                .map(\.element)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    ForEach(activeRows) { row in
                        HabitsMainRowView(
                            row: row,
                            onTap: { onRowTap(row) },
                            onActionTap: { onActionTap(row) }
                        )
                    }

                    if !completedRows.isEmpty {
                        if showCompleted {
                            ForEach(completedRows) { row in
                                HabitsMainRowView(
                                    row: row,
                                    onTap: { onRowTap(row) },
                                    onActionTap: { onActionTap(row) }
                                )
                            }
                        }

                        Button {
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.9)) {
                                showCompleted.toggle()
                            }
                        } label: {
                            CompletedTogglePill(
                                count: completedRows.count,
                                isExpanded: showCompleted
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)
        }
        .navigationTitle("")
        .toolbarTitleDisplayMode(.inline)
        .toolbar { toolbarContent }
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Button(action: onMenuTap) {
                Image(systemName: "list.bullet.indent")
                    .font(.system(size: 16, weight: .semibold))
            }
        }
        ToolbarItem(placement: .principal) {
            HStack(spacing: 4) {
                Text(titlePrefix)
                    .foregroundStyle(.white)
                Text(titleSuffix)
                    .foregroundStyle(.secondary)
            }
            .font(.subheadline.weight(.semibold))
        }
        ToolbarItem(placement: .topBarTrailing) {
            StreakBadge(count: streakCount, showStreakDetail: .constant(false))
        }
        ToolbarItem(placement: .topBarTrailing) {
            Button(action: onAddTap) {
                Image(systemName: "plus")
                    .font(.system(size: 16, weight: .semibold))
            }
        }
    }
}

struct HabitsMainRow: Identifiable, Equatable {
    let id: UUID
    let emoji: String
    let title: String
    let subtitleParts: [HabitRowSubtitle.Part]
    let actionStyle: HabitRowActionStyle
    let actionAccessibilityLabel: String
    let showsAction: Bool
    let cardStyle: HabitRowCardStyle
    let isCompleted: Bool

    init(
        id: UUID = UUID(),
        emoji: String,
        title: String,
        subtitleParts: [HabitRowSubtitle.Part],
        actionStyle: HabitRowActionStyle,
        actionAccessibilityLabel: String,
        showsAction: Bool = true,
        cardStyle: HabitRowCardStyle = .glassInteractive,
        isCompleted: Bool = false
    ) {
        self.id = id
        self.emoji = emoji
        self.title = title
        self.subtitleParts = subtitleParts
        self.actionStyle = actionStyle
        self.actionAccessibilityLabel = actionAccessibilityLabel
        self.showsAction = showsAction
        self.cardStyle = cardStyle
        self.isCompleted = isCompleted
    }
}

private struct HabitsMainRowView: View {
    let row: HabitsMainRow
    let onTap: () -> Void
    let onActionTap: () -> Void

    var body: some View {
        let isCompleted = row.isCompleted
        let titleColor: Color = isCompleted ? .gray : .white
        let titleStrikethrough = isCompleted
        let emojiOpacity: Double = isCompleted ? 0.7 : 1.0
        let subtitleParts = row.isCompleted
            ? row.subtitleParts.map { .muted($0.text) }
            : row.subtitleParts
        let showsAction = isCompleted ? false : row.showsAction
        let cardStyle = isCompleted ? HabitRowCardStyle.outline : row.cardStyle

        if subtitleParts.isEmpty {
            HabitRowCard(
                emoji: row.emoji,
                showsTrailing: showsAction,
                cardStyle: cardStyle,
                emojiOpacity: emojiOpacity,
                title: {
                    HabitRowTitle(text: row.title, color: titleColor, isStrikethrough: titleStrikethrough)
                },
                subtitle: { EmptyView() },
                trailing: {
                    HabitRowActionButton(
                        style: row.actionStyle,
                        accessibilityLabel: row.actionAccessibilityLabel,
                        onTap: onActionTap
                    )
                }
            )
            .onTapGesture(perform: onTap)
        } else {
            HabitRowCard(
                emoji: row.emoji,
                showsTrailing: showsAction,
                cardStyle: cardStyle,
                emojiOpacity: emojiOpacity,
                title: {
                    HabitRowTitle(text: row.title, color: titleColor, isStrikethrough: titleStrikethrough)
                },
                subtitle: {
                    HabitRowSubtitle(parts: subtitleParts)
                },
                trailing: {
                    HabitRowActionButton(
                        style: row.actionStyle,
                        accessibilityLabel: row.actionAccessibilityLabel,
                        onTap: onActionTap
                    )
                }
            )
            .onTapGesture(perform: onTap)
        }
    }
}

private struct CompletedTogglePill: View {
    let count: Int
    let isExpanded: Bool

    var body: some View {
        HStack(spacing: 8) {
            if isExpanded {
                Image(systemName: "arrow.up")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(.gray)
                    .contentTransition(.symbolEffect(.replace.magic(fallback: .downUp.wholeSymbol), options: .nonRepeating))
            } else {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(.gray)
                    .contentTransition(.symbolEffect(.replace.magic(fallback: .downUp.wholeSymbol), options: .nonRepeating))
            }

            Text(isExpanded ? "Show less" : "\(count) completed")
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(.gray)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .glassCard(
            cornerRadius: 999,
            tint: Color(red: 0.47, green: 0.47, blue: 0.5).opacity(0.16),
            style: .interactive
        )
    }
}

// MARK: - Interactive Preview

private struct HabitsMainViewPreview: View {
    @State private var lastAction: String = "Tap an action button"

    private let items: [HabitInstance] = [
        HabitInstance(
            id: UUID(),
            visionGroupId: nil,
            name: "Call grandpa",
            emoji: "📞",
            type: .track,
            startAt: nil,
            endAt: nil,
            progress: .reps(done: 0, total: 1),
            completed: false,
            friends: [],
            hasBeenStarted: false,
            recurrenceDays: Set(1...7)
        ),
        HabitInstance(
            id: UUID(),
            visionGroupId: nil,
            name: "Completed Stretch",
            emoji: "🧘",
            type: .track,
            startAt: nil,
            endAt: nil,
            progress: .reps(done: 1, total: 1),
            completed: true,
            friends: [],
            hasBeenStarted: false,
            recurrenceDays: Set(1...7)
        ),
        HabitInstance(
            id: UUID(),
            visionGroupId: nil,
            name: "Study",
            emoji: "📚",
            type: .track,
            startAt: nil,
            endAt: nil,
            progress: .reps(done: 0, total: 3),
            completed: false,
            friends: [],
            hasBeenStarted: false,
            recurrenceDays: Set(1...7),
            trackGoalUnit: HabitUnit.times.rawValue
        ),
        HabitInstance(
            id: UUID(),
            visionGroupId: nil,
            name: "Study",
            emoji: "📚",
            type: .track,
            startAt: nil,
            endAt: nil,
            progress: .reps(done: 1, total: 3),
            completed: false,
            friends: [],
            hasBeenStarted: false,
            recurrenceDays: Set(1...7),
            trackGoalUnit: HabitUnit.times.rawValue
        ),
        HabitInstance(
            id: UUID(),
            visionGroupId: nil,
            name: "Study",
            emoji: "📚",
            type: .timer,
            startAt: Date(),
            endAt: Date().addingTimeInterval(3600),
            progress: .time(total: 3600, remaining: 600),
            completed: false,
            friends: [],
            hasBeenStarted: true,
            recurrenceDays: Set(1...7)
        ),
        HabitInstance(
            id: UUID(),
            visionGroupId: nil,
            name: "Gym",
            emoji: "🏋️",
            type: .schedule,
            startAt: Date(),
            endAt: Date().addingTimeInterval(3600),
            progress: .time(total: 3600, remaining: 3600),
            completed: false,
            friends: [],
            hasBeenStarted: false,
            recurrenceDays: [1, 2, 3, 4, 5]
        )
    ]

    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottom) {
                HabitsMainView(
                    titlePrefix: "Today",
                    titleSuffix: ", 13 Jan",
                    streakCount: 37,
                    rows: [
                        HabitsMainRow(
                            id: items[0].id,
                            emoji: items[0].emoji,
                            title: items[0].name,
                            subtitleParts: HabitRowDetailsFormatter.mainSubtitleParts(item: items[0], showRecurrenceLabel: true),
                            actionStyle: .complete,
                            actionAccessibilityLabel: "Complete \(items[0].name)",
                            isCompleted: false
                        ),
                        HabitsMainRow(
                            id: items[1].id,
                            emoji: items[1].emoji,
                            title: items[1].name,
                            subtitleParts: HabitRowDetailsFormatter.mainSubtitleParts(item: items[1], showRecurrenceLabel: true),
                            actionStyle: .complete,
                            actionAccessibilityLabel: "Complete \(items[1].name)",
                            showsAction: false,
                            cardStyle: .outline,
                            isCompleted: true
                        ),
                        HabitsMainRow(
                            id: items[2].id,
                            emoji: items[2].emoji,
                            title: items[2].name,
                            subtitleParts: HabitRowDetailsFormatter.mainSubtitleParts(item: items[2], showRecurrenceLabel: false),
                            actionStyle: .add,
                            actionAccessibilityLabel: "Add \(items[2].name) progress"
                        ),
                        HabitsMainRow(
                            id: items[3].id,
                            emoji: items[3].emoji,
                            title: items[3].name,
                            subtitleParts: HabitRowDetailsFormatter.mainSubtitleParts(item: items[3], showRecurrenceLabel: false),
                            actionStyle: .progressAdd(1.0 / 3.0),
                            actionAccessibilityLabel: "Add \(items[3].name) progress"
                        ),
                        HabitsMainRow(
                            id: items[4].id,
                            emoji: items[4].emoji,
                            title: items[4].name,
                            subtitleParts: [.muted("Remaining "), .emphasized("9:46:31")],
                            actionStyle: .progressComplete(0.6),
                            actionAccessibilityLabel: "Complete \(items[4].name)"
                        ),
                        HabitsMainRow(
                            id: items[5].id,
                            emoji: items[5].emoji,
                            title: items[5].name,
                            subtitleParts: HabitRowDetailsFormatter.mainSubtitleParts(item: items[5], showRecurrenceLabel: true),
                            actionStyle: .start,
                            actionAccessibilityLabel: "Start \(items[5].name)"
                        )
                    ],
                    onMenuTap: { lastAction = "Menu tapped" },
                    onAddTap: { lastAction = "Add tapped" },
                    onRowTap: { row in lastAction = "Row: \(row.title)" },
                    onActionTap: { row in lastAction = "✅ Action: \(row.title)" }
                )

                // Feedback toast
                Text(lastAction)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(.ultraThinMaterial, in: Capsule())
                    .padding(.bottom, 16)
                    .animation(.spring(response: 0.3), value: lastAction)
            }
        }
        .preferredColorScheme(.dark)
    }
}

#Preview("Main Habits View") {
    HabitsMainViewPreview()
}

