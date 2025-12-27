import SwiftUI

struct HabitPrimaryActions: View {
    let kind: HabitDetailViewModel.HabitKind
    let isActive: Bool
    var onStart: () -> Void
    var onComplete: () -> Void
    var onSkip: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            if isActive {
                // Active state: Complete button + Skip text button
                primaryButton("Complete", icon: "checkmark.circle.fill", action: onComplete)
                skipButton()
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

    private func skipButton() -> some View {
        Button(action: onSkip) {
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

#Preview {
    ZStack {
        Color.black.ignoresSafeArea()
        VStack(spacing: 32) {
            VStack {
                Text("Not started").foregroundStyle(.gray)
                HabitPrimaryActions(kind: .timer, isActive: false, onStart: {}, onComplete: {}, onSkip: {})
            }
            VStack {
                Text("Active").foregroundStyle(.gray)
                HabitPrimaryActions(kind: .timer, isActive: true, onStart: {}, onComplete: {}, onSkip: {})
            }
        }
        .padding()
    }
    .preferredColorScheme(.dark)
}
