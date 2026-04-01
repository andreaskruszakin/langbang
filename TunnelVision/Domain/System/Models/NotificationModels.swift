import Foundation

// MARK: - Fresh Start Detection

/// Detects "fresh start" dates (Mondays, 1st of month) for motivational copy
struct FreshStartDetector {
    static func isFreshStartDate(_ date: Date = Date.now) -> Bool {
        let calendar = Calendar.current
        let components = calendar.dateComponents([.weekday, .day], from: date)
        
        return components.weekday == 2 ||  // Monday (iOS: 1=Sun, 2=Mon)
               components.day == 1         // First of month
    }
    
    static func getFreshStartCopy(habitName: String, emoji: String?) -> (title: String, body: String)? {
        guard isFreshStartDate(Date.now) else { return nil }
        
        let calendar = Calendar.current
        let isMonday = calendar.component(.weekday, from: Date.now) == 2
        let isFirstOfMonth = calendar.component(.day, from: Date.now) == 1
        let emojiPrefix = emoji.map { "\($0) " } ?? ""
        
        if isFirstOfMonth {
            return (
                "\(emojiPrefix)New month, new you!",
                "Perfect time to build \(habitName) habit strong 💪"
            )
        } else if isMonday {
            return (
                "\(emojiPrefix)Fresh week, fresh start!",
                "Let's make this Monday count. \(habitName) time!"
            )
        }
        
        return nil
    }
}

// MARK: - Notification Variant System

/// Notification copy variants for preventing fatigue through variety
enum NotificationVariant: String, CaseIterable {
    case timeFor
    case streakMotivation
    case goalFocused
    case casual
    case encouraging
    case fomo
    case achievement
    case gentle
    case freshStart  // Special variant for Mondays/1st of month
}

// MARK: - Copy Template

/// Template for rendering dynamic notification copy
struct NotificationCopyTemplate {
    let titleTemplate: String
    let bodyTemplate: String
    
    func render(
        emoji: String?,
        habitName: String,
        currentStreak: Int?,
        goal: String?,
        timeContext: String?
    ) -> (title: String, body: String) {
        var title = titleTemplate
        var body = bodyTemplate
        
        // Replace emoji placeholder
        if let e = emoji, !e.isEmpty {
            title = title.replacingOccurrences(of: "{{emoji}}", with: "\(e) ")
        } else {
            title = title.replacingOccurrences(of: "{{emoji}}", with: "")
        }
        
        // Replace habit name
        title = title.replacingOccurrences(of: "{{habit}}", with: habitName)
        body = body.replacingOccurrences(of: "{{habit}}", with: habitName)
        
        // Replace streak placeholders
        if let streak = currentStreak {
            title = title.replacingOccurrences(of: "{{streak}}", with: "\(streak)")
            body = body.replacingOccurrences(of: "{{streak}}", with: "\(streak)")
            body = body.replacingOccurrences(of: "{{streak+1}}", with: "\(streak + 1)")
        }
        
        // Replace goal
        if let g = goal {
            body = body.replacingOccurrences(of: "{{goal}}", with: g)
        }
        
        // Replace time context
        if let tc = timeContext {
            body = body.replacingOccurrences(of: "{{time}}", with: tc)
        }
        
        return (title, body)
    }
}
