import SwiftUI
import Combine
import UIKit
import SuperwallKit

// MARK: - App-Level Authentication State

/// ✅ Single source of truth for app-level auth state
/// Combines Supabase initialization + authentication into one clear state
enum AppAuthState: Equatable {
    case loading           // Session check in progress
    case authenticated     // User is logged in
    case unauthenticated   // User is logged out
    case needsOnboarding   // First launch, show onboarding
}

@main
struct TunnelVisionApp: App {
    // MARK: - App Delegate
    #if canImport(UIKit)
    @UIApplicationDelegateAdaptor(PushNotificationAppDelegate.self) private var pushDelegate
    #endif
    
    // MARK: - Environment
    @Environment(\.scenePhase) private var scenePhase
    
    // MARK: - Core Dependencies (Composition Root)
    @State private var appDependencies: AppDependencies
    @State private var authManager: AuthFlowManager
    @State private var subscriptionManager: SubscriptionManager
    
    /// Convenience accessor for authStore
    private var authStore: AuthStore { appDependencies.authStore }
    
    // MARK: - App State
    @State private var appAuthState: AppAuthState = .loading
    @State private var hasCompletedOnboarding = false
    @State private var splashAnimationComplete = false
    @State private var minSplashDurationPassed = false
    @State private var hasInitializedSchedules = false
    @State private var scheduleManagerInitialized = false
    @State private var hasReconciledTimerBlocks = false
    
    // MARK: - Computed: Should Show Splash
    /// ✅ Splash stays visible until BOTH conditions met:
    /// 1. Auth state is determined (not .loading)
    /// 2. Minimum splash duration has passed
    private var shouldShowSplash: Bool {
        !splashAnimationComplete
    }
    
    /// ✅ Ready to dismiss splash when auth is determined AND min duration passed
    private var readyToDismissSplash: Bool {
        appAuthState != .loading && minSplashDurationPassed
    }
    
    // MARK: - Init
    
    /// Set to `false` to skip Superwall (and avoid Apple ID sign-in prompt) during development
    private static let enableSuperwallInDebug = true
    
    @MainActor
    init() {
        let deps = AppDependencies()
        AppDependenciesRegistry.shared = deps
        _appDependencies = State(initialValue: deps)
        _authManager = State(initialValue: deps.authFlowManager)
        _subscriptionManager = State(initialValue: deps.subscriptionManager)
#if canImport(UIKit)
        pushDelegate.dependencies = deps
#endif
        // ✅ Initialize cache prewarmer early for instant habit loading
        HabitCachePrewarmer.initialize(dependencies: deps)
        
        // ✅ Configure Superwall SDK
        // Note: Superwall checks StoreKit on configure, which may show Apple ID sign-in on real devices
        // For testing without prompts: Use a StoreKit Configuration File or sign in with Sandbox Account
        #if DEBUG
        if Self.enableSuperwallInDebug {
            Superwall.configure(apiKey: "pk_ITn6UUmTbvzasIXi71hzx")
        }
        #else
        Superwall.configure(apiKey: "pk_ITn6UUmTbvzasIXi71hzx")
        #endif
    }

