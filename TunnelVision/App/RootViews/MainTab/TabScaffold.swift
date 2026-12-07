import SwiftUI

struct MainTabScaffold<ProfileIcon: View>: View {
    let factory: PresentationDependencyFactory
    @Binding var selectedTab: Int
    let profileIcon: () -> ProfileIcon

    var body: some View {
        Group {
            if #available(iOS 26.0, *) {
                tabView(crewLabel: "Leaderboard")
                    .scrollEdgeEffectStyle(.soft, for: .all)
            } else {
                tabView(crewLabel: "Leaderboard")
            }
        }
        .tint(.white)
        .preferredColorScheme(.dark)
    }

    private func tabView(crewLabel: String) -> some View {
        TabView(selection: $selectedTab) {
            Tab("Habits", systemImage: "rectangle.stack.fill", value: MainTab.habits.rawValue) {
                NavigationStack { HabitsMainScreen(factory: factory) }
            }

            Tab("Limits", systemImage: "hourglass", value: MainTab.limits.rawValue) {
                NavigationStack { LimitsView(viewModel: factory.limits.makeLimitsViewModel(), factory: factory) }
            }

            // Leaderboard and Profile own their NavigationStack. Wrapping them in a second one
            // nested two stacks and laid the navigation bar out twice.
            Tab(crewLabel, systemImage: "trophy.fill", value: MainTab.leaderboard.rawValue) {
                LeaderboardView(factory: factory)
            }

            Tab(value: MainTab.profile.rawValue) {
                ProfileView(factory: factory)
            } label: {
                Label {
                    Text("Profile")
                } icon: {
                    profileIcon()
                }
            }
        }
    }
}
