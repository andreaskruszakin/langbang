import Foundation

@MainActor
final class ProfileFactory: ProfileViewModelFactory {
    private let userFacade: UserFacadeProtocol
    private let habitQueryService: HabitQueryServiceProtocol
    private let contactsService: ContactsServiceProtocol
    private let authStore: AuthStoreProtocol
    private let insightsService: HabitInsightsServiceProtocol
    private let rewardCardRepository: RewardCardRepositoryProtocol
    private let subscriptionManager: SubscriptionManagerProtocol
    private let habitEventsBus: HabitEventsBusType
    
    // ProfileViewModelFactory required properties
    var profileManagerService: ProfileManagerProtocol { userFacade.profile.manager }
    var friendsServiceProtocol: FriendsServiceProtocol { userFacade.social.friends }
    var avatarStoreProtocol: AvatarStoreProtocol { userFacade.social.avatarStore }
    
    init(
        userFacade: UserFacadeProtocol,
        habitQueryService: HabitQueryServiceProtocol,
        contactsService: ContactsServiceProtocol,
        authStore: AuthStoreProtocol,
        insightsService: HabitInsightsServiceProtocol,
        rewardCardRepository: RewardCardRepositoryProtocol,
        subscriptionManager: SubscriptionManagerProtocol,
        habitEventsBus: HabitEventsBusType
    ) {
        self.userFacade = userFacade
        self.habitQueryService = habitQueryService
        self.contactsService = contactsService
        self.authStore = authStore
        self.insightsService = insightsService
        self.rewardCardRepository = rewardCardRepository
        self.subscriptionManager = subscriptionManager
        self.habitEventsBus = habitEventsBus
    }
    
    func makeProfileViewModel() -> ProfileViewModel {
        ProfileViewModel(
            authStore: authStore,
            profileService: userFacade.profile.service,
            dashboardService: userFacade.profile.dashboardService,
            loginStreakService: userFacade.loginStreak,
            insightsService: insightsService,
            friendsService: userFacade.social.friends,
            referralService: userFacade.social.referral,
            subscriptionManager: subscriptionManager,
            habitEventsBus: habitEventsBus
        )
    }
    
    func makeFriendsViewModel() -> FriendsViewModel {
        FriendsViewModel(
            friendsService: userFacade.social.friends,
            avatarStore: userFacade.social.avatarStore,
            contactsService: contactsService,
            authStore: authStore
        )
    }
    
    func makeLeaderboardViewModel() -> LeaderboardViewModel {
        LeaderboardViewModel(
            service: userFacade.social.leaderboard,
            authStore: authStore,
            avatarStore: userFacade.social.avatarStore
        )
    }

    func makeReferralCodeViewModel() -> ReferralCodeViewModel {
        ReferralCodeViewModel(
            authStore: authStore,
            referralService: userFacade.social.referral
        )
    }
    
    func makePublicProfileViewModel(userId: UUID, prefill: PublicProfilePrefill?) -> PublicProfileViewModel {
        PublicProfileViewModel(
            userId: userId,
            authStore: authStore,
            profileService: userFacade.profile.service,
            friendsService: userFacade.social.friends,
            habitStats: userFacade.habitStats,
            avatarStore: userFacade.social.avatarStore,
            dashboardService: userFacade.profile.dashboardService,
            subscriptionManager: subscriptionManager,
            prefill: prefill
        )
    }
    
    func makeStreakDetailViewModel(streakCount: Int) -> StreakDetailViewModel {
        StreakDetailViewModel(
            streakCount: streakCount,
            queryService: habitQueryService,
            loginStreakService: userFacade.loginStreak,
            sessionProvider: authStore,
            rewardCardRepository: rewardCardRepository
        )
    }
}
