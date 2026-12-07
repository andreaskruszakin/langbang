import SwiftUI

/// Widget setup screen used in onboarding and as a one-time post-login sheet.
struct AuthWidgetSetupView: View {
    @Environment(AuthFlowManager.self) private var authManager

    private let onContinue: (() -> Void)?

    init(
        onContinue: (() -> Void)? = nil
    ) {
        self.onContinue = onContinue
    }

    var body: some View {
        ZStack {
            FluidAuroraBackground()

            VStack(spacing: 0) {
                Spacer().frame(height: 48)

                Spacer()

                VStack(spacing: 12) {
                    MediumWidgetPlaceholderCard()
                        .frame(maxWidth: 560)
                        .frame(maxHeight: 160)
                        .padding(.bottom, 8)

                    Text("TunnelVision widget")
                        .font(.title.weight(.bold))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)

                    Text("Pin your daily focus to the Home Screen so your next action is always one tap away.")
                        .font(.body)
                        .foregroundStyle(.white.opacity(0.72))
                        .shadow(color: .black.opacity(0.45), radius: 2, x: 0, y: 1)
                        .multilineTextAlignment(.center)
                        .lineLimit(nil)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 24)

                Spacer()

                ActionButton(title: "Continue") { handleContinue() }
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
            }
        }
    }

    private func handleContinue() {
        if let onContinue {
            onContinue()
        } else {
            authManager.continueOnboarding()
        }
    }
}

private struct MediumWidgetPlaceholderCard: View {
    private struct HabitItem: Identifiable {
        var id: String { name }
        let emoji: String
        let name: String
        let subtitle: String
    }

    private let habits: [HabitItem] = [
        .init(emoji: "💧", name: "Drink Water", subtitle: "Today"),
        .init(emoji: "🏃", name: "Exercise", subtitle: "Today"),
        .init(emoji: "📝", name: "Journal", subtitle: "Today")
    ]

    private let accentBlue = Color(red: 0/255, green: 122/255, blue: 255/255)
    private let accentBlueLight = Color(red: 45/255, green: 155/255, blue: 255/255)
    private let cardBackground = Color(red: 38/255, green: 38/255, blue: 40/255)

    var body: some View {
        HStack(alignment: .top, spacing: 6) {
            sidebar

            VStack(spacing: 4) {
                ForEach(habits) { habit in
                    row(habit)
                }
            }
            .padding(.trailing, 10)
            .padding(.vertical, 10)
        }
        .background(.black.opacity(0.4))
        .clipShape(.rect(cornerRadius: 22))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(.white.opacity(0.08), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.24), radius: 16, x: 0, y: 8)
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Habits")
                .font(.footnote.weight(.bold))
                .foregroundStyle(.white)
                .padding(.top, 12)
                .padding(.leading, 10)

            Spacer(minLength: 0)

            HStack(spacing: 2) {
                Image(systemName: "plus")
                Text("Habit")
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 8)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity)
            .background(.white.opacity(0.18), in: .rect(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(.white.opacity(0.24), lineWidth: 1)
            )
            .padding(8)
        }
        .frame(width: 102)
        .background(
            LinearGradient(
                colors: [accentBlue, accentBlueLight],
                startPoint: .top,
                endPoint: .bottom
            )
        )
        .clipShape(.rect(cornerRadius: 18))
        .padding(.leading, 10)
        .padding(.vertical, 10)
    }

    private func row(_ item: HabitItem) -> some View {
        HStack(spacing: 8) {
            Text(item.emoji)
                .font(.body)

            VStack(alignment: .leading, spacing: 1) {
                Text(item.name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)

                Text(item.subtitle)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.gray)
                    .lineLimit(1)
            }

            Spacer(minLength: 0)

            widgetCheckmarkIndicator
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
        .background(cardBackground, in: .rect(cornerRadius: 14))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(.white.opacity(0.08), lineWidth: 1)
        )
    }

    private var widgetCheckmarkIndicator: some View {
        ZStack {
            Circle()
                .stroke(
                    .white.opacity(0.3),
                    style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [2, 2])
                )
                .frame(width: 22, height: 22)

            Image(systemName: "checkmark")
                .font(.caption2.weight(.heavy))
                .foregroundStyle(.white)
        }
    }
}

#Preview {
    let deps = MockAppContainer()
    AuthWidgetSetupView()
        .withAppContainer(deps)
}

private struct AuthWidgetSetupSheetPreviewHost: View {
    @State private var isPresented = true

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                Text("Habits Home")
                    .font(.title2.weight(.bold))
                    .foregroundStyle(.white)
                Text("Widget setup should appear as a one-time sheet.")
                    .font(.subheadline)
                    .foregroundStyle(.gray)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .padding(.top, 40)
            .appBackground()
        }
        .sheet(isPresented: $isPresented) {
            AuthWidgetSetupView(
                onContinue: { isPresented = false }
            )
            .presentationDetents([.fraction(0.7)])
            .presentationDragIndicator(.visible)
        }
    }
}

#Preview("Widget Sheet From Home") {
    let deps = MockAppContainer()
    AuthWidgetSetupSheetPreviewHost()
        .withAppContainer(deps)
}
