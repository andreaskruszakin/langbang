import SwiftUI

@main
struct TunnelVisionApp: App {
    // Create a single instance of SupabaseManager for the entire app
    @StateObject private var supabaseManager = SupabaseManager.shared
    @StateObject private var authManager = AuthFlowManager.shared
    @StateObject private var dataCache = DataCache.shared
    @State private var hasCompletedOnboarding = false

    var body: some Scene {
        WindowGroup {
            Group {
                if !supabaseManager.isInitialized {
                    // Show loading while checking authentication
                    LoadingView()
                } else if supabaseManager.isAuthenticated {
                    // User is logged in, go directly to MainTabView
                    MainTabView()
                        .onAppear {
                            print("🚀 App showing HomeView for authenticated user")
                        }
                } else if hasCompletedOnboarding {
                    // User completed onboarding but not authenticated, show MainTabView
                    MainTabView()
                        .onAppear {
                            print("🚀 App showing HomeView after onboarding completion")
                        }
                } else {
                    // User not authenticated and hasn't completed onboarding, show WelcomeView
                    WelcomeView(onboardingCompleted: {
                        hasCompletedOnboarding = true
                        print("✅ Onboarding completed, navigating to HomeView")
                    })
                    .onAppear {
                        print("🚀 App launching WelcomeView for non-authenticated user")
                    }
                }
            }
            .environmentObject(supabaseManager)
            .environmentObject(authManager)
            .environmentObject(dataCache)
        }
    }
}

// Simple loading view to show while checking authentication
struct LoadingView: View {
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            
            VStack(spacing: 16) {
                Image("logo")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 100, height: 100)
                    .foregroundColor(.white)
                
                Text("TUNNELVISION")
                    .font(.title)
                    .fontWeight(.bold)
                    .foregroundColor(.white)
                
                ProgressView()
                    .progressViewStyle(CircularProgressViewStyle(tint: .white))
                    .scaleEffect(1.5)
                    .padding(.top, 20)
            }
            .padding()
        }
    }
}
