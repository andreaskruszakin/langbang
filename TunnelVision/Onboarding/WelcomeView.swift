import SwiftUI

struct WelcomeView: View {
    @State private var showOnboarding = false
    var onboardingCompleted: () -> Void
    
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            
            VStack(spacing: 16) {
                Spacer()
                
                Image("logo")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 100, height: 100)
                    .foregroundColor(.white)
                
                Text("TUNNELVISION")
                    .font(.title)
                    .fontWeight(.bold)
                    .foregroundColor(.white)
                
                Spacer()
            }
            .padding()
        }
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
