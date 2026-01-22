import SwiftUI

// MARK: - HabitDetailActionButtons

/// Collection of action button views for the habit detail screen
enum HabitDetailActionButtons {
    // MARK: - Primary Action Button
    
    /// Primary action button with iOS 26+ glass style or fallback
    struct PrimaryButton: View {
        let title: String
        let icon: String
        let action: () -> Void
        
        var body: some View {
            if #available(iOS 26.0, *) {
                Button(action: action) {
                    HStack(spacing: 8) {
                        Image(systemName: icon)
                            .font(.system(size: 16, weight: .semibold))
                        Text(title)
                            .font(.headline)
                            .fontWeight(.semibold)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 2)
                    .foregroundStyle(.black)
                }
                .buttonStyle(.glassProminent)
                .tint(.white)
                .controlSize(.large)
            } else {
                Button(action: action) {
                    HStack(spacing: 8) {
                        Image(systemName: icon)
                            .font(.system(size: 16, weight: .semibold))
                        Text(title)
                            .font(.headline)
                            .fontWeight(.semibold)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                }
                .buttonStyle(.borderedProminent)
                .tint(.white)
                .foregroundStyle(.black)
                .clipShape(Capsule())
            }
        }
    }
    
    // MARK: - Paused Actions View
    
    /// Actions shown when habit is paused (End break + Reset)
    struct PausedActionsView: View {
        let onContinue: () -> Void
        let onReset: () -> Void
        
        var body: some View {
            VStack(spacing: 12) {
                PrimaryButton(title: "End break", icon: "play.fill", action: onContinue)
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
                PrimaryButton(title: "End break", icon: "play.fill", action: onContinue)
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
                PrimaryButton(title: "Take a break", icon: "pause.fill", action: onTakeBreak)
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
                PrimaryButton(title: "Take a break", icon: "pause.fill", action: onTakeBreak)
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
                PrimaryButton(title: startTitle, icon: "play.fill", action: onStart)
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
                PrimaryButton(title: "Complete", icon: "checkmark.circle.fill", action: onComplete)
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
        HabitDetailActionButtons.PrimaryButton(title: "Start", icon: "play.fill", action: {})
        HabitDetailActionButtons.PausedActionsView(onContinue: {}, onReset: {})
    }
    .padding()
    .background(Color.black)
    .preferredColorScheme(.dark)
}
