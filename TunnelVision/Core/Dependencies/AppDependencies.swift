import Foundation
import Supabase
import SwiftUI

final class AppDependencies: ObservableObject {
    private let managerProvider: @MainActor () -> SupabaseManager

    init(managerProvider: @escaping @MainActor () -> SupabaseManager = { SupabaseManager.shared }) {
        self.managerProvider = managerProvider
    }

    @MainActor var client: SupabaseClient { managerProvider().client }
    @MainActor var authStore: AuthStore { managerProvider().authStore }
    @MainActor var repositoryRegistry: RepositoryRegistry { managerProvider().repositoryRegistry }
    @MainActor var visionService: VisionService { managerProvider().visionService }
    @MainActor var habitsCrudService: HabitsCrudService { managerProvider().habitsCrudService }
    @MainActor var habitService: HabitService { managerProvider().habitsService }
    @MainActor var blockConfigService: HabitBlockConfigService { managerProvider().blockConfigService }
    @MainActor var friendsService: FriendsService { managerProvider().friendsService }
    @MainActor var profileService: ProfileService { managerProvider().profileService }
    @MainActor var authCoordinator: AuthCoordinator { managerProvider().authCoordinator }
    @MainActor var authManager: AuthSessionManager { managerProvider().authManager }
    @MainActor var supabaseManager: SupabaseManager { managerProvider() }
}

private struct AppDependenciesKey: EnvironmentKey {
    static let defaultValue = AppDependencies()
}

extension EnvironmentValues {
    var appDependencies: AppDependencies {
        get { self[AppDependenciesKey.self] }
        set { self[AppDependenciesKey.self] = newValue }
    }
}
