import Foundation
import UserNotifications

/// Notification handling for RetroactiveCompletionService.
/// NOTE: Auto-completion notifications are disabled to avoid spamming users.
/// The UI already reflects completed habits, making these notifications redundant.
extension RetroactiveCompletionService {
    
    // MARK: - Send Notification (Disabled)
    
    /// Previously sent local notifications for auto-completed habits.
    /// Now disabled to avoid notification spam - users see completed habits in the UI.
    func sendCompletionNotification(habitName: String, dayKey: String) async {
        // DISABLED: These notifications were spammy and didn't add value.
        // The habit list UI already shows completed habits clearly.
            #if DEBUG
        print("📬 [RetroComplete] Auto-completed: \(habitName) for \(formatDayKey(dayKey)) (notification suppressed)")
            #endif
    }
    
    // MARK: - Format Day Key
    
    /// Formats a dayKey (YYYY-MM-DD) into a human-readable string.
    private func formatDayKey(_ dayKey: String) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        
        guard let date = formatter.date(from: dayKey) else { return dayKey }
        
        let calendar = Calendar.current
        if calendar.isDateInYesterday(date) {
            return "yesterday"
        } else if calendar.isDateInToday(date) {
            return "today"
        } else {
            let displayFormatter = DateFormatter()
            displayFormatter.dateFormat = "MMM d"
            return displayFormatter.string(from: date)
        }
    }
}
