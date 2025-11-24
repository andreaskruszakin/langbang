import SwiftUI

struct ProfileView: View {
    @StateObject private var vm = ProfileViewModel()
    @State private var showFriends = false
    @State private var showSettings = false
    @State private var activeCommentsRoute: CommentsSheetRoute?
    
    var body: some View {
        NavigationStack {
            content
                .navigationTitle("") // Remove title text
                .navigationBarTitleDisplayMode(.inline)
                .toolbarBackground(.visible, for: .navigationBar)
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
        }
        .sheet(isPresented: $showFriends) {
            FriendsView()
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showSettings) {
            SettingsView()
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
        .fullScreenCover(item: $activeCommentsRoute) { route in
            NavigationStack {
                PostCommentsView(
                    source: .feedEntry(route.entry)
                )
                .environmentObject(SupabaseManager.shared)
                .navigationBarBackButtonHidden(true)
            }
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
                        userId: vm.userId,
                        displayName: vm.displayName,
                        username: vm.username,
                        avatarURL: vm.avatarURL,
                        isNameLoaded: vm.isNameLoaded
                    )

                    GlassButton(title: "Share Profile", systemImage: "square.and.arrow.up.fill", action: shareProfile)

                    ProfileStatsStrip(streakDays: vm.streakDays, habitsDone: vm.habitsDone)

                    if !vm.visions.isEmpty {
                        VisionSummaryRow(
                            left: vm.visions.first,
                            right: vm.visions.dropFirst().first
                        )
                        .transition(.opacity.combined(with: .scale(scale: 0.96)))
                    }

                    PostsGrid(posts: vm.posts) { post in
                        if let entry = vm.makeEntry(for: post) {
                            activeCommentsRoute = CommentsSheetRoute(entry: entry)
                        }
                    }
                    .padding(.horizontal, -16) // cancel parent horizontal padding only for the grid
                }
                .padding(.horizontal, 16)
                .padding(.top, 24)
                .animation(.easeInOut(duration: 0.2), value: vm.visions.count)
            }
        }
    }

    @MainActor
    private func shareProfile() {
        let shareText = "@" + vm.username
        let activityVC = UIActivityViewController(activityItems: [shareText], applicationActivities: nil)
        guard let controller = KeyWindowProvider.keyWindow()?.rootViewController else { return }
        controller.present(activityVC, animated: true)
    }
}

#Preview {
    ZStack { Color.black.ignoresSafeArea(); ProfileView() }
        .preferredColorScheme(.dark)
}
