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
    
    /// Actions shown when habit is paused (Continue + Reset)
    struct PausedActionsView: View {
        let onContinue: () -> Void
        let onReset: () -> Void
        
        var body: some View {
            VStack(spacing: 12) {
                PrimaryButton(title: "Continue", icon: "play.fill", action: onContinue)
                HabitSecondaryActions(actions: [
                    HabitSecondaryAction(title: "Reset", action: onReset)
                ])
            }
        }
    }

    // MARK: - Paused Schedule Actions View

    /// Actions shown when a scheduled habit is paused (Continue + End early)
    struct PausedScheduleActionsView: View {
        let onContinue: () -> Void
        let onEndEarly: () -> Void

        var body: some View {
            VStack(spacing: 12) {
                PrimaryButton(title: "Continue", icon: "play.fill", action: onContinue)
                HabitSecondaryActions(actions: [
                    HabitSecondaryAction(title: "End early", action: onEndEarly)
                ])
            }
        }
    }
    
    // MARK: - Active Actions View
    
    /// Actions shown when schedule/timer habit is active (Pause + Reset)
    struct ActiveActionsView: View {
        let onPause: () -> Void
        let onReset: () -> Void
        
        var body: some View {
            VStack(spacing: 12) {
                PrimaryButton(title: "Pause", icon: "pause.fill", action: onPause)
                HabitSecondaryActions(actions: [
                    HabitSecondaryAction(title: "Reset", action: onReset)
                ])
            }
        }
    }

    // MARK: - Active Schedule Actions View

    /// Actions shown when a scheduled habit is active (Pause + End early)
    struct ActiveScheduleActionsView: View {
        let onPause: () -> Void
        let onEndEarly: () -> Void

        var body: some View {
            VStack(spacing: 12) {
                PrimaryButton(title: "Pause", icon: "pause.fill", action: onPause)
                HabitSecondaryActions(actions: [
                    HabitSecondaryAction(title: "End early", action: onEndEarly)
                ])
            }
        }
    }
    
    // MARK: - Upcoming Actions View
    
    /// Actions shown for upcoming habits (Start + Skip Today)
    struct UpcomingActionsView: View {
        let onStart: () -> Void
        let onSkip: () -> Void
        let startTitle: String
        
        var body: some View {
            VStack(spacing: 12) {
                PrimaryButton(title: startTitle, icon: "play.fill", action: onStart)
                HabitSecondaryActions(actions: [
                    HabitSecondaryAction(title: "Skip today", action: onSkip)
                ])
            }
        }
    }
    
    // MARK: - Past Uncompleted Actions View
    
    /// Actions shown for past uncompleted habits (Complete + Skip - no Start since window is over)
    struct PastUncompletedActionsView: View {
        let onComplete: () -> Void
        let onSkip: () -> Void
        
        var body: some View {
            VStack(spacing: 12) {
                PrimaryButton(title: "Complete", icon: "checkmark.circle.fill", action: onComplete)
                HabitSecondaryActions(actions: [
                    HabitSecondaryAction(title: "Skip", action: onSkip)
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
            HabitSecondaryAction(title: "Skip today", action: {})
        ])
        HabitDetailActionButtons.PrimaryButton(title: "Start", icon: "play.fill", action: {})
        HabitDetailActionButtons.PausedActionsView(onContinue: {}, onReset: {})
    }
    .padding()
    .background(Color.black)
    .preferredColorScheme(.dark)
}
