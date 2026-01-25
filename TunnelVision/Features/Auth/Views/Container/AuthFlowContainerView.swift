import SwiftUI

/// Root container that switches between auth flow screens based on state.
struct AuthFlowContainerView: View {
   @EnvironmentObject private var authManager: AuthFlowManager
   private let dependencies: AppDependencies
   
   @StateObject private var authViewModel: AuthViewModel

   init(dependencies: AppDependencies, viewModel: AuthViewModel? = nil) {
       self.dependencies = dependencies
       let vm = viewModel ?? AuthViewModel(dependencies: dependencies)
       _authViewModel = StateObject(wrappedValue: vm)
   }

   var body: some View {
       ZStack {
           AppBackground()

           currentScreen
               .transition(.opacity)
       }
       .animation(.easeInOut(duration: 0.25), value: authManager.currentState)
   }

   // MARK: - Screen Router

       @ViewBuilder
       private var currentScreen: some View {
           switch authManager.currentState {
           case .login:
               AuthWelcomeView(viewModel: authViewModel)
           case .checkingProfile:
               ProgressView().tint(.white)

       case .passwordReset:
           AuthResetPasswordView(viewModel: authViewModel)

       case .profileUsername:
           AuthUsernameInputView(viewModel: authViewModel)

       case .profileNotifications:
           AuthNotificationView()

       case .profileFriends:
           AuthFriendInviteView()

       case .addFriends:
           AuthAddFriendsView(contactsService: dependencies.contactsService)

       case .profileGravity:
           AuthOnboardingGoalsView()

       case .profileScreenTime:
           ScreenTimePermissionView(
               onComplete: {
                   authManager.proceed(to: .profilePaywall)
               },
               onSkip: {
                   authManager.proceed(to: .profilePaywall)
               },
               selectedVision: authManager.sessionData.selectedVision
           )

       case .profilePaywall:
           AuthPaywallView(dependencies: dependencies)

       case .profileStreak:
           AuthStreakStartView()

       case .complete:
           Color.clear.onAppear {
               if !dependencies.authStore.isAuthenticated {
                   authManager.reset()
               }
           }
       }
   }
}

#Preview {
   let deps = AppDependencies()
   return AuthFlowContainerView(dependencies: deps)
       .withAppDependencies(deps)
}
