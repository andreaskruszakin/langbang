import SwiftUI

struct HabitPrimaryActions: View {
    let kind: HabitDetailViewModel.HabitKind
    let isActive: Bool
    var onStart: () -> Void
    var onComplete: () -> Void
    var onSecondary: () -> Void

    var body: some View {
        VStack(spacing: 8) {
            if isActive {
                primary("✓ Complete", action: onComplete)
                secondary(title: secondaryTitle, icon: secondaryIconName)
            } else {
                primary("▶ Start", action: onStart)
            }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 24)
    }

    private var secondaryTitle: String {
        switch kind {
        case .track: return "Add Progress"
        case .timer: return "Pause"
        case .schedule: return "Take a Break"
        }
    }

    private func primary(_ title: String, action: @escaping () -> Void) -> some View {
        if #available(iOS 26.0, *) {
            return AnyView(
                Button(action: action) {
                    Text(title)
                        .font(.headline)
                        .fontWeight(.semibold)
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
                    Text(title)
                        .font(.headline)
                        .fontWeight(.semibold)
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

    private var secondaryIconName: String {
        switch kind {
        case .track: return "plus"
        case .timer, .schedule: return "pause.fill"
        }
    }

    private func secondary(title: String, icon: String) -> some View {
        Button(action: onSecondary) {
            Label(title, systemImage: icon)
                .font(.headline)
                .fontWeight(.medium)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .foregroundStyle(.white)
        }
        .buttonStyle(.plain) // no background or border
    }
}

#Preview {
    ZStack { Color.black.ignoresSafeArea(); HabitPrimaryActions(kind: .timer, isActive: true, onStart: {}, onComplete: {}, onSecondary: {}) }.preferredColorScheme(.dark)
}
