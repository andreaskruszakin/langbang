import SwiftUI

struct HabitPrimaryActions: View {
    let kind: HabitDetailViewModel.HabitKind
    let isActive: Bool
    var onStart: () -> Void
    var onComplete: () -> Void
    var onDisable: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            if isActive {
                // Active state: Complete button + Disable text button
                ActionButton(title: "Complete", icon: "checkmark.circle.fill", style: .primary, action: onComplete)
                HabitSecondaryActions(actions: [
                    HabitSecondaryAction(title: "Disable for a while", action: onDisable)
                ])
            } else {
                // Not started: just Start button
                ActionButton(title: "Start", icon: "play.fill", style: .primary, action: onStart)
            }
        }
    }
}

#Preview {
    ZStack {
        AppBackground()
        VStack(spacing: 32) {
            VStack {
                Text("Not started").foregroundStyle(.gray)
                HabitPrimaryActions(kind: .timer, isActive: false, onStart: {}, onComplete: {}, onDisable: {})
            }
            VStack {
                Text("Active").foregroundStyle(.gray)
                HabitPrimaryActions(kind: .timer, isActive: true, onStart: {}, onComplete: {}, onDisable: {})
            }
        }
        .padding()
    }
    .preferredColorScheme(.dark)
}