    var body: some Scene {
        WindowGroup {
            ZStack {
                // ✅ Main content ONLY renders when auth state is known
                // This prevents the login flash
                if appAuthState != .loading {
                    mainContent
                        .transition(.opacity)
                }
                
                // ✅ Splash overlay - stays on top until ready
                if shouldShowSplash {
                    WelcomeView(
                        onAnimationComplete: {
                            splashAnimationComplete = true
                            performDeferredSetup()
                        },
                        // ✅ Animation starts when ready to dismiss
                        readyToAnimate: readyToDismissSplash
                    )
                    .zIndex(1) // ✅ Ensure splash renders on top
                }
            }
            .appSpinnerStyle()
            .environment(\.appDependencies, appDependencies)
            .environment(appDependencies.authStore)
            .environment(authManager)
            .environment(subscriptionManager)
            .environment(appDependencies.giftCardOfferManager)
            .environment(appDependencies.deepLinkManager)
            .onAppear {
                AppDependenciesRegistry.markEnvironmentReady()
                startMinSplashTimer()
                updateAppAuthState(forceInitialized: authStore.isInitialized)
                if authStore.isAuthenticated && authStore.isInitialized {
                    reconcileTimerBlockingIfAuthenticated()
                }
                Task { @MainActor in
                    await appDependencies.habitWidgetActionProcessor.processPendingActions()
                    await appDependencies.habitWidgetSnapshotWriter.refreshToday()
                }
            }
            .onChange(of: authStore.isInitialized) { _, isInitialized in
                #if DEBUG
                print("📡 [App] isInitialized changed to: \(isInitialized)")
                #endif
                if isInitialized {
                    updateAppAuthState(forceInitialized: true)
                }
            }
            .onChange(of: authStore.isAuthenticated) { _, isAuthenticated in
                if authStore.isInitialized {
                    updateAppAuthState(forceInitialized: true)
                }
                handleAuthenticationChange(isAuthenticated)
                if isAuthenticated && authStore.isInitialized {
                    reconcileTimerBlockingIfAuthenticated()
                }
            }
            .onChange(of: scenePhase) { _, newPhase in
                guard newPhase == .active else { return }
                Task { @MainActor in
                    await appDependencies.habitWidgetActionProcessor.processPendingActions()
                    await appDependencies.habitWidgetSnapshotWriter.refreshToday()
                }
            }
            .onReceive(habitChangePublisher) { _ in
                syncSchedulesIfNeeded()
            }
            .onReceive(habitWidgetUpdatePublisher) { _ in
                Task { @MainActor in
                    await appDependencies.habitWidgetSnapshotWriter.refreshToday()
                }
            }
            .onOpenURL { url in
                handleDeepLink(url)
            }
        }
    }
    
    // MARK: - Auth State Updates
    
    /// ✅ Single function to determine app auth state
    /// - Parameter forceInitialized: Pass `true` when called from `.onChange` to avoid race condition
    ///   where the property hasn't updated yet when the callback fires
    private func updateAppAuthState(forceInitialized: Bool = false) {
        let isInitialized = forceInitialized || authStore.isInitialized
        guard isInitialized else {
            appAuthState = .loading
            #if DEBUG
            print("🔐 [AppAuthState] Not initialized yet, staying .loading")
            #endif
            return
        }
        
        #if DEBUG
        print("🔐 [AppAuthState] Updating: isAuth=\(authStore.isAuthenticated), minSplash=\(minSplashDurationPassed)")
        #endif
        
        if authStore.isAuthenticated {
            appAuthState = .authenticated
            #if DEBUG
            print("🔐 [AppAuthState] → .authenticated")
            #endif
        } else if hasCompletedOnboarding {
            appAuthState = .unauthenticated
            #if DEBUG
            print("🔐 [AppAuthState] → .unauthenticated (post-onboarding)")
            #endif
        } else {
            appAuthState = .needsOnboarding
            #if DEBUG
            print("🔐 [AppAuthState] → .needsOnboarding")
            #endif
        }
    }
    
    // MARK: - Splash Timer
    
