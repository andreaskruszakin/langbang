import SwiftUI

struct MainTabScaffold<ProfileIcon: View>: View {
    @Binding var selectedTab: Int
    let isCameraOpen: Bool
    let dragOffset: CGFloat
    let isSwipeLocked: Bool
    let profileIcon: () -> ProfileIcon
    let onRequestOpenCamera: () -> Void
    let registerPostCreatedHandler: ((@escaping () async -> Void) -> Void)?
    let homeViewModel: HomeViewModel

    private var homeOffset: CGFloat {
        guard selectedTab == MainTab.home.rawValue else { return 0 }
        return isCameraOpen ? UIScreen.main.bounds.width : dragOffset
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
        .offset(x: homeOffset)
        .disabled(isCameraOpen)
        .allowsHitTesting(!isSwipeLocked)
    }

    private func tabView(crewLabel: String) -> some View {
        TabView(selection: $selectedTab) {
            // TEMPORARILY DISABLED: Social features (Home tab)
            // NavigationStack {
            //     HomeView(
            //         viewModel: homeViewModel,
            //         onRequestOpenCamera: onRequestOpenCamera,
            //         registerPostCreatedHandler: registerPostCreatedHandler
            //     )
            // }
            //     .tabItem { Label("Home", systemImage: "house.fill") }
            //     .tag(MainTab.home.rawValue)

            NavigationStack { HabitsView() }
                .tabItem { Label("Habits", systemImage: "rectangle.stack.fill") }
                .tag(MainTab.habits.rawValue)

            NavigationStack { LeaderboardView() }
                .tabItem { Label(crewLabel, systemImage: "trophy.fill") }
                .tag(MainTab.leaderboard.rawValue)

            NavigationStack { ProfileView() }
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

