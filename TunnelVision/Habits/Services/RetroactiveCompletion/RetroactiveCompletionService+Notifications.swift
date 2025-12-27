import Foundation
import UserNotifications

/// Notification handling for RetroactiveCompletionService.
extension RetroactiveCompletionService {
    
    // MARK: - Send Notification
    
    /// Sends a local notification for an auto-completed habit.
    func sendCompletionNotification(habitName: String, dayKey: String) async {
        let content = UNMutableNotificationContent()
        content.title = "✅ Habit Auto-Completed"
        content.body = "\(habitName) was automatically completed for \(formatDayKey(dayKey))"
        content.sound = .default
        
        let request = UNNotificationRequest(
            identifier: "retro-complete-\(dayKey)-\(habitName.hashValue)",
            content: content,
            trigger: nil
        )
        
        do {
            try await UNUserNotificationCenter.current().add(request)
            #if DEBUG
            print("📬 [RetroComplete] Sent notification for \(habitName) on \(dayKey)")
            #endif
        } catch {
            #if DEBUG
            print("❌ [RetroComplete] Notification failed: \(error.localizedDescription)")
            #endif
        }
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
