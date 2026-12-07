import Foundation
import Supabase

/// Demo mode runs the whole app with no account and no network: a local user is signed in at
/// launch, habits come from `DemoSeed` and live in `DemoHabitBackend`, and every request to the
/// real backend is refused before it leaves the device.
///
/// Turn it on with a launch argument, in a debug build only:
///
///     xcrun simctl launch <device> com.davidpukha.TunnelVision -demo          signed in, seeded
///     xcrun simctl launch <device> com.davidpukha.TunnelVision -demoOnboarding   first run, offline
///
/// `-demoOnboarding` keeps the network cut but signs nobody in, so the onboarding can be walked
/// up to the sign-up screen without creating anything on the production backend.
///
/// `-demoOnboarding -firstRun A` (or B, C) shows one of the first-run variants instead. It ends
/// on Today with the habits the person just made, stored in the same in-memory backend.
///
/// Use it in a simulator or a spare install. It writes the same UserDefaults flags a real
/// session does (onboarding done, profile complete), so it would confuse a real account's install.
enum DemoMode {
    static let userId = UUID(uuidString: "D0D0D0D0-0000-4000-8000-000000000001")!

    static var isEnabled: Bool {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        return arguments.contains("-demo") || arguments.contains("-demoOnboarding") || isHostingUnitTests
        #else
        return false
        #endif
    }

    /// The unit tests run inside the app, which would otherwise boot against the production
    /// backend. Hosting them starts the app offline with nobody signed in, as `-demoOnboarding`
    /// does. UI tests launch the app as a separate process without this variable.
    static var isHostingUnitTests: Bool {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    }

    /// False for `-demoOnboarding`, which stops at the first-run screens.
    static var signsIn: Bool {
        ProcessInfo.processInfo.arguments.contains("-demo")
    }

    /// True for `-demoOnboarding`. An earlier launch may have marked onboarding as done, which
    /// would open the login screen, so the app clears that flag and starts at the first screen.
    static var startsAtFirstScreen: Bool {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains("-demoOnboarding")
        #else
        false
        #endif
    }

    /// The variant named after `-firstRun`, when the app starts on the first run.
    static var firstRunVariant: FirstRunVariant? {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        guard !signsIn,
              let index = arguments.firstIndex(of: "-firstRun"),
              arguments.indices.contains(index + 1) else { return nil }
        return FirstRunVariant(rawValue: arguments[index + 1].uppercased())
        #else
        return nil
        #endif
    }

    static var authUser: Auth.User {
        Auth.User(
            id: userId,
            appMetadata: [:],
            userMetadata: [:],
            aud: "authenticated",
            email: DemoSeed.profile.email,
            createdAt: DemoSeed.profile.createdAt,
            updatedAt: DemoSeed.profile.createdAt
        )
    }

    /// A session whose every request fails as "no internet". Passed to the Supabase client, so
    /// auth, tables, storage and functions all stay on the device.
    static var offlineSession: URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [DemoOfflineURLProtocol.self]
        return URLSession(configuration: configuration)
    }

    /// Builds the container for a demo launch and fills its caches. Call before anything reads
    /// `authManager`, `authCoordinator` or the repositories, because those are created once.
    @MainActor
    static func makeContainer() -> AppContainer {
        let config = MockConfig()
        let container = AppContainer(
            config: config,
            clientProvider: SupabaseClientProvider(
                supabaseURL: config.supabaseURL,
                supabaseKey: config.supabaseAnonKey,
                session: offlineSession
            )
        )
        container.offlineStore = OfflineStore(inMemory: true)
        container.authManager = DemoAuthManager(store: container.observableAuthStore)
        container.authCoordinator = DemoAuthCoordinator()
        container.subscriptionStatusProvider = DemoSubscriptionStatusProvider()
        container.subscriptionStorefront = DemoSubscriptionStorefront()
        container.leaderboardService = DemoLeaderboardService()
        // A first run starts with no habits: the person makes them.
        let startsEmpty = firstRunVariant != nil
        container.repositoryRegistry.habitRemote = DemoHabitBackend(
            habits: startsEmpty ? [] : DemoSeed.habits,
            occurrences: startsEmpty ? [] : DemoSeed.occurrences()
        )
        container.repositoryRegistry.limitsRepository = DemoLimitsRepository()
        container.repositoryRegistry.unlockRequestRepository = DemoLimitsRepository()

        if signsIn {
            // The profile check goes to the network, fails, and then trusts this flag.
            UserDefaultsAuthPersistence().setProfileComplete(true, userId: userId)
            let store = container.offlineStore
            Task {
                await LocalProfileRepository(store: store).upsertProfile(DemoSeed.profile)
                await LocalVisionRepository(store: store).upsertVisionGroups(DemoSeed.visions)
            }
        }
        return container
    }
}

