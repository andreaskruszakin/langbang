import SwiftUI

// MARK: - HabitDetailActionButtons

/// Collection of action button views for the habit detail screen
enum HabitDetailActionButtons {
    
    // MARK: - Undo Button
    
    /// Button to undo a completed or skipped habit
    struct UndoButton: View {
        let action: () -> Void
        
        var body: some View {
            Button(action: action) {
                HStack(spacing: 8) {
                    Image(systemName: "arrowshape.turn.up.backward.fill")
                        .font(.headline)
                    Text("Undo")
                        .font(.headline)
                        .fontWeight(.semibold)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .foregroundStyle(.white.opacity(0.7))
            }
            .buttonStyle(.plain)
        }
    }
    
    // MARK: - Reset Button
    
    /// Button to reset habit progress
    struct ResetButton: View {
        let action: () -> Void
        
        var body: some View {
            Button(action: action) {
                HStack(spacing: 8) {
                    Image(systemName: "arrow.counterclockwise")
                        .font(.headline)
                    Text("Reset")
                        .font(.headline)
                        .fontWeight(.semibold)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .foregroundStyle(.white.opacity(0.7))
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - End Early Button

    /// Button to end a scheduled habit early (completes the habit)
    struct EndEarlyButton: View {
        let action: () -> Void

        var body: some View {
            Button(action: action) {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.headline)
                    Text("End early")
                        .font(.headline)
                        .fontWeight(.semibold)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .foregroundStyle(.white.opacity(0.7))
            }
            .buttonStyle(.plain)
        }
    }
    
    // MARK: - Skip Today Button
    
    /// Button to skip a habit for today
    struct SkipTodayButton: View {
        let action: () -> Void
        
        var body: some View {
            Button(action: action) {
                HStack(spacing: 6) {
                    Image(systemName: "forward.fill")
                        .font(.system(size: 12, weight: .semibold))
                    Text("Skip today")
                        .font(.subheadline)
                        .fontWeight(.semibold)
                }
                .foregroundStyle(.white.opacity(0.7))
            }
            .buttonStyle(.plain)
        }
    }
    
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
                ResetButton(action: onReset)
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
                EndEarlyButton(action: onEndEarly)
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
                ResetButton(action: onReset)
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
                EndEarlyButton(action: onEndEarly)
            }
        }
    }
    
    // MARK: - Upcoming Actions View
    
    /// Actions shown for upcoming habits (Start + Skip Today)
    struct UpcomingActionsView: View {
        let onStart: () -> Void
        let onSkip: () -> Void
        
        var body: some View {
            VStack(spacing: 12) {
                PrimaryButton(title: "Start", icon: "play.fill", action: onStart)
                SkipTodayButton(action: onSkip)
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
                SkipButton(action: onSkip)
            }
        }
    }
    
    // MARK: - Skip Button (for past habits)
    
    /// Skip button for past uncompleted habits
    struct SkipButton: View {
        let action: () -> Void
        
        var body: some View {
            Button(action: action) {
                HStack(spacing: 6) {
                    Image(systemName: "forward.fill")
                        .font(.system(size: 12, weight: .semibold))
                    Text("Skip")
                        .font(.subheadline)
                        .fontWeight(.semibold)
                }
                .foregroundStyle(.white.opacity(0.7))
            }
            .buttonStyle(.plain)
        }
    }
}

// MARK: - Preview

#Preview {
    VStack(spacing: 20) {
        HabitDetailActionButtons.UndoButton(action: {})
        HabitDetailActionButtons.ResetButton(action: {})
        HabitDetailActionButtons.SkipTodayButton(action: {})
        HabitDetailActionButtons.PrimaryButton(title: "Start", icon: "play.fill", action: {})
        HabitDetailActionButtons.PausedActionsView(onContinue: {}, onReset: {})
    }
    .padding()
    .background(Color.black)
    .preferredColorScheme(.dark)
}
