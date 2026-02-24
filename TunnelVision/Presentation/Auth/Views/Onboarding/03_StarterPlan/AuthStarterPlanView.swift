import SwiftUI
import SpriteKit

/// Starter-plan onboarding step using the same gravity-chip system as goals.
struct AuthStarterPlanView: View {
    @Environment(AuthFlowManager.self) private var authManager

    @State private var scene: AuthGravityChipsScene?
    @State private var selectedChip: ChipData?

    var body: some View {
        ZStack {
            FluidAuroraBackground()

            // Gravity chips - identical interaction layer to goals step
            if let scene = scene {
                SpriteView(scene: scene, options: [.allowsTransparency])
                    .ignoresSafeArea(.all)
            }

            VStack(spacing: 16) {
                Spacer().frame(height: 8)

                VStack(spacing: 12) {
                    Text("Pick one starter habit")
                        .font(.title.weight(.bold))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)

                    Text(personalizedBodyText)
                        .font(.body)
                        .foregroundStyle(.gray)
                        .multilineTextAlignment(.center)
                }
                .padding(.horizontal, 24)
                .padding(.top, 8)

                Spacer()

                VStack(alignment: .leading, spacing: 10) {
                    ActionButton(
                        title: "Continue",
                        isLoading: authManager.isSavingStarterHabit,
                        isDisabled: selectedChip == nil || authManager.isSavingStarterHabit,
                        action: {
                            if let chip = selectedChip {
                                authManager.sessionData.selectedStarterHabit = chip.name
                                authManager.sessionData.selectedStarterHabitEmoji = chip.emoji
                            }
                            Task {
                                await authManager.persistStarterHabitAndContinue()
                            }
                        }
                    )

                    if let starterHabitError = authManager.starterHabitErrorMessage {
                        Text(starterHabitError)
                            .font(.footnote)
                            .foregroundStyle(.orange)
                            .multilineTextAlignment(.leading)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    Text("You can adjust this setting later.")
                        .font(.footnote)
                        .foregroundStyle(.gray)
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 16)
            }
        }
        .onAppear {
            authManager.clearStarterHabitError()
            configureSceneIfNeeded()
        }
        .onChange(of: recommendedHabitChipIds) {
            configureSceneIfNeeded()
        }
        .onChange(of: selectedChip?.id) {
            authManager.clearStarterHabitError()
        }
    }

    private var recommendedHabitChips: [ChipData] {
        OnboardingRecommendations.starterHabitChips(
            for: authManager.sessionData.selectedVision,
            answerProfile: authManager.sessionData.answerProfile,
            limit: 13
        ).map {
            ChipData(emoji: $0.emoji, name: $0.name)
        }
    }

    private var recommendedHabitChipIds: [String] {
        recommendedHabitChips.map(\.id)
    }

    private func configureSceneIfNeeded() {
        let chips = recommendedHabitChips
        guard !chips.isEmpty else { return }

        if scene?.chipData != chips {
            let newScene = AuthGravityChipsScene(chipData: chips)
            newScene.onChipSelected = { chip in
                selectedChip = chip
            }
            scene = newScene
        } else {
            scene?.onChipSelected = { chip in
                selectedChip = chip
            }
        }

        if let selectedStarterHabit = authManager.sessionData.selectedStarterHabit,
           let matchedChip = chips.first(where: { $0.name == selectedStarterHabit }) {
            selectedChip = matchedChip
            scene?.updateSelection(chipId: matchedChip.id)
        } else {
            scene?.updateSelection(chipId: selectedChip?.id)
        }
    }

    private var selectedGoal: String? {
        guard let goal = authManager.sessionData.selectedVision?.trimmingCharacters(in: .whitespacesAndNewlines),
              !goal.isEmpty else {
            return nil
        }
        return goal
    }

    private var personalizedBodyText: String {
        guard let goal = selectedGoal else {
            return "Pick one habit to start first. We'll personalize your routine around it."
        }

        return "For \(goal), pick one habit to start first. We'll personalize your routine around it."
    }
}

#Preview {
    let deps = MockAppContainer()
    AuthStarterPlanView()
        .withAppContainer(deps)
}
