import SwiftUI

private enum HomeRoute: Hashable {
    case publicProfile(UUID)
}

private struct IdentUUID: Identifiable, Hashable {
    let id: UUID
}

struct HomeView: View {
    // Use environment objects
    @EnvironmentObject private var supabaseManager: SupabaseManager
    @EnvironmentObject private var dataCache: DataCache
    
    @State private var posts: [SupabaseManager.PostModel] = []
    @State private var isLoadingPosts = false
    @State private var userVisions: [VisionModel] = []
    @State private var isLoadingVisions = false
    @State private var navigateToVisionIdentity: Bool = false
    @State private var navPath = NavigationPath()
    @State private var sheetUser: IdentUUID? = nil
    
    
    var body: some View {
        NavigationStack(path: $navPath) {
            ZStack {
                // Background
                DesignSystem.Colors.background.ignoresSafeArea()
                
                // Main content container
                ScrollView {
                    VStack(spacing: 0) {
                        // Custom Navigation Bar
                        HStack {
                            Text("TUNNELVISION")
                                .font(DesignSystem.Typography.headline)
                                .foregroundColor(DesignSystem.Colors.textPrimary)
                            
                            Spacer()
                            
                            NavigationLink(destination: NotificationsView()) {
                                Image(systemName: "bell")
                                    .font(.title3)
                                    .foregroundColor(DesignSystem.Colors.textPrimary)
                            }
                        }
                        .screenPadding()
                        .padding(.top, DesignSystem.Spacing.medium)
                        .padding(.bottom, DesignSystem.Spacing.medium)
                        
                        // Greeting card moved to center overlay below
                        
                        // Removed Today's Visions carousel section
                        
                        VStack(alignment: .leading, spacing: 0) {
                            if isLoadingPosts {
                                HStack {
                                    ProgressView()
                                        .scaleEffect(0.8)
                                    Text("Loading posts...")
                                        .foregroundColor(DesignSystem.Colors.textSecondary)
                                }
                                .frame(height: 100)
                                .screenPadding()
                            } else if posts.isEmpty {
                                // Hide placeholder when no posts
                                EmptyView()
                            } else {
                                // Display Play-styled post cards backed by Supabase
                                ForEach(posts) { post in
                                    NativeFeedPostCard(post: post, onUserTap: { uid in
                                        sheetUser = IdentUUID(id: uid)
                                    })
                                    .environmentObject(supabaseManager)
                                }
                            }
                        }
                        .padding(.top, DesignSystem.Spacing.xxl)
                        
                        // Extra space at bottom to account for tab bar
                        Spacer(minLength: DesignSystem.Spacing.xl)
                    }
                    .padding(.bottom, DesignSystem.Spacing.medium)
                }
                
                // Centered greeting card overlay when no visions
                if !isLoadingVisions && userVisions.isEmpty {
                    VStack {
                        GreetingCardView(
                            onCreateTunnelvision: {
                                navigateToVisionIdentity = true
                            }
                        )
                        .background(
                            NavigationLink(isActive: $navigateToVisionIdentity) {
                                VisionIdentityView()
                            } label: { EmptyView() }
                            .hidden()
                        )
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar(.hidden)
            .navigationDestination(for: HomeRoute.self) { route in
                switch route {
                case .publicProfile(let uid):
                    PublicProfileView(userId: uid)
                        .environmentObject(supabaseManager)
                }
            }
            .sheet(item: $sheetUser) { uid in
                PublicProfileView(userId: uid.id)
                    .environmentObject(supabaseManager)
                    .presentationDetents([.large])
                    .presentationDragIndicator(.visible)
            }
        }
        .onAppear {
            loadPosts()
            loadUserVisions()
        }
        .refreshable {
            // Force refresh by using DataCache's force refresh
            await withTaskGroup(of: Void.self) { group in
                group.addTask {
                    await MainActor.run {
                        self.dataCache.loadFriendsPosts(
                            supabaseManager: self.supabaseManager,
                            forceRefresh: true
                        ) { posts, _ in
                            DispatchQueue.main.async {
                                if let posts = posts {
                                    self.posts = posts
                                }
                            }
                        }
                    }
                }
                
                group.addTask {
                    await MainActor.run {
                        self.dataCache.loadUserVisions(forceRefresh: true) { visions, _ in
                            DispatchQueue.main.async {
                                if let visions = visions {
                                    self.userVisions = visions
                                }
                            }
                        }
                    }
                }
            }
        }
    }
    
    private func loadPosts() {
        // Prevent duplicate requests
        if isLoadingPosts { return }
        
        print("🏠 HomeView: Loading friends' posts...")
        isLoadingPosts = true
        
        dataCache.loadFriendsPosts(supabaseManager: supabaseManager) { [self] fetchedPosts, error in
            DispatchQueue.main.async {
                self.isLoadingPosts = false
                
                if let fetchedPosts = fetchedPosts {
                    print("🏠 HomeView: Successfully loaded \(fetchedPosts.count) friends' posts")
                    self.posts = fetchedPosts
                } else if let error = error {
                    print("❌ HomeView: Error loading friends' posts: \(error)")
                }
            }
        }
    }
    
    private func loadUserVisions() {
        // Prevent duplicate requests
        if isLoadingVisions { return }
        
        print("🏠 HomeView: Loading user visions...")
        isLoadingVisions = true
        
        dataCache.loadUserVisions { [self] visions, error in
            DispatchQueue.main.async {
                self.isLoadingVisions = false
                
                if let visions = visions {
                    print("🏠 HomeView: Successfully loaded \(visions.count) visions")
                    self.userVisions = visions
                } else if let error = error {
                    print("❌ HomeView: Error loading visions: \(error.localizedDescription)")
                }
            }
        }
    }
    
}

#Preview {
    HomeView()
        .environmentObject(SupabaseManager.shared)
        .environmentObject(DataCache.shared)
}
