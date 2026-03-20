import Foundation

public struct HabitsMainRow: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let visionGroupId: UUID?
    public let emoji: String
    public let title: String
    public let subtitleParts: [HabitRowSubtitlePart]
    public let actionStyle: HabitRowActionStyle
    public let actionAccessibilityLabel: String
    public let showsAction: Bool
    public let isHealthSynced: Bool
    public let healthCompletionRatio: Double?
    public let cardStyle: HabitRowCardStyle
    public let isCompleted: Bool

    public init(
        id: UUID = UUID(),
        visionGroupId: UUID? = nil,
        emoji: String,
        title: String,
        subtitleParts: [HabitRowSubtitlePart],
        actionStyle: HabitRowActionStyle,
        actionAccessibilityLabel: String,
        showsAction: Bool = true,
        isHealthSynced: Bool = false,
        healthCompletionRatio: Double? = nil,
        cardStyle: HabitRowCardStyle = .glassInteractive,
        isCompleted: Bool = false
    ) {
        self.id = id
        self.visionGroupId = visionGroupId
        self.emoji = emoji
        self.title = title
        self.subtitleParts = subtitleParts
        self.actionStyle = actionStyle
        self.actionAccessibilityLabel = actionAccessibilityLabel
        self.showsAction = showsAction
        self.isHealthSynced = isHealthSynced
        self.healthCompletionRatio = healthCompletionRatio
        self.cardStyle = cardStyle
        self.isCompleted = isCompleted
    }
}
