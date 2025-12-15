import SwiftUI
import UIKit
import Combine

@main
struct TunnelVisionApp: App {
    #if canImport(UIKit)
    @UIApplicationDelegateAdaptor(PushNotificationAppDelegate.self) private var pushDelegate
    #endif
    @Environment(\.scenePhase) private var scenePhase
    // Create a single instance of SupabaseManager for the entire app
    @StateObject private var supabaseManager = SupabaseManager.shared
    @StateObject private var authManager = AuthFlowManager.shared
    @StateObject private var dataCache = DataCache.shared
    @StateObject private var scheduleManager = ScheduleBlockingManager.shared
    @State private var hasCompletedOnboarding = false
    /// Ensures splash shows for at least a short branding duration.
    @State private var minSplashElapsed = false
    /// Track whether schedule sync has been done this launch
    @State private var hasInitializedSchedules = false

    init() {
        // One-time cache clear on next launch to avoid cached 403 bodies from prior render URLs
        let key = "didClearImageDiskCacheOnce"
        let defaults = UserDefaults.standard
        if !defaults.bool(forKey: key) {
            URLCache.shared.removeAllCachedResponses()
            // Also clear our custom ImageCache disk folder if needed
            if let cacheDir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first {
                let diskDir = cacheDir.appendingPathComponent("ImageCache")
                try? FileManager.default.removeItem(at: diskDir)
                try? FileManager.default.createDirectory(at: diskDir, withIntermediateDirectories: true)
            }
            defaults.set(true, forKey: key)
        }
    }

    var body: some Scene {
        WindowGroup {
            Group {
                // 1️⃣ Show splash until auth state is determined AND minimum branding time has passed.
                //    This prevents flicker where OnboardingView briefly appears before MainTabView.
                if !supabaseManager.isInitialized || !minSplashElapsed {
                    WelcomeView(onboardingCompleted: {
                        hasCompletedOnboarding = true
                    })
                    .onAppear {
                        // Minimum splash duration for branding (2 seconds)
                        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                            minSplashElapsed = true
                        }
                    }
                }
                // 2️⃣ Auth check complete — route based on actual authentication state.
                else if supabaseManager.isAuthenticated {
                    // Authenticated: route based on profile completion
                    if authManager.currentState == .complete {
                        MainTabView()
                            .onAppear { print("🚀 Authenticated existing user → Home") }
                    } else {
                        AuthFlowContainerView()
                            .onAppear { print("🧩 Authenticated new user → Onboarding") }
                    }
                }
                // 3️⃣ Not authenticated — show onboarding or login flow.
                else if hasCompletedOnboarding {
                    // Onboarding complete but not authenticated: go to auth flow
                    AuthFlowContainerView()
                        .onAppear {
                            print("🔐 Showing AuthFlowContainerView after onboarding completion (not authenticated)")
                        }
                } else {
                    // Default entry: Welcome screen for new users
                    WelcomeView(onboardingCompleted: {
                        hasCompletedOnboarding = true
                        print("✅ Onboarding completed, proceeding to auth flow")
                    })
                    .onAppear {
                        print("🚀 App launching WelcomeView for non-authenticated user")
                    }
                }
            }
            .appSpinnerStyle() // global ProgressView style
            .environmentObject(supabaseManager)
            .environmentObject(authManager)
            .environmentObject(dataCache)
            .onChange(of: scenePhase) { _, newPhase in
                if newPhase == .active {
                    supabaseManager.refreshSessionWithRetry(retries: 1, delay: 2) { success, error in
                        if !success {
                            print("❌ Auth refresh failed on foreground: \(error ?? "unknown")")
                        }
                    }
                    // Reconcile schedule blocking on foreground
                    Task { @MainActor in
                        await scheduleManager.reconcileOnLaunch()
                    }
                    // Update login streak when app becomes active
                    if supabaseManager.isAuthenticated {
                        Task {
                            do {
                                try await LoginStreakService.shared.recordAppOpen()
                            } catch {
                                #if DEBUG
                                print("⚠️ [LoginStreak] Failed to record app open: \(error)")
                                #endif
                            }
                        }
                    }
                }
            }
            // Sync schedules when user becomes authenticated
            .onChange(of: supabaseManager.isAuthenticated) { _, isAuthenticated in
                if isAuthenticated && !hasInitializedSchedules {
                    hasInitializedSchedules = true
                    Task { @MainActor in
                        await scheduleManager.syncSchedules()
                    }
                }
            }
            // Re-sync schedules when habits change
            .onReceive(NotificationCenter.default.publisher(for: .habitCreated).merge(with: NotificationCenter.default.publisher(for: .habitUpdated)).merge(with: NotificationCenter.default.publisher(for: .habitDeleted))) { _ in
                Task { @MainActor in
                    await scheduleManager.syncSchedules()
                }
            }
            .onOpenURL { url in
                Task {
                    _ = await supabaseManager.handleAuthURL(url)
                }
            }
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
