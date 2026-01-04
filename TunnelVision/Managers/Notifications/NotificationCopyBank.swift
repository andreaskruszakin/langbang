import Foundation

/// Research-backed notification copy variants (optimized for iOS 120-150 char limit)
struct NotificationCopyBank {
    
    // MARK: - Variant Templates
    
    static let variants: [NotificationVariant: NotificationCopyTemplate] = [
        .timeFor: NotificationCopyTemplate(
            titleTemplate: "{{emoji}}{{habit}} time",
            bodyTemplate: "Let's keep the momentum going!"
        ),
        .streakMotivation: NotificationCopyTemplate(
            titleTemplate: "{{emoji}}{{streak}}-day streak!",
            bodyTemplate: "Don't break it now. {{habit}} time!"
        ),
        .goalFocused: NotificationCopyTemplate(
            titleTemplate: "{{emoji}}{{habit}}",
            bodyTemplate: "Let's hit {{goal}} today. You've got this! 💪"
        ),
        .casual: NotificationCopyTemplate(
            titleTemplate: "{{emoji}}Ready for {{habit}}?",
            bodyTemplate: "Quick 5 minutes can make all the difference"
        ),
        .encouraging: NotificationCopyTemplate(
            titleTemplate: "{{emoji}}You've got this!",
            bodyTemplate: "{{habit}} is waiting. Let's do this! 🎯"
        ),
        .fomo: NotificationCopyTemplate(
            titleTemplate: "{{emoji}}Don't lose your streak!",
            bodyTemplate: "{{habit}} time. Keep your progress alive!"
        ),
        .achievement: NotificationCopyTemplate(
            titleTemplate: "{{emoji}}{{streak}} days strong!",
            bodyTemplate: "Let's make it {{streak+1}}. {{habit}} time!"
        ),
        .gentle: NotificationCopyTemplate(
            titleTemplate: "{{emoji}}Gentle reminder",
            bodyTemplate: "Your {{habit}} is waiting when you're ready"
        ),
        .freshStart: NotificationCopyTemplate(
            titleTemplate: "{{emoji}}Fresh start!",
            bodyTemplate: "Perfect day to build your {{habit}} habit strong 💪"
        )
    ]
    
    // MARK: - Variant Selection
    
    /// Selects optimal variant based on user context
    static func selectVariant(
        currentStreak: Int,
        sendCount: Int,
        habitType: HabitType,
        lastCompletedDaysAgo: Int?
    ) -> NotificationVariant {
        // Fresh start dates (Monday, 1st of month) get encouraging copy
        if FreshStartDetector.isFreshStartDate() && sendCount % 3 == 0 {
            return .encouraging
        }
        
        // High streak (7+ days): emphasize achievement
        if currentStreak >= 7 {
            return sendCount % 2 == 0 ? .achievement : .streakMotivation
        }
        
        // Just starting (0-3 days): encouraging
        if currentStreak <= 3 {
            let options: [NotificationVariant] = [.encouraging, .timeFor, .gentle]
            return options[sendCount % options.count]
        }
        
        // Missed yesterday: create urgency
        if let missed = lastCompletedDaysAgo, missed > 1 {
            return .fomo
        }
        
        // Medium streak (4-6 days): rotate to prevent fatigue
        let rotation: [NotificationVariant] = [.timeFor, .casual, .goalFocused, .gentle]
        return rotation[sendCount % rotation.count]
    }
    
    // MARK: - Helpers
    
    /// Get time context from hour
    static func getTimeContext(from time: DateComponents) -> String? {
        guard let hour = time.hour else { return nil }
        switch hour {
        case 5..<12: return "Morning"
        case 12..<17: return "Afternoon"
        case 17..<21: return "Evening"
        default: return "Night"
        }
    }
}

