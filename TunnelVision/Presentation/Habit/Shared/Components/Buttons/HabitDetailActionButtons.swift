import SwiftUI

// MARK: - HabitDetailActionButtons

/// Collection of action button views for the habit detail screen
enum HabitDetailActionButtons {
    // MARK: - Paused Actions View
    
    /// Actions shown when habit is paused (End break + Reset)
    struct PausedActionsView: View {
        let onContinue: () -> Void
        let onReset: () -> Void
        
        var body: some View {
            VStack(spacing: 12) {
                ActionButton(title: "End break", icon: "play.fill", style: .primary, action: onContinue)
                HabitSecondaryActions(actions: [
                    HabitSecondaryAction(title: "Reset", action: onReset)
                ])
            }
        }
    }

    // MARK: - Paused Schedule Actions View

    /// Actions shown when a scheduled habit is paused (End break + Complete early)
    struct PausedScheduleActionsView: View {
        let onContinue: () -> Void
        let onEndEarly: () -> Void

        var body: some View {
            VStack(spacing: 12) {
                ActionButton(title: "End break", icon: "play.fill", style: .primary, action: onContinue)
                HabitSecondaryActions(actions: [
                    HabitSecondaryAction(title: "Complete early", action: onEndEarly)
                ])
            }
        }
    }
    
    // MARK: - Active Actions View
    
    /// Actions shown when schedule/timer habit is active (Take a break + Reset)
    struct ActiveActionsView: View {
        let onTakeBreak: () -> Void
        let onReset: () -> Void
        
        var body: some View {
            VStack(spacing: 12) {
                ActionButton(title: "Take a break", icon: "pause.fill", style: .primary, action: onTakeBreak)
                HabitSecondaryActions(actions: [
                    HabitSecondaryAction(title: "Reset", action: onReset)
                ])
            }
        }
    }

    // MARK: - Active Schedule Actions View

    /// Actions shown when a scheduled habit is active (Take a break + Complete early)
    struct ActiveScheduleActionsView: View {
        let onTakeBreak: () -> Void
        let onEndEarly: () -> Void

        var body: some View {
            VStack(spacing: 12) {
                ActionButton(title: "Take a break", icon: "pause.fill", style: .primary, action: onTakeBreak)
                HabitSecondaryActions(actions: [
                    HabitSecondaryAction(title: "Complete early", action: onEndEarly)
                ])
            }
        }
    }
    
    // MARK: - Upcoming Actions View
    
    /// Actions shown for upcoming habits (Start + Disable)
    struct UpcomingActionsView: View {
        let onStart: () -> Void
        let onDisable: () -> Void
        let startTitle: String
        
        var body: some View {
            VStack(spacing: 12) {
                ActionButton(title: startTitle, icon: "play.fill", style: .primary, action: onStart)
                HabitSecondaryActions(actions: [
                    HabitSecondaryAction(title: "Disable for a while", action: onDisable)
                ])
            }
        }
    }
    
    // MARK: - Past Uncompleted Actions View
    
    /// Actions shown for past uncompleted habits (Complete + Disable - no Start since window is over)
    struct PastUncompletedActionsView: View {
        let onComplete: () -> Void
        let onDisable: () -> Void
        
        var body: some View {
            VStack(spacing: 12) {
                ActionButton(title: "Complete", icon: "checkmark.circle.fill", style: .primary, action: onComplete)
                HabitSecondaryActions(actions: [
                    HabitSecondaryAction(title: "Disable for a while", action: onDisable)
                ])
            }
        }
    }
}

// MARK: - Preview

#Preview {
    VStack(spacing: 20) {
        HabitSecondaryActions(actions: [
            HabitSecondaryAction(title: "Undo", action: {})
        ])
        HabitSecondaryActions(actions: [
            HabitSecondaryAction(title: "Reset", action: {})
        ])
        HabitSecondaryActions(actions: [
            HabitSecondaryAction(title: "Disable for a while", action: {})
        ])
        ActionButton(title: "Start", icon: "play.fill", style: .primary, action: {})
        HabitDetailActionButtons.PausedActionsView(onContinue: {}, onReset: {})
    }
    .padding()
    .background(Color.black)
    .preferredColorScheme(.dark)
}
