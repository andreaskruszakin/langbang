import Foundation

struct HabitsMainRow: Identifiable, Equatable {
    let id: UUID
    let emoji: String
    let title: String
    let subtitleParts: [HabitRowSubtitlePart]
    let actionStyle: HabitRowActionStyle
    let actionAccessibilityLabel: String
    let showsAction: Bool
    let cardStyle: HabitRowCardStyle
    let isCompleted: Bool

    init(
        id: UUID = UUID(),
        emoji: String,
        title: String,
        subtitleParts: [HabitRowSubtitlePart],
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
