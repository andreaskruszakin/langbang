import SwiftUI
import Combine
import UIKit

// MARK: - App-Level Authentication State

enum AppLaunchStorageKeys {
    static let hasCompletedInitialOnboarding = "TunnelVision.hasCompletedInitialOnboarding"
}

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
    @State private var appDependencies: AppContainerProtocol
    @State private var authManager: AuthFlowManager
    
    /// Convenience accessor for authStore
    private var authStore: AuthStore { appDependencies.observableAuthStore }
    
    // MARK: - App State
    @State private var appAuthState: AppAuthState = .loading
    @AppStorage(AppLaunchStorageKeys.hasCompletedInitialOnboarding)
    private var hasCompletedOnboarding = false
    @State private var splashAnimationComplete = false
    @State private var minSplashDurationPassed = false
    @State private var hasInitializedSchedules = false
    @State private var scheduleManagerInitialized = false
    @State private var hasReconciledTimerBlocks = false
    @State private var blockingRefreshTask: Task<Void, Never>?
    @State private var blockingRefreshQueued = false
    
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
    
    @MainActor
    init() {
        let config: AppConfigProtocol = DemoMode.isEnabled ? MockConfig() : LiveConfig()
        let deps = DemoMode.isEnabled ? DemoMode.makeContainer() : AppContainer(config: config)
        
        _appDependencies = State(initialValue: deps)
        _authManager = State(initialValue: deps.observableAuthFlowManager)
        
        #if canImport(UIKit)
        pushDelegate.dependencies = deps
        #endif
        
        // ✅ Run app setup
        let setup = AppSetup(container: deps, config: config)
        setup.bootstrap()

        if DemoMode.startsAtFirstScreen {
            hasCompletedOnboarding = false
        }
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
            .environment(\.appDependencies, Optional(appDependencies as PresentationDependencyFactory))
            .environment(\.offersHabitSave, DemoMode.showsFirstRun)
            .environment(appDependencies.observableAuthStore)
            .environment(appDependencies.avatarStore)
            .environment(appDependencies.imageCache as? ImageCache ?? ImageCache())
            .environment(authManager)
            .environment(appDependencies.observableGiftCardOfferManager)
            .environment(appDependencies.observableDeepLinkManager)
            .task {
                await refreshWidgetArtifacts()
            }
            .onAppear {
                startMinSplashTimer()
                updateAppAuthState(forceInitialized: authStore.isInitialized)
                appDependencies.observableDeepLinkManager.checkPendingShieldDeepLink()
                if authStore.isAuthenticated && authStore.isInitialized {
                    refreshBlockingState()
                    reconcileTimerBlockingIfAuthenticated()
                }
            }
            .onChange(of: authStore.isInitialized) { _, isInitialized in
                #if DEBUG
                print("📡 [App] isInitialized changed to: \(isInitialized)")
                #endif
                if isInitialized {
                    updateAppAuthState(forceInitialized: true)
                    if authStore.isAuthenticated {
                        refreshBlockingState()
                    }
                }
            }
            .onChange(of: authStore.isAuthenticated) { _, isAuthenticated in
                if isAuthenticated, !hasCompletedOnboarding {
                    hasCompletedOnboarding = true
                    appDependencies.system.analyticsService?.logEvent("onboarding_completed", parameters: nil)
                }
                if authStore.isInitialized {
                    updateAppAuthState(forceInitialized: true)
                }
                handleAuthenticationChange(isAuthenticated)
                if isAuthenticated && authStore.isInitialized {
                    reconcileTimerBlockingIfAuthenticated()
                }
            }
            .onChange(of: scenePhase) { _, newPhase in
                handleScenePhaseChange(newPhase)
                guard newPhase == .active else { return }
                appDependencies.observableDeepLinkManager.checkPendingShieldDeepLink()
                Task { @MainActor in
                    await appDependencies.habitWidgetActionProcessor.processPendingActions()
                    await appDependencies.habitWidgetSnapshotWriter.refreshToday()
                    appDependencies.authCoordinator.syncWidgetTokenIfNeeded()
                }
            }
            .onReceive(habitChangePublisher) { _ in
                syncSchedulesIfNeeded()
            }
            .onReceive(appDependencies.authResetSignal.resetRequests) { _ in
                resetToWelcomeAfterAuthReset()
            }
            .onReceive(habitWidgetUpdatePublisher) { _ in
                Task { @MainActor in
                    await appDependencies.habitWidgetSnapshotWriter.refreshToday()
                }
            }
            .onOpenURL { url in
                handleDeepLink(url)
            }
            .onContinueUserActivity(NSUserActivityTypeBrowsingWeb) { activity in
                guard let url = activity.webpageURL else { return }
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
        let nextState = AppLaunchRouting.resolve(
            isInitialized: isInitialized,
            isAuthenticated: authStore.isAuthenticated,
            hasCompletedOnboarding: hasCompletedOnboarding
        )

        #if DEBUG
        print("🔐 [AppAuthState] Updating: isAuth=\(authStore.isAuthenticated), minSplash=\(minSplashDurationPassed)")
        #endif

        appAuthState = nextState

        #if DEBUG
        switch nextState {
        case .loading:
            print("🔐 [AppAuthState] → .loading")
        case .authenticated:
            print("🔐 [AppAuthState] → .authenticated")
        case .unauthenticated:
            print("🔐 [AppAuthState] → .unauthenticated (post-onboarding)")
        case .needsOnboarding:
            print("🔐 [AppAuthState] → .needsOnboarding")
        }
        #endif
    }

    /// Explicitly resets auth flow state after a logout or account deletion
    /// and re-enters first-launch onboarding from the start.
    /// This is intentional so a signed-out user lands on the onboarding
    /// entry experience instead of the sign-up shell.
    private func resetToWelcomeAfterAuthReset() {
        authManager.reset()
        hasCompletedOnboarding = false
        appAuthState = .needsOnboarding
    }
    
    // MARK: - Splash Timer
    
    /// ✅ Minimum splash duration (prevents jarring flash)
    private func startMinSplashTimer() {
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(0.6))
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
                MainTabView(factory: appDependencies)
                    .onAppear {
                        #if DEBUG
                        print("🚀 Showing MainTabView (authenticated)")
                        #endif
                    }
            } else if authManager.currentState.isProfileCreation {
                // Show profile flow if explicitly in profile creation state
                AuthFlowContainerView(factory: appDependencies)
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
            AuthFlowContainerView(factory: appDependencies)
                .onAppear {
                    #if DEBUG
                    print("🔐 Showing AuthFlowContainerView (login)")
                    #endif
                }
            
        case .needsOnboarding:
            if DemoMode.showsFirstRun, let container = appDependencies as? AppContainer {
                FirstRunView(services: DemoFirstRun.services(container: container))
                    .preferredColorScheme(.dark)
            } else {
                OnboardingView(factory: appDependencies)
                .onAppear {
                #if DEBUG
                print("🚀 Showing OnboardingView")
                #endif
                }
            }
        }
    }
    
    // MARK: - Deferred Setup
    
    private func performDeferredSetup() {
        Task.detached(priority: .utility) {
            performOneTimeCacheClear()
        }
        
        if !scheduleManagerInitialized {
            scheduleManagerInitialized = true
            Task { @MainActor in
                await appDependencies.scheduleBlockingService.refreshSchedules()
            }
        }
    }
    
    // MARK: - Blocking Refresh

    /// Refreshes schedules, limits and approved unlock requests, once at a time. A cold launch
    /// asked for this from `onAppear`, the auth changes and the scene turning active within the
    /// same second, which ran the same Supabase queries and Screen Time sync three or four times.
    /// Calls that arrive while one runs fold into a single follow-up pass, so a change of auth
    /// state halfway through still gets a refresh that sees it.
    private func refreshBlockingState() {
        guard blockingRefreshTask == nil else {
            blockingRefreshQueued = true
            return
        }
        blockingRefreshTask = Task { @MainActor in
            repeat {
                blockingRefreshQueued = false
                await appDependencies.scheduleBlockingService.refreshSchedules()
                await appDependencies.limitsBlockingService.refreshBlocking()
                await appDependencies.limitsBlockingService.processApprovedRequests()
            } while blockingRefreshQueued
            blockingRefreshTask = nil
        }
    }

    // MARK: - Scene Phase Handling
    
    private func handleScenePhaseChange(_ newPhase: ScenePhase) {
        switch newPhase {
        case .active:
            appDependencies.authManager.refreshSessionWithRetry(retries: 1, delay: 2) { _, _ in }
            
            refreshBlockingState()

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
        let userId = authStore.session?.userId
        if userId == nil {
            #if DEBUG
            print("⚠️ [Habits] No user id yet; running local timer recovery only")
            #endif
            Task {
                await appDependencies.timerRecoveryCoordinator.reconcileActiveTimerBlocks()
            }
            return
        }
        
        // Set flag FIRST to prevent concurrent calls
        hasReconciledTimerBlocks = true
        
        Task {
            await appDependencies.habitSystemEngine.performMaintenance()
            await appDependencies.timerRecoveryCoordinator.reconcileActiveTimerBlocks()
            
            appDependencies.habitEventsBus.send(.autoCompleted)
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
            await appDependencies.system.subscriptionManager.syncPremiumStatusToDatabase()
        }

        Task { @MainActor in
            await appDependencies.habitWidgetActionProcessor.processPendingActions()
            await appDependencies.habitWidgetSnapshotWriter.refreshToday()
        }
        
        refreshBlockingState()
    }

    // MARK: - Habit Changes
    
    private var habitChangePublisher: AnyPublisher<Void, Never> {
        appDependencies.habitEventsBus.events
            .compactMap { event -> Void? in
                switch event {
                case .created, .updated(_), .deleted(_):
                    return ()
                case .started(_),
                     .skipped(_),
                     .undone(_),
                     .progressUpdated(habitId: _, progress: _, completed: _),
                     .autoCompleted,
                     .breakStateChanged(_),
                     .visionUpdated(_):
                    return nil
                }
            }
            .eraseToAnyPublisher()
    }

    private var habitWidgetUpdatePublisher: AnyPublisher<Void, Never> {
        appDependencies.habitEventsBus.events
            .compactMap { event -> Void? in
                switch event {
                case .created,
                     .updated(_),
                     .deleted(_),
                     .started(_),
                     .skipped(_),
                     .undone(_),
                     .progressUpdated(habitId: _, progress: _, completed: _),
                     .autoCompleted,
                     .breakStateChanged(_):
                    return ()
                case .visionUpdated(_):
                    return nil
                }
            }
            .eraseToAnyPublisher()
    }
    
    private func syncSchedulesIfNeeded() {
        Task { @MainActor in
            await appDependencies.scheduleBlockingService.refreshSchedules()
        }
    }

    private func refreshWidgetArtifacts() async {
        await appDependencies.habitWidgetActionProcessor.processPendingActions()
        await appDependencies.habitWidgetSnapshotWriter.refreshToday()
    }
    
    // MARK: - Deep Links
    
    private func handleDeepLink(_ url: URL) {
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
