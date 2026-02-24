import SwiftUI
import SpriteKit

struct AuthOnboardingGoalsView: View {
    @Environment(AuthFlowManager.self) private var authManager

    @State private var scene: AuthGravityChipsScene?
    @State private var selectedChip: ChipData?

    var body: some View {
        ZStack {
            FluidAuroraBackground()
            
            // Gravity chips - FULL SCREEN behind everything
            if let scene = scene {
                SpriteView(scene: scene, options: [.allowsTransparency])
                    .ignoresSafeArea(.all)
            }
            
            // Content overlay
            VStack(spacing: 16) {
                Spacer().frame(height: 8)

                // Title + subtitle
                VStack(spacing: 12) {
                    Text("What are you building toward?")
                        .font(.title.weight(.bold))
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.white)

                    Text("Pick one vision")
                        .font(.body)
                        .foregroundStyle(.gray)
                        .multilineTextAlignment(.center)
                }
                .padding(.horizontal, 24)
                .padding(.top, 8)

                Spacer()

                VStack(alignment: .leading, spacing: 10) {
                    // Continue button - disabled until a chip is selected
                    ActionButton(
                        title: "Continue",
                        isDisabled: selectedChip == nil,
                        action: {
                            if let chip = selectedChip {
                                authManager.sessionData.selectedVision = chip.name
                                authManager.sessionData.selectedVisionEmoji = chip.emoji
                            }
                            authManager.continueOnboarding()
                        }
                    )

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
            configureSceneIfNeeded()
        }
        .onChange(of: recommendedChipIds) {
            configureSceneIfNeeded()
        }
    }

    private var recommendedGoalChips: [ChipData] {
        OnboardingRecommendations.goalChips(
            from: authManager.sessionData.answerProfile,
            limit: 13
        ).map {
            ChipData(emoji: $0.emoji, name: $0.name)
        }
    }

    private var recommendedChipIds: [String] {
        recommendedGoalChips.map(\.id)
    }

    private func configureSceneIfNeeded() {
        let chips = recommendedGoalChips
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

        if let selectedVision = authManager.sessionData.selectedVision,
           let matchedChip = chips.first(where: { $0.name == selectedVision }) {
            selectedChip = matchedChip
            scene?.updateSelection(chipId: matchedChip.id)
        } else {
            scene?.updateSelection(chipId: selectedChip?.id)
        }
    }
}

#Preview {
    let deps = MockAppContainer()
    AuthOnboardingGoalsView()
        .withAppContainer(deps)
}
