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
            NavigationStack { HabitsMainScreen(factory: factory) }
                .tabItem { Label("Habits", systemImage: "rectangle.stack.fill") }
                .tag(MainTab.habits.rawValue)

            NavigationStack { LimitsView(viewModel: factory.limits.makeLimitsViewModel(), factory: factory) }
                .tabItem { Label("Limits", systemImage: "hourglass") }
                .tag(MainTab.limits.rawValue)

            NavigationStack { LeaderboardView(factory: factory) }
                .tabItem { Label(crewLabel, systemImage: "trophy.fill") }
                .tag(MainTab.leaderboard.rawValue)

            NavigationStack { ProfileView(factory: factory) }
                .tabItem {
                    Label {
                        Text("Profile")
                    } icon: {
                        profileIcon()
                    }
                }
                .tag(MainTab.profile.rawValue)
        }
    }
}