    /// ✅ Minimum splash duration (prevents jarring flash)
    private func startMinSplashTimer() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
            minSplashDurationPassed = true
            #if DEBUG
            print("⏱️ [Splash] Minimum duration passed")
            #endif
        }
    }
    
    // MARK: - Main Content
    
    @ViewBuilder
    private var mainContent: some View {
        // ✅ Switch on single auth state - no multiple conditionals
        switch appAuthState {
        case .loading:
            // Should not render (guarded above), but fallback
            AppBackground()
            
        case .authenticated:
            // ✅ Show MainTabView ONLY if profile is confirmed complete
            if authManager.currentState == .complete {
                MainTabView(dependencies: appDependencies)
                    .onAppear {
                        #if DEBUG
                        print("🚀 Showing MainTabView (authenticated)")
                        #endif
                    }
            } else if authManager.currentState.isProfileCreation {
                // Show profile flow if explicitly in profile creation state
                AuthFlowContainerView(dependencies: appDependencies)
                    .onAppear {
                        #if DEBUG
                        print("🧩 Showing AuthFlowContainerView (profile setup)")
                        #endif
                    }
            } else if authManager.isCheckingProfile {
                // ✅ While checking profile, show placeholder (splash is likely still visible)
                AppBackground()
                    .onAppear {
                        #if DEBUG
                        print("⏳ Waiting for profile check...")
                        #endif
                    }
            } else {
                // ✅ Authenticated but auth flow not resolved yet; avoid flashing login/onboarding
                AppBackground()
                    .onAppear {
                        authManager.refreshIfAuthenticated()
                        #if DEBUG
                        print("⏳ Waiting for auth flow resolution...")
                        #endif
                    }
            }
            
        case .unauthenticated:
            AuthFlowContainerView(dependencies: appDependencies)
                .onAppear {
                    #if DEBUG
                    print("🔐 Showing AuthFlowContainerView (login)")
                    #endif
                }
            
        case .needsOnboarding:
            OnboardingView(dependencies: appDependencies, onboardingCompleted: {
                hasCompletedOnboarding = true
                updateAppAuthState()
                #if DEBUG
                print("✅ Onboarding completed")
                #endif
            })
            .onAppear {
                #if DEBUG
                print("🚀 Showing OnboardingView")
                #endif
            }
        }
    }
    
    // MARK: - Deferred Setup
    
    private func performDeferredSetup() {
        DispatchQueue.global(qos: .utility).async {
            performOneTimeCacheClear()
        }
        
        if !scheduleManagerInitialized {
            scheduleManagerInitialized = true
            Task { @MainActor in
                await appDependencies.scheduleBlockingManager.reconcileOnLaunch()
            }
        }
    }
    
    // MARK: - Scene Phase Handling
    
    private func handleScenePhaseChange(_ newPhase: ScenePhase) {
        switch newPhase {
        case .active:
            appDependencies.authManager.refreshSessionWithRetry(retries: 1, delay: 2) { _, _ in }
            
            Task { @MainActor in
                await appDependencies.scheduleBlockingManager.reconcileOnLaunch()
            }
            
            // ✅ Auto-complete any scheduled/timer habits that ended while app was closed
            // ✅ And reconcile timer blocking (critical for cold launch)
            reconcileTimerBlockingIfAuthenticated()
        case .inactive, .background:
            // Allow reconciliation to run again when returning to active.
            hasReconciledTimerBlocks = false
        @unknown default:
            break
        }
    }
    
    /// Ensures timer blocking is reconciled when app becomes active AND user is authenticated.
    /// Uses a flag to prevent duplicate reconciliation within the same session.
    private func reconcileTimerBlockingIfAuthenticated() {
        // ⛔ Prevent duplicate calls
        guard !hasReconciledTimerBlocks else { return }
        guard authStore.isAuthenticated else { return }
        let userId = authStore.currentUser?.id ?? appDependencies.client.auth.currentUser?.id
        if userId == nil {
            #if DEBUG
            print("⚠️ [Habits] No user id yet; running local timer recovery only")
            #endif
            Task {
                await appDependencies.habitBlockingService.reconcileActiveTimerBlocks()
            }
            return
        }
        
        // Set flag FIRST to prevent concurrent calls
        hasReconciledTimerBlocks = true
        
        Task {
            await appDependencies.retroactiveCompletionService.completeMissedScheduleHabits()
            await appDependencies.habitBlockingService.reconcileActiveTimerBlocks()
            
            await MainActor.run {
                NotificationCenter.default.post(name: .habitsAutoCompleted, object: nil)
            }
            
            do {
                try await appDependencies.loginStreakService.recordAppOpen()
            } catch {
                #if DEBUG
                print("⚠️ [LoginStreak] Failed: \(error)")
                #endif
            }
        }
    }
    
    // MARK: - Authentication Change
    
    private func handleAuthenticationChange(_ isAuthenticated: Bool) {
        guard isAuthenticated else { return }

        authManager.refreshIfAuthenticated()

        // ✅ Reconcile timer blocking when auth changes to true
        // This catches the case where scene became active before auth was ready
        reconcileTimerBlockingIfAuthenticated()
        
        // ✅ Track trial status and check for gift card offers
        // ✅ Sync premium status to database (for PRO badge visibility to friends)
        Task {
            await appDependencies.giftCardOfferManager.trackTrialStatus()
            await subscriptionManager.syncPremiumStatusToDatabase()
        }

        Task { @MainActor in
            await appDependencies.habitWidgetActionProcessor.processPendingActions()
            await appDependencies.habitWidgetSnapshotWriter.refreshToday()
        }
        
        guard !hasInitializedSchedules else { return }
        hasInitializedSchedules = true
        
        Task { @MainActor in
            await appDependencies.scheduleBlockingManager.syncSchedules()
        }
    }
    
    // MARK: - Habit Changes
    
    private var habitChangePublisher: AnyPublisher<Notification, Never> {
        NotificationCenter.default.publisher(for: .habitCreated)
            .merge(with: NotificationCenter.default.publisher(for: .habitUpdated))
            .merge(with: NotificationCenter.default.publisher(for: .habitDeleted))
            .eraseToAnyPublisher()
    }

    private var habitWidgetUpdatePublisher: AnyPublisher<Notification, Never> {
        let center = NotificationCenter.default
        let publishers: [AnyPublisher<Notification, Never>] = [
            center.publisher(for: .habitCreated).eraseToAnyPublisher(),
            center.publisher(for: .habitUpdated).eraseToAnyPublisher(),
            center.publisher(for: .habitDeleted).eraseToAnyPublisher(),
            center.publisher(for: .habitStarted).eraseToAnyPublisher(),
            center.publisher(for: .habitSkipped).eraseToAnyPublisher(),
            center.publisher(for: .habitUndone).eraseToAnyPublisher(),
            center.publisher(for: .habitProgressUpdated).eraseToAnyPublisher(),
            center.publisher(for: .habitsAutoCompleted).eraseToAnyPublisher(),
            center.publisher(for: .habitBreakStateChanged).eraseToAnyPublisher()
        ]
        return Publishers.MergeMany(publishers).eraseToAnyPublisher()
    }
    
    private func syncSchedulesIfNeeded() {
        Task { @MainActor in
            await appDependencies.scheduleBlockingManager.syncSchedules()
        }
    }
    
    // MARK: - Deep Links
    
    private func handleDeepLink(_ url: URL) {
        // ✅ Handle Superwall deep links first (for paywall previews)
        if Superwall.handleDeepLink(url) {
            return
        }
        
        if appDependencies.deepLinkManager.handleURL(url) {
            return
        }
        Task {
            _ = await appDependencies.authManager.handleAuthURL(url)
        }
    }
}

