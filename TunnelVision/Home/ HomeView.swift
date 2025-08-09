import SwiftUI

struct HomeView: View {
    // Use environment objects
    @EnvironmentObject private var supabaseManager: SupabaseManager
    @EnvironmentObject private var dataCache: DataCache
    
    @State private var posts: [SupabaseManager.PostModel] = []
    @State private var isLoadingPosts = false
    @State private var userVisions: [VisionModel] = []
    @State private var isLoadingVisions = false
    @State private var todaysVisions: [TodaysVisionData] = []
    @State private var isLoadingTodaysData = false
    
    var body: some View {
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
                        
                        Button(action: {
                            // Handle notifications
                        }) {
                            Image(systemName: "bell")
                                .font(.title3)
                                .foregroundColor(DesignSystem.Colors.textPrimary)
                        }
                    }
                    .screenPadding()
                    .padding(.top, DesignSystem.Spacing.medium)
                    .padding(.bottom, DesignSystem.Spacing.medium)
                    
                    // Greeting Card - only show if user has no visions
                    if !isLoadingVisions && userVisions.isEmpty {
                        GreetingCardView(
                            userName: supabaseManager.userProfile?.displayName ?? "DAVID",
                            onCreateTunnelvision: {
                                // Handle vision creation - redirect to ProfileView
                                NotificationCenter.default.post(name: NSNotification.Name("NavigateToProfile"), object: nil)
                            }
                        )
                        .padding(.top, DesignSystem.Spacing.medium)
                    }
                    
