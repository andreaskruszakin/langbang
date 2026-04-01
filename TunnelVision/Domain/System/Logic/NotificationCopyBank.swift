import Foundation

/// Data bank for notification copy variants and selection logic.
enum NotificationCopyBank {
    
    // MARK: - Selection Logic
    
    static func selectVariant(
        currentStreak: Int,
        sendCount: Int,
        habitType: HabitType,
        lastCompletedDaysAgo: Int?
    ) -> NotificationVariant {
        // Priority 1: Fresh Start
        if FreshStartDetector.isFreshStartDate(Date.now) {
            return .freshStart
        }
        
        // Priority 2: Streak milestones
        if currentStreak > 0 && currentStreak % 7 == 0 {
            return .streakMotivation
        }
        
        // Priority 3: Goal focus for specific types
        if habitType == .track || habitType == .timer {
            return .goalFocused
        }
        
        // Priority 4: Variety based on send count
        let variants: [NotificationVariant] = [.casual, .encouraging, .gentle, .timeFor]
        return variants[sendCount % variants.count]
    }
    
    static func getTimeContext(from time: DateComponents) -> String {
        guard let hour = time.hour else { return "today" }
        
        if hour < 12 { return "this morning" }
        if hour < 17 { return "this afternoon" }
        if hour < 21 { return "this evening" }
        return "tonight"
    }
    
    // MARK: - Templates
    
    static let variants: [NotificationVariant: NotificationCopyTemplate] = [
        .timeFor: NotificationCopyTemplate(
            titleTemplate: "{{emoji}}Time for {{habit}}",
            bodyTemplate: "Take a moment for yourself. You'll feel great after!"
        ),
        .streakMotivation: NotificationCopyTemplate(
            titleTemplate: "{{emoji}}{{streak}} day streak!",
            bodyTemplate: "You're doing amazing. Let's make it {{streak+1}}!"
        ),
        .goalFocused: NotificationCopyTemplate(
            titleTemplate: "{{emoji}}Focus on {{habit}}",
            bodyTemplate: "Working towards: {{goal}}. Every session counts!"
        ),
        .casual: NotificationCopyTemplate(
            titleTemplate: "{{emoji}}Hey! Ready for {{habit}}?",
            bodyTemplate: "It's {{time}}. Let's get this done quickly! ⚡️"
        ),
        .encouraging: NotificationCopyTemplate(
            titleTemplate: "{{emoji}}Keep it up!",
            bodyTemplate: "You're building something great with {{habit}}. Step by step."
        ),
        .fomo: NotificationCopyTemplate(
            titleTemplate: "{{emoji}}Don't break the chain!",
            bodyTemplate: "Your {{habit}} is waiting. Keep that momentum alive!"
        ),
        .achievement: NotificationCopyTemplate(
            titleTemplate: "{{emoji}}Almost there!",
            bodyTemplate: "You've been so consistent. Let's finish {{habit}} {{time}}."
        ),
        .gentle: NotificationCopyTemplate(
            titleTemplate: "{{emoji}}Gentle reminder: {{habit}}",
            bodyTemplate: "Whenever you're ready, {{habit}} is here for you."
        ),
        .freshStart: NotificationCopyTemplate(
            titleTemplate: "{{emoji}}Fresh Start!",
            bodyTemplate: "New day, new opportunity for {{habit}}. Let's go!"
        )
    ]
}
