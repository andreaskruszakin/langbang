import SwiftUI

struct HabitsMainView: View {
    let titlePrefix: String
    let titleSuffix: String
    let streakCount: Int
    @Binding var showStreakDetail: Bool
    let rows: [HabitsMainRow]
    let onMenuTap: () -> Void
    let onAddTap: () -> Void
    let onRowTap: (HabitsMainRow) -> Void
    let onActionTap: (HabitsMainRow) -> Void
    @State private var showCompleted: Bool = false

    var body: some View {
        // Prepare data
        let activeRows = rows.enumerated()
            .filter { !$0.element.isCompleted }
            .sorted { $0.offset < $1.offset }
            .map(\.element)
            
        let completedRows = rows.enumerated()
            .filter { $0.element.isCompleted }
            .sorted { $0.offset < $1.offset }
            .map(\.element)

        ScrollView(showsIndicators: false) {
            LazyVStack(spacing: 16) {
                // Active Habits Section
                ForEach(Array(activeRows.enumerated()), id: \.element.id) { index, row in
                    HabitsMainRowView(
                        row: row,
                        onTap: { onRowTap(row) },
                        onActionTap: { onActionTap(row) }
                    )
                    .transition(.scale(scale: 0.95, anchor: .center).combined(with: .opacity))
                    .zIndex(Double(1000 - index))
                }

                // Completed Section Footer
                // We wrap this in a stable container to prevent jumpy layout shifts
                VStack(spacing: 16) {
                    if !completedRows.isEmpty {
                        // Completed Items List
                        if showCompleted {
                            ForEach(Array(completedRows.enumerated()), id: \.element.id) { index, row in
                                HabitsMainRowView(
                                    row: row,
                                    onTap: { onRowTap(row) },
                                    onActionTap: { onActionTap(row) }
                                )
                                .transition(.scale(scale: 0.95, anchor: .center).combined(with: .opacity))
                                .zIndex(Double(index))
                            }
                        }

                        // Toggle Pill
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
                        .transition(.opacity.combined(with: .scale(scale: 0.9)))
                        .zIndex(1001)
                    }
                }
                .animation(.spring(response: 0.4, dampingFraction: 0.85), value: showCompleted)
                .animation(.spring(response: 0.4, dampingFraction: 0.85), value: completedRows.isEmpty)
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 24)
            .animation(.spring(response: 0.4, dampingFraction: 0.85), value: activeRows.map(\.id))
            .animation(.spring(response: 0.4, dampingFraction: 0.85), value: completedRows.map(\.id))
        }
        .scrollIndicators(.hidden)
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
        if #available(iOS 26.0, *) {
            ToolbarItem(placement: .topBarTrailing) {
                StreakBadge(count: streakCount, showStreakDetail: $showStreakDetail)
            }
            .sharedBackgroundVisibility(.hidden)
        } else {
            ToolbarItem(placement: .topBarTrailing) {
                StreakBadge(count: streakCount, showStreakDetail: $showStreakDetail)
            }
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

    @State private var isPressed = false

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

        Group {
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
            }
        }
        .scaleEffect(isCompleted && isPressed ? 0.96 : 1.0)
        .animation(.spring(response: 0.3, dampingFraction: 0.6), value: isPressed)
        .onTapGesture {
            onTap() // Always trigger tap
        }
        .onLongPressGesture(minimumDuration: 0.01, maximumDistance: 12, pressing: { pressing in
            if isCompleted {
                isPressed = pressing
            }
        }, perform: {
            if isCompleted {
                let generator = UIImpactFeedbackGenerator(style: .light)
                generator.impactOccurred()
            }
        })
    }
}

private struct CompletedTogglePill: View {
    let count: Int
    let isExpanded: Bool
    private let transitionDuration: Double = 0.22
    private let transitionBlur: CGFloat = 6

    var body: some View {
        ZStack {
            labelView(
                icon: "arrow.up",
                title: "Show less",
                isVisible: isExpanded
            )
            labelView(
                icon: "checkmark.circle.fill",
                title: "\(count) completed",
                isVisible: !isExpanded
            )
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .glassCard(
            cornerRadius: 999,
            tint: Color(red: 0.47, green: 0.47, blue: 0.5).opacity(0.16),
            style: .interactive
        )
    }

    private func labelView(icon: String, title: String, isVisible: Bool) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(.gray)
                .contentTransition(.symbolEffect(.replace.magic(fallback: .downUp.wholeSymbol), options: .nonRepeating))

            Text(title)
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(.gray)
        }
        .opacity(isVisible ? 1 : 0)
        .blur(radius: isVisible ? 0 : transitionBlur)
        .animation(.easeInOut(duration: transitionDuration), value: isVisible)
    }
}

