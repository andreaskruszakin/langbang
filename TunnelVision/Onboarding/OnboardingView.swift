import SwiftUI

struct OnboardingView: View {
    @State private var currentPage = 0
    @Environment(\.dismiss) private var dismiss
    @State private var navigateToAuthFlow = false
    var onboardingCompleted: () -> Void
    
    // Content for each onboarding page
    private let pages: [(image: String, title: String, subtitle: String)] = [
        (image: "onboardingCard1", title: "Check in daily", subtitle: "build the habit"),
        (image: "onboardingCard2", title: "Snap proof", subtitle: "Stay accountable"),
        (image: "onboardingCard3", title: "You're not doing", subtitle: "this alone")
    ]
    
    // Border color for Continue button
    private let borderColor = Color(red: 0.34, green: 0.34, blue: 0.34)
    
    var body: some View {
        ZStack {
            // Background
            Color.black.ignoresSafeArea()
            
            VStack(spacing: 0) {
                // Header with centered title and right-aligned Skip button
                ZStack {
                    Text("TUNNELVISION")
                        .font(.title3)
                        .fontWeight(.bold)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                    
                    HStack {
                        Spacer()
                        
                        Button("Skip") {
                            completeOnboarding()
                        }
                        .font(.subheadline)
                        .foregroundColor(.gray)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 16)
                
                // TabView for swipeable content
                TabView(selection: $currentPage) {
                    ForEach(0..<pages.count, id: \.self) { index in
                        OnboardingCardView(
                            image: pages[index].image,
                            title: pages[index].title,
                            subtitle: pages[index].subtitle
                        )
                        .tag(index)
                    }
                }
                .tabViewStyle(PageTabViewStyle(indexDisplayMode: .never))
                .animation(.easeInOut, value: currentPage)
                
                // Page indicators
                HStack(spacing: 8) {
                    ForEach(0..<pages.count, id: \.self) { index in
                        Circle()
                            .fill(currentPage == index ? Color.white : Color.gray.opacity(0.5))
                            .frame(width: 8, height: 8)
                    }
                }
                .padding(.top, 20)
                
                // Button with conditional styling
                Button(action: {
                    if currentPage < pages.count - 1 {
                        withAnimation {
                            currentPage += 1
                        }
                    } else {
                        completeOnboarding()
                    }
                }) {
                    Text(currentPage == pages.count - 1 ? "Get Started" : "Continue")
                        .font(.headline)
                        .foregroundColor(currentPage == pages.count - 1 ? .black : .white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(
                            currentPage == pages.count - 1 ? 
                                Color.white :  // White background for Get Started
                                Color.clear    // No background for Continue
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 16)
                                .stroke(
                                    currentPage == pages.count - 1 ? 
                                        Color.clear :  // No border for Get Started
                                        borderColor,   // Border for Continue
                                    lineWidth: currentPage == pages.count - 1 ? 0 : 2
                                )
                        )
                        .cornerRadius(16)
                        .padding(.horizontal, 20)
                }
                .padding(.vertical, 20)
            }
        }
        .fullScreenCover(isPresented: $navigateToAuthFlow) {
            AuthFlowContainerView()
        }
    }
    
    private func completeOnboarding() {
        // Save that onboarding is complete (could use UserDefaults here)
        navigateToAuthFlow = true
        onboardingCompleted()
    }
}

// Reusable component for each onboarding card
struct OnboardingCardView: View {
    let image: String
    let title: String
    let subtitle: String
    
    var body: some View {
        VStack(spacing: 24) {
            // Image
            Image(image)
                .resizable()
                .scaledToFit()
                .clipShape(RoundedRectangle(cornerRadius: 24))
                .padding(.horizontal, 20)
            
            Spacer()
            
            // Title and subtitle
            VStack(spacing: 0) {
                Text(title)
                    .font(.system(size: 36, weight: .bold))
                    .foregroundColor(.white)
                    .multilineTextAlignment(.center)
                
                Text(subtitle)
                    .font(.system(size: 36, weight: .bold))
                    .foregroundColor(.white)
                    .multilineTextAlignment(.center)
            }
            .padding(.bottom, 0)
        }
        .padding()
    }
}

#Preview {
    OnboardingView(onboardingCompleted: {})
}
