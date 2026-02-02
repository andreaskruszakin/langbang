import SwiftUI

struct MainTabScaffold<ProfileIcon: View>: View {
    let dependencies: AppDependencies
    @Binding var selectedTab: Int
    let profileIcon: () -> ProfileIcon
    @State private var habitsViewModel: HabitsViewModel

    @MainActor
    init(dependencies: AppDependencies, selectedTab: Binding<Int>, profileIcon: @escaping () -> ProfileIcon) {
        self.dependencies = dependencies
        self._selectedTab = selectedTab
        self.profileIcon = profileIcon
        _habitsViewModel = State(initialValue: HabitsViewModel(dependencies: dependencies))
    }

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
            NavigationStack { HabitsMainScreen(dependencies: dependencies, viewModel: habitsViewModel) }
                .tabItem { Label("Habits", systemImage: "rectangle.stack.fill") }
                .tag(MainTab.habits.rawValue)

            NavigationStack { LeaderboardView(dependencies: dependencies) }
                .tabItem { Label(crewLabel, systemImage: "trophy.fill") }
                .tag(MainTab.leaderboard.rawValue)

            NavigationStack { ProfileView(dependencies: dependencies) }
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
