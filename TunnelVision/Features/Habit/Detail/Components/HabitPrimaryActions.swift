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
                primaryButton("Complete", icon: "checkmark.circle.fill", action: onComplete)
                HabitSecondaryActions(actions: [
                    HabitSecondaryAction(title: "Disable for a while", action: onDisable)
                ])
            } else {
                // Not started: just Start button
                primaryButton("Start", icon: "play.fill", action: onStart)
            }
        }
    }

    private func primaryButton(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        if #available(iOS 26.0, *) {
            return AnyView(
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
            )
        } else {
            return AnyView(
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
            )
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
