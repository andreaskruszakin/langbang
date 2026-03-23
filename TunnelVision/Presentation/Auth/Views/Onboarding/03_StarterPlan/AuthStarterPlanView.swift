import SwiftUI
import SpriteKit

/// Summary step that celebrates the starter habits the user already chose.
struct AuthStarterPlanView: View {
    @Environment(AuthFlowManager.self) private var authManager

    @State private var scene: AuthGravityChipsScene?

    var body: some View {
        ZStack {
            FluidAuroraBackground()

            VStack(spacing: 18) {
                Spacer().frame(height: 8)

                VStack(spacing: 12) {
                    Text("Your starter habits are ready.")
                        .font(.title.weight(.bold))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)

                    Text(bodyCopy)
                        .font(.body)
                        .foregroundStyle(.gray)
                        .multilineTextAlignment(.center)
                }
                .padding(.horizontal, 24)
                .padding(.top, 8)

                ZStack(alignment: .bottom) {
                    chipStage
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                        .padding(.horizontal, 8)
                        .padding(.top, 12)

                    VStack(alignment: .leading, spacing: 10) {
                        ActionButton(
                            title: "Continue",
                            action: authManager.continueOnboarding
                        )

                        Text(footerCopy)
                            .font(.footnote)
                            .foregroundStyle(.gray)
                            .multilineTextAlignment(.leading)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(.horizontal, 24)
                    .padding(.bottom, 16)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .onAppear(perform: configureSceneIfNeeded)
        .onChange(of: starterHabitChipIds) {
            configureSceneIfNeeded()
        }
    }

    @ViewBuilder
    private var chipStage: some View {
        if let scene {
            SpriteView(scene: scene, options: [.allowsTransparency])
                .clipShape(.rect(cornerRadius: 36))
                .mask(
                    LinearGradient(
                        stops: [
                            .init(color: .clear, location: 0.0),
                            .init(color: .white, location: 0.14),
                            .init(color: .white, location: 0.86),
                            .init(color: .clear, location: 1.0)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .allowsHitTesting(false)
        } else {
            Color.clear
        }
    }

    private var starterHabitSummaries: [OnboardingSelectedHabit] {
        if !authManager.sessionData.selectedStarterHabits.isEmpty {
            return sortedStarterHabits(authManager.sessionData.selectedStarterHabits)
        }

        return OnboardingRecommendations.starterHabitChips(
            for: authManager.sessionData.selectedVision,
            answerProfile: authManager.sessionData.answerProfile,
            limit: recommendedHabitLimit
        ).map {
            OnboardingSelectedHabit(title: $0.name, emoji: $0.emoji)
        }
    }

    private var starterHabitChips: [ChipData] {
        starterHabitSummaries.map { ChipData(emoji: $0.emoji, name: $0.title) }
    }

    private var starterHabitChipIds: [String] {
        starterHabitChips.map(\.id)
    }

    private func configureSceneIfNeeded() {
        let chips = starterHabitChips
        guard !chips.isEmpty else { return }

        if scene?.chipData != chips {
            scene = AuthGravityChipsScene(
                chipData: chips,
                groundHeightRatio: 0.19,
                spawnHeightRatio: 1.0,
                spawnTopInset: 6
            )
        }
    }

    private var bodyCopy: String {
        let habitCount = starterHabitSummaries.count
        switch habitCount {
        case 0:
            return "We’ve lined up your first habits so starting feels clear, simple, and doable."
        case 1:
            return "You picked a strong first move. Starting with one clear habit makes consistency easier."
        default:
            return "These are the habits you chose to start with. Small wins first, then momentum takes over."
        }
    }

    private var footerCopy: String {
        "You can refine these anytime, but this is a strong place to begin."
    }

    private var recommendedHabitLimit: Int {
        max(1, min(3, authManager.sessionData.answerProfile.focusAreas.count))
    }

    private func sortedStarterHabits(_ habits: [OnboardingSelectedHabit]) -> [OnboardingSelectedHabit] {
        let focusAreaOrder = FocusArea.allCases
        return habits.sorted { lhs, rhs in
            let lhsIndex = lhs.focusArea.flatMap { focusAreaOrder.firstIndex(of: $0) } ?? Int.max
            let rhsIndex = rhs.focusArea.flatMap { focusAreaOrder.firstIndex(of: $0) } ?? Int.max
            if lhsIndex == rhsIndex {
                return lhs.title < rhs.title
            }
            return lhsIndex < rhsIndex
        }
    }
}

// MARK: - Previews

#Preview {
    let deps = MockAppContainer()
    deps.observableAuthFlowManager.sessionData.selectedStarterHabits = [
        OnboardingSelectedHabit(title: "50 Pushups", emoji: "💪", focusArea: .exercise),
        OnboardingSelectedHabit(title: "No blue light after 8pm", emoji: "📱", focusArea: .sleep),
        OnboardingSelectedHabit(title: "Meditate for 5 minutes", emoji: "🧘", focusArea: .learning)
    ]

    return AuthStarterPlanView()
        .withAppContainer(deps)
}
