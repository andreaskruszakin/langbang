import SwiftUI
import Combine

class VisionCreationState: ObservableObject {
    // Vision attributes
    @Published var identity: String = "identity"
    @Published var action: String = "action"
    @Published var selectedDays: [Int] = [] // 0 = Sunday, 1 = Monday, etc.
    @Published var reminderOn: Bool = false
    @Published var reminderTime: Date = Calendar.current.date(from: DateComponents(hour: 18, minute: 0)) ?? Date()
    
    // Navigation state
    @Published var showIdentitySelection: Bool = false
    @Published var showActionSelection: Bool = false
    @Published var showConfirmation: Bool = false
    @Published var showDaySelector: Bool = false
    @Published var showReminderSetup: Bool = false
    
    // Reset the state
    func reset() {
        identity = "identity"
        action = "action"
        selectedDays = []
        reminderOn = false
        reminderTime = Calendar.current.date(from: DateComponents(hour: 18, minute: 0)) ?? Date()
        
        showIdentitySelection = false
        showActionSelection = false
        showConfirmation = false
        showDaySelector = false
        showReminderSetup = false
    }
    
    // Format days as a comma-separated string for storage
    func getDaysString() -> String {
        return selectedDays.sorted().map(String.init).joined(separator: ",")
    }
    
    // Format time as HH:MM string for storage
    func getReminderTimeString() -> String? {
        if !reminderOn {
            return nil
        }
        
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: reminderTime)
    }
    
    // Check if user can proceed to confirmation
    var canProceedToConfirmation: Bool {
        identity != "identity" && action != "action"
    }
}