/// Refuses every request with the error a phone in airplane mode would give, which is the error
/// the app's cache fallbacks are written for.
final class DemoOfflineURLProtocol: URLProtocol {
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        client?.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet))
    }
    override func stopLoading() {}
}

/// Signs the demo user in at launch and keeps them signed in. The real manager would sign them
/// out on the first foreground, because the backend has never heard of them.
@MainActor
final class DemoAuthManager: AuthManagerProtocol {
    private let store: AuthStore

    init(store: AuthStore) {
        self.store = store
    }

    func bootstrapSession() {
        guard DemoMode.signsIn else {
            store.markInitialized()
            return
        }
        store.setAuthenticated(user: DemoMode.authUser)
        store.setProfile(DemoSeed.profile)
    }

    /// Signs in the person who just finished a first run, with a profile made today.
    func signInNewcomer() {
        store.setAuthenticated(user: DemoMode.authUser)
        store.setProfile(DemoSeed.newcomer)
    }

    func refreshSession() async throws {}

    func refreshSessionWithRetry(retries: Int, delay: TimeInterval, completion: @escaping (Bool, String?) -> Void) {
        completion(true, nil)
    }

    func signOut() async throws {
        store.signOut()
    }

    func handleAuthURL(_ url: URL) async -> Bool { false }

    // Accounts do not exist in demo mode, so everything that needs one says there is no network.
    func sendPasswordReset(email: String) async throws { throw DomainError.networkError }
    func signInWithApple() async throws { throw DomainError.networkError }
    func signUp(email: String, password: String) async throws { throw DomainError.networkError }
    func signIn(email: String, password: String) async throws { throw DomainError.networkError }
    func deleteAccount() async throws { throw DomainError.networkError }
    func updatePassword(_ newPassword: String) async throws { throw DomainError.networkError }
}

/// The real coordinator logs the user in to RevenueCat and registers push tokens.
struct DemoAuthCoordinator: AuthCoordinating {
    func syncWidgetTokenIfNeeded() {}
    func registerPushToken(_ token: String) {}
}

/// Premium is on, so no paywall or offer interrupts the demo and habit creation has no limit.
@MainActor
final class DemoSubscriptionStatusProvider: SubscriptionStatusProviding {
    var isActive: Bool { true }
    func setActive(entitlementId: String) {}
    func setInactive() {}
}

/// RevenueCat is never configured in demo mode, and touching it unconfigured crashes. A paywall
/// opened from Settings shows no products and fails a purchase like a lost connection would.
@MainActor
final class DemoSubscriptionStorefront: SubscriptionStorefrontProtocol {
    func currentOffering() async throws -> SubscriptionOfferingInfo? { nil }
    func fetchProducts(ids: [String]) async -> [SubscriptionProductInfo] { [] }
    func purchase(productID: String) async throws -> SubscriptionPurchaseResult { throw DomainError.networkError }
    func restorePurchases() async throws -> SubscriptionCustomerState { throw DomainError.networkError }
    func refreshCustomerState() async throws -> SubscriptionCustomerState { throw DomainError.networkError }
    func introEligibility(for productID: String) async -> SubscriptionIntroEligibility { .unknown }
    func setAttributionAttributes(_ attributes: [String: String]) {}
}

