import Foundation

/// Connects the first run to demo mode: what it may ask the system for, and how its habit
/// reaches Today.
@MainActor
enum DemoFirstRun {
    static func services(container: AppContainer) -> FirstRunServices {
        FirstRunServices(
            requestNotifications: {
                await SystemNotificationAuthorizationService().requestAuthorization(options: [.alert, .sound, .badge])
            },
            finish: { result in
                await finish(result, container: container)
            }
        )
    }

    /// Writes the habits into the demo backend, then signs the person in. Today loads from the
    /// backend on sign-in, the same way the seeded `-demo` account does, so the habits are there
    /// on its first frame and completing them works.
    static func finish(_ result: FirstRunResult, container: AppContainer) async {
        let habits = FirstRunHabitFactory.habits(from: result, userId: DemoMode.userId)
        if let backend = container.repositoryRegistry.habitRemote as? DemoHabitBackend {
            await backend.replaceHabits(habits)
        }
        // The profile check goes to the network, fails, and then trusts this flag.
        UserDefaultsAuthPersistence().setProfileComplete(true, userId: DemoMode.userId)
        await LocalProfileRepository(store: container.offlineStore).upsertProfile(DemoSeed.newcomer)
        (container.authManager as? DemoAuthManager)?.signInNewcomer()
    }
}
