import SwiftUI
import SpriteKit

struct OnboardingGravityView: View {
    @EnvironmentObject private var authManager: AuthFlowManager

    // Chip data: (emoji, name) - matching VisionSuggestion format
    private let chips = [
        ("💪", "Get Fit"),
        ("🏆", "Peak Health"),
        ("📈", "Career Growth"),
        ("💰", "Build Wealth"),
        ("🚀", "Start Business"),
        ("✨", "Be Better"),
        ("📚", "Learn Skills"),
        ("🧠", "Mental Health"),
        ("❤️", "Relationships"),
        ("🎯", "Be Productive"),
        ("🎨", "Creative Projects"),
        ("🌸", "Daily Wellness"),
        ("🏃", "Run Marathon")
    ]
    
    @State private var scene: GravityChipsScene?
    @State private var selectedChip: ChipData?

    var body: some View {
        ZStack {
            // Dark background
            AppBackground()
            
            // Gravity chips - FULL SCREEN behind everything
            if let scene = scene {
                SpriteView(scene: scene, options: [.allowsTransparency])
                    .ignoresSafeArea(.all)
            }
            
            // Content overlay
            VStack(spacing: 16) {
                // Top bar with skip button
                HStack {
                    Spacer()
                    Button(action: {
                        authManager.proceed(to: .profileScreenTime)
                    }) {
                        Text("Add my own later")
                            .font(.subheadline.weight(.medium))
                            .foregroundColor(.gray)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 16)
                
                // Title + subtitle
                VStack(spacing: 12) {
                    Text("What are you building toward?")
                        .font(.title.weight(.bold))
                        .multilineTextAlignment(.center)
                        .foregroundColor(.white)

                    Text("Pick a goal. We'll help you build the habits and focus to achieve it")
                        .font(.body)
                        .foregroundColor(.gray)
                        .multilineTextAlignment(.center)
                }
                .padding(.horizontal, 24)
                .padding(.top, 24)

                Spacer()

                // Continue button - disabled until a chip is selected
                PrimaryButton(
                    title: "Continue",
                    isDisabled: selectedChip == nil,
                    action: {
                        if let chip = selectedChip {
                            authManager.sessionData.selectedVision = chip.name
                            authManager.sessionData.selectedVisionEmoji = chip.emoji
                        }
                        authManager.proceed(to: .profileScreenTime)
                    }
                )
                .padding(.horizontal, 24)
                .padding(.bottom, 40)
            }
        }
        .onAppear {
            if scene == nil {
                let newScene = GravityChipsScene(chips: chips)
                newScene.onChipSelected = { chip in
                    selectedChip = chip
                }
                scene = newScene
            }
        }
    }
}

#Preview {
    let deps = AppDependencies()
    return OnboardingGravityView()
        .withAppDependencies(deps)
}