                    // Today's Visions Section (Carousel style) - REMOVE title
                    if !todaysVisions.isEmpty {
                        VStack(alignment: .leading, spacing: DesignSystem.Spacing.medium) {
                            // Custom Carousel View
                            TodaysVisionsCarousel(
                                visions: todaysVisions,
                                onVisionTap: { visionData in
                                    handleVisionCardTap(visionData: visionData)
                                }
                            )
                        }
                        .padding(.top, DesignSystem.Spacing.medium)
                    }
                    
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
                            // Show placeholder when no posts
                            RoundedRectangle(cornerRadius: DesignSystem.Dimensions.cornerRadiusMedium)
                                .fill(DesignSystem.Colors.cardBackground)
                                .frame(height: 100)
                                .overlay(
                                    VStack(spacing: DesignSystem.Spacing.small) {
                                        Text("No recent activity")
                                            .foregroundColor(DesignSystem.Colors.textSecondary)
                                        Text("Start creating content to see posts here")
                                            .font(DesignSystem.Typography.caption)
                                            .foregroundColor(DesignSystem.Colors.textSecondary)
                                    }
                                )
                                .screenPadding()
                        } else {
                            // Display real posts from Supabase
                            ForEach(posts) { post in
                                RealPostCard(post: post)
                            }
                        }
                    }
                    .padding(.top, DesignSystem.Spacing.xxl)
                    
                    // Extra space at bottom to account for tab bar
                    Spacer(minLength: DesignSystem.Spacing.xl)
                }
                .padding(.bottom, DesignSystem.Spacing.medium)
            }
        }
        .onAppear {
            loadPosts()
            loadUserVisions()
            loadTodaysVisions()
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
                
                group.addTask {
                    await MainActor.run {
            loadTodaysVisions()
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
    
    private func loadTodaysVisions() {
        // Prevent duplicate requests
        if isLoadingTodaysData {
            print("🏠 HomeView: Already loading today's data, skipping duplicate request")
            return
        }
        
        print("🏠 HomeView: Loading today's visions...")
        isLoadingTodaysData = true
        
        Task {
            do {
                let visions = try await VisionManager.fetchUserVisions()
                print("🏠 HomeView: Fetched \(visions.count) user visions, checking today's posts...")
                
                var todaysData: [TodaysVisionData] = []
                let group = DispatchGroup()
                
                for vision in visions {
                    guard let visionId = vision.id else { continue }
                    
                    group.enter()
                    supabaseManager.fetchTodaysFriendsPosts(for: visionId) { posts, error in
                        defer { group.leave() }
                        
                        let todaysPost = posts?.first // Get the first post if any
                        let visionData = TodaysVisionData(
                            id: visionId,
                            vision: vision,
                            todaysPost: todaysPost
                        )
                        
                        DispatchQueue.main.async {
                            todaysData.append(visionData)
                        }
                    }
                }
                
                group.notify(queue: .main) {
                    // Sort by completion status (incomplete first) then by vision identity
                    self.todaysVisions = todaysData.sorted { first, second in
                        if first.isCompleted != second.isCompleted {
                            return !first.isCompleted // Incomplete first
                        }
                        return first.vision.identity < second.vision.identity
                    }
                    
                    self.isLoadingTodaysData = false
                    print("🏠 HomeView: Successfully loaded \(self.todaysVisions.count) today's visions")
                    
                    let completedCount = self.todaysVisions.filter { $0.isCompleted }.count
                    let incompleteCount = self.todaysVisions.count - completedCount
                    print("🏠 HomeView: \(completedCount) completed, \(incompleteCount) incomplete")
                }
                
            } catch {
                await MainActor.run {
                    print("❌ HomeView: Error loading today's visions: \(error.localizedDescription)")
                    self.isLoadingTodaysData = false
                }
            }
        }
    }
    
    private func handleVisionCardTap(visionData: TodaysVisionData) {
        if visionData.isCompleted {
            // Show the post details or do nothing
            print("📱 Tapped completed vision: \(visionData.vision.identity)")
        } else {
            // Navigate to camera to create a post for this vision
            print("📱 Tapped incomplete vision: \(visionData.vision.identity) - should open camera")
            // You can add navigation to camera here
            // For now, we'll trigger the camera via the tab bar
            NotificationCenter.default.post(name: NSNotification.Name("OpenCamera"), object: visionData.vision)
        }
    }
}

// MARK: - Custom Carousel Component

struct TodaysVisionsCarousel: View {
    let visions: [TodaysVisionData]
    let onVisionTap: (TodaysVisionData) -> Void
    
    @State private var scrollPosition: Int?
    
    var body: some View {
        GeometryReader { geometry in
            let screenWidth = geometry.size.width
            let centerX = screenWidth / 2
            let totalCardWidth = DesignSystem.Dimensions.visionCardWidth + DesignSystem.Layout.carouselCardSpacing
            // Calculate proper leading spacing to center the first card
            let leadingSpacing = centerX - (DesignSystem.Dimensions.visionCardWidth / 2)
            
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: DesignSystem.Layout.carouselCardSpacing) {
                    // Leading spacer for proper centering
                    Color.clear
                        .frame(width: leadingSpacing)
                    
                    ForEach(Array(visions.enumerated()), id: \.element.id) { index, visionData in
                        GeometryReader { cardGeometry in
                            let cardFrame = cardGeometry.frame(in: .named("carousel"))
                            let cardCenterX = cardFrame.midX
                            let distanceFromCenter = abs(cardCenterX - centerX)
                            let normalizedDistance = distanceFromCenter / totalCardWidth
                            
                            let scale = calculateScale(distance: normalizedDistance)
                            let opacity = calculateOpacity(distance: normalizedDistance)
                            let blur = calculateBlur(distance: normalizedDistance)
                            let isCenterCard = normalizedDistance < 0.4
                            
                            TodaysVisionCard(
                                vision: visionData.vision,
                                todaysPost: visionData.todaysPost,
                                onTap: {
                                    // Snap to center when tapped if not already centered
                                    if !isCenterCard {
                                        withAnimation(DesignSystem.Animation.carouselSpring) {
                                            scrollPosition = index
                                        }
                                    }
                                    onVisionTap(visionData)
                                }
                            )
                            .carouselEffect(
                                scale: scale,
                                opacity: opacity,
                                blur: blur,
                                showText: isCenterCard
                            )
                            .animation(DesignSystem.Animation.carouselTransition, value: isCenterCard)
                        }
                        .frame(
                            width: DesignSystem.Dimensions.visionCardWidth,
                            height: DesignSystem.Dimensions.visionCardHeight + DesignSystem.Spacing.xxl * 2
                        )
                        .id(index) // Important: ID for scroll targeting
                    }
                    
                    // Trailing spacer for proper centering
                    Color.clear
                        .frame(width: leadingSpacing)
                }
                .scrollTargetLayout() // Enable snap behavior for LazyHStack
                .padding(.vertical, DesignSystem.Spacing.medium)
            }
            .coordinateSpace(name: "carousel")
            .scrollTargetBehavior(.viewAligned) // Snap to aligned views
            .scrollPosition(id: $scrollPosition, anchor: .center) // Track and control scroll position
            .onAppear {
                // Start with the first incomplete vision centered
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                    let initialIndex = visions.firstIndex(where: { !$0.isCompleted }) ?? 0
                    withAnimation(.easeInOut(duration: 0.8)) {
                        scrollPosition = initialIndex
                    }
                }
            }
        }
        .frame(height: DesignSystem.Layout.carouselHeight)
        .clipped()
    }
    
    private func calculateScale(distance: CGFloat) -> CGFloat {
        let maxScale: CGFloat = 1.3
        let minScale: CGFloat = 0.7
        
        if distance < 0.5 {
            // Center card
            return maxScale
        } else if distance < 1.5 {
            // Adjacent cards
            let progress = (distance - 0.5) / 1.0
            return maxScale - (maxScale - 0.85) * progress
        } else {
            // Far cards
            return max(minScale, 0.85 - (distance - 1.5) * 0.1)
        }
    }
    
    private func calculateOpacity(distance: CGFloat) -> Double {
        if distance < 0.5 {
            return 1.0
        } else if distance < 2.0 {
            let progress = (distance - 0.5) / 1.5
            return 1.0 - progress * 0.4
        } else {
            return max(0.3, 0.6 - (distance - 2.0) * 0.1)
        }
    }
    
    private func calculateBlur(distance: CGFloat) -> CGFloat {
        if distance < 0.5 {
            return 0
        } else if distance < 1.5 {
            let progress = (distance - 0.5) / 1.0
            return progress * 2.0
        } else {
            return min(4.0, 2.0 + (distance - 1.5) * 0.5)
        }
    }
}

#Preview {
    HomeView()
        .environmentObject(SupabaseManager.shared)
        .environmentObject(DataCache.shared)
}
