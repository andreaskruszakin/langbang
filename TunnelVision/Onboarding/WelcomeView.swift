import SwiftUI
import TunnelVisionPlay

struct WelcomeView: View {
    @State private var showOnboarding = false
    var onboardingCompleted: () -> Void
    
    var body: some View {
        // Use Play's LaunchView as full-screen splash
        SUI.Pages.LaunchView()
            .ignoresSafeArea()
            .onAppear {
                // Show WelcomeView for 3 seconds then navigate to OnboardingView
                DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                    showOnboarding = true
                }
            }
            .fullScreenCover(isPresented: $showOnboarding) {
                OnboardingView(onboardingCompleted: onboardingCompleted)
            }
    }
}

#Preview {
    WelcomeView(onboardingCompleted: {})
}