// MARK: - Deferred Utilities

private func performOneTimeCacheClear() {
    let key = "didClearImageDiskCacheOnce_v2"
    let defaults = UserDefaults.standard
    
    guard !defaults.bool(forKey: key) else { return }
    
    URLCache.shared.removeAllCachedResponses()
    
    if let cacheDir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first {
        let diskDir = cacheDir.appendingPathComponent("ImageCache")
        try? FileManager.default.removeItem(at: diskDir)
        try? FileManager.default.createDirectory(at: diskDir, withIntermediateDirectories: true)
    }
    
    defaults.set(true, forKey: key)
    
    #if DEBUG
    print("✅ [ColdLaunch] Cache cleared")
    #endif
}

// MARK: - Splash Loading View

/// Full-screen splash loading view with app branding (used during app startup)
private struct SplashLoadingView: View {
    var body: some View {
        ZStack {
            AppBackground()
            VStack(spacing: 16) {
                Image("logo")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 100, height: 100)
                    .foregroundStyle(.white)
                Text("TUNNELVISION")
                    .font(.title)
                    .fontWeight(.bold)
                    .foregroundStyle(.white)
                ProgressView()
                    .progressViewStyle(CircularProgressViewStyle(tint: .white))
                    .scaleEffect(1.5)
                    .padding(.top, 20)
            }
            .padding()
        }
    }
}
