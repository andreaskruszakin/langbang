import SwiftUI

struct ProfileView: View {
    @StateObject private var vm = ProfileViewModel()
    @State private var showFriends = false
    @State private var showSettings = false
    @State private var navPath = NavigationPath()
    
    var body: some View {
        NavigationStack(path: $navPath) {
            content
                .navigationTitle("") // Remove title text
                .navigationBarTitleDisplayMode(.inline)
                .toolbarBackground(.visible, for: .navigationBar)
                .toolbarBackground(Color.black.opacity(0.6), for: .navigationBar)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button { showFriends = true } label: {
                            Image(systemName: "person.2.fill")
                                .symbolRenderingMode(.hierarchical)
                                .imageScale(.large)
                        }
                        .controlSize(.large)
                        .accessibilityLabel("Friends")
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { showSettings = true } label: {
                            Image(systemName: "gearshape.fill")
                                .symbolRenderingMode(.hierarchical)
                                .imageScale(.large)
                        }
                        .controlSize(.large)
                        .accessibilityLabel("Settings")
                    }
        }
        .navigationDestination(for: UUID.self) { pid in
            CommentView(postId: pid)
        }
        }
        .sheet(isPresented: $showFriends) { FriendsView() }
        .sheet(isPresented: $showSettings) {
            SettingsView()
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
        .onAppear { vm.onAppear() }
        .refreshable { vm.refresh() }
        .preferredColorScheme(.dark)
    }

    private var content: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    ProfileHeaderView(
                        displayName: vm.displayName,
                        username: vm.username,
                        avatarURL: vm.avatarURL
                    )

                    GlassButton(title: "Share Profile", systemImage: "square.and.arrow.up.fill", action: shareProfile)

                    ProfileStatsStrip(streakDays: vm.streakDays, habitsDone: vm.habitsDone)

                    VisionSummaryRow(left: vm.visions.first, right: vm.visions.dropFirst().first)

                    PostsGrid(posts: vm.posts) { postId in
                        navPath.append(postId)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 24)
            }
        }
    }

    private func shareProfile() {
        let shareText = "@" + vm.username
        let activityVC = UIActivityViewController(activityItems: [shareText], applicationActivities: nil)
        UIApplication.shared.windows.first?.rootViewController?.present(activityVC, animated: true)
    }
}

#Preview {
    ZStack { Color.black.ignoresSafeArea(); ProfileView() }
        .preferredColorScheme(.dark)
}