// MARK: - Interactive Preview

private struct HabitsMainViewPreview: View {
    @State private var completedIds: Set<UUID> = []
    @State private var progressValues: [UUID: Double] = [:]

    // Static IDs so they persist across state changes
    private let habitIds = (0..<6).map { _ in UUID() }

    private var previewRows: [HabitsMainRow] {
        [
            makeRow(
                index: 0,
                emoji: "📞",
                title: "Call grandpa",
                subtitle: [.muted("Daily")],
                baseStyle: .complete
            ),
            makeRow(
                index: 1,
                emoji: "🧘",
                title: "Stretch",
                subtitle: [.muted("Daily")],
                baseStyle: .complete
            ),
            makeRow(
                index: 2,
                emoji: "📚",
                title: "Study",
                subtitle: [.emphasized("0"), .muted("/3"), .muted(" times")],
                baseStyle: .add
            ),
            makeRow(
                index: 3,
                emoji: "💪",
                title: "Workout",
                subtitle: [.emphasized("1"), .muted("/3"), .muted(" sets")],
                baseStyle: .progressAdd(1.0 / 3.0)
            ),
            makeRow(
                index: 4,
                emoji: "🧘‍♂️",
                title: "Meditate",
                subtitle: [.muted("Remaining "), .emphasized("9:46")],
                baseStyle: .progressComplete(0.6)
            ),
            makeRow(
                index: 5,
                emoji: "🏋️",
                title: "Gym",
                subtitle: [.muted("8:00 AM – 9:00 AM")],
                baseStyle: .start
            )
        ]
    }

    private func makeRow(
        index: Int,
        emoji: String,
        title: String,
        subtitle: [HabitRowSubtitle.Part],
        baseStyle: HabitRowActionStyle
    ) -> HabitsMainRow {
        let id = habitIds[index]
        let isCompleted = completedIds.contains(id)
        let trackedProgress = progressValues[id]

        // Determine action style based on tracked progress
        let actionStyle: HabitRowActionStyle
        switch baseStyle {
        case .add:
            // .add becomes .progressAdd once progress is tracked
            if let progress = trackedProgress {
                actionStyle = progress >= 1.0 ? .complete : .progressAdd(progress)
            } else {
                actionStyle = .add
            }
        case .start:
            // .start becomes .progressComplete once started
            if let progress = trackedProgress {
                actionStyle = progress >= 1.0 ? .complete : .progressComplete(progress)
            } else {
                actionStyle = .start
            }
        case .progressAdd(let base):
            let current = trackedProgress ?? base
            actionStyle = current >= 1.0 ? .complete : .progressAdd(current)
        case .progressComplete(let base):
            let current = trackedProgress ?? base
            actionStyle = current >= 1.0 ? .complete : .progressComplete(current)
        case .complete:
            actionStyle = .complete
        }

        return HabitsMainRow(
            id: id,
            emoji: emoji,
            title: title,
            subtitleParts: subtitle,
            actionStyle: actionStyle,
            actionAccessibilityLabel: "Complete \(title)",
            isCompleted: isCompleted
        )
    }

    var body: some View {
        NavigationStack {
            HabitsMainView(
                titlePrefix: "Today",
                titleSuffix: ", 20 Jan",
                streakCount: 37,
                showStreakDetail: .constant(false),
                rows: previewRows,
                onMenuTap: {},
                onAddTap: {},
                onRowTap: { _ in },
                onActionTap: { row in handleActionTap(row) }
            )
        }
        .preferredColorScheme(.dark)
        .appBackground()
    }

    private func handleActionTap(_ row: HabitsMainRow) {
        switch row.actionStyle {
        case .complete:
            // Direct completion
            withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) {
                _ = completedIds.insert(row.id)
            }

        case .progressAdd(let current):
            // Increment progress by ~33%
            let newValue = min(1.0, current + 0.34)
            withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) {
                progressValues[row.id] = newValue
                if newValue >= 1.0 {
                    _ = completedIds.insert(row.id)
                }
            }

        case .progressComplete:
            // Complete with progress (fills to 100%)
            withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) {
                progressValues[row.id] = 1.0
                _ = completedIds.insert(row.id)
            }

        case .add:
            // First tap: start tracking progress at 33%
            withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) {
                progressValues[row.id] = 0.34
            }

        case .start:
            // First tap: start with 20% progress
            withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) {
                progressValues[row.id] = 0.2
            }
        }
    }
}

#Preview("Main Habits View") {
    HabitsMainViewPreview()
}