/// Four friends to rank against. No avatars, because image loading has its own network session.
struct DemoLeaderboardService: LeaderboardServiceProtocol {
    func fetchLeaderboard(for userId: UUID, metric: LeaderboardMetric) async throws -> [LeaderboardEntry] {
        let entries = [
            LeaderboardEntry(id: userId, username: DemoSeed.profile.username, avatarURL: nil, streaks: 12, habitsDone: 74, isPremium: true),
            LeaderboardEntry(username: "noor", avatarURL: nil, streaks: 19, habitsDone: 96),
            LeaderboardEntry(username: "mateo", avatarURL: nil, streaks: 9, habitsDone: 81),
            LeaderboardEntry(username: "ingrid", avatarURL: nil, streaks: 6, habitsDone: 40),
            LeaderboardEntry(username: "tomasz", avatarURL: nil, streaks: 3, habitsDone: 22)
        ]
        let sorted = entries.sorted {
            switch metric {
            case .streaks: return $0.streaks > $1.streaks
            case .habitsDone: return $0.habitsDone > $1.habitsDone
            }
        }
        return sorted.enumerated().map { index, entry in
            var ranked = entry
            ranked.rank = index + 1
            return ranked
        }
    }
}

/// App limits need Screen Time on a real phone, so the demo account has none. Reads come back
/// empty where the real repository would report a lost connection; writes are refused.
struct DemoLimitsRepository: LimitsRepositoryProtocol, UnlockRequestRepositoryProtocol {
    func fetchDailyLimits(userId: UUID) async throws -> [DailyLimit] { [] }
    func fetchFocusSchedules(userId: UUID) async throws -> [FocusSchedule] { [] }
    func fetchAlwaysBlockedApps(userId: UUID) async throws -> [BlockedAppInfo] { [] }
    func fetchPublicHabitCompletions(userId: UUID, dayKey: String) async throws -> [(habitId: UUID, completed: Bool)] { [] }
    func fetchIncomingRequests(approverId: UUID) async throws -> [UnlockRequestRow] { [] }
    func fetchOutgoingRequests(requesterId: UUID) async throws -> [UnlockRequestRow] { [] }

    func deleteDailyLimit(id: UUID) async throws {}
    func updateFocusScheduleActive(id: UUID, isActive: Bool) async throws {}
    func deleteFocusSchedule(id: UUID) async throws {}
    func removeAlwaysBlockedApp(id: UUID) async throws {}
    func notifyFriendsOfLimitChange(userId: UUID, action: String, appName: String?) async throws {}
    func deleteRequest(id: UUID) async throws {}
    func respondToRequest(id: UUID, status: String, responseMessage: String?) async throws {}
    func sendNotification(requestId: UUID) async throws -> UnlockRequestNotificationDelivery { .init(delivered: false) }

    func createDailyLimit(userId: UUID, appName: String, appBundleId: String?, minutesPerDay: Int, activeDays: Set<Weekday>, appTokens: [String], categoryTokens: [String], webDomainTokens: [String]) async throws -> DailyLimit {
        throw DomainError.networkError
    }

    func createFocusSchedule(userId: UUID, name: String, emoji: String, startHour: Int, startMinute: Int, endHour: Int, endMinute: Int, activeDays: Set<Weekday>, blockedApps: [(name: String, bundleId: String?, appTokens: [String], categoryTokens: [String], webDomainTokens: [String])]) async throws -> FocusSchedule {
        throw DomainError.networkError
    }

    func addAlwaysBlockedApp(userId: UUID, appName: String, appBundleId: String?, activeDays: Set<Weekday>, appTokens: [String], categoryTokens: [String], webDomainTokens: [String]) async throws -> BlockedAppInfo {
        throw DomainError.networkError
    }

    func createUnlockRequest(requesterId: UUID, approverId: UUID, requestedApplicationToken: String?, requestedCategoryToken: String?, timeMinutes: Int, plea: String) async throws -> UnlockRequestRow {
        throw DomainError.networkError
    }
}
