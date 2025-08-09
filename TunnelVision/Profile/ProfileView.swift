import SwiftUI

// Post model for the grid content - Updated to work with Supabase data
struct Post: Identifiable {
    let id: UUID
    let backCameraImageUrl: String // Main/back camera image URL
    let frontCameraImageUrl: String // Front camera image URL (overlaid)
    let type: PostType
    let timestamp: Date
    let visionId: UUID
    let userId: UUID
    
    // Convert from SupabaseManager.PostModel
    init(from supabasePost: SupabaseManager.PostModel) {
        self.id = supabasePost.id ?? UUID()
        self.backCameraImageUrl = supabasePost.image_url_back
        self.frontCameraImageUrl = supabasePost.image_url_front
        self.type = .image // Could be determined by analyzing the URLs or adding a type field to DB
        self.timestamp = supabasePost.created_at ?? Date()
        self.visionId = supabasePost.vision_id
        self.userId = supabasePost.user_id
    }
}

enum PostType {
    case image
    case video
}

// Vision card model - Simplified for modern design
struct Vision: Identifiable {
    let id: UUID
    let visionId: UUID? // The actual vision ID from VisionModel
    let identity: String
    let action: String
    let schedule: String
    let reminder_on: Bool
    let reminder_at: String?
    let recentPhotoUrl: String?
    let streakCount: Int
    
    // Convert directly from VisionModel
    init(from visionModel: VisionModel) {
        self.id = UUID() // Generate new ID for SwiftUI List
        self.visionId = visionModel.id // Store the actual vision ID from database
        self.identity = visionModel.identity
        self.action = visionModel.action
        self.schedule = Self.formatSchedule(from: visionModel)
        self.reminder_on = visionModel.reminder_on
        self.reminder_at = visionModel.reminder_at
        self.recentPhotoUrl = nil // Will be set later if available
        self.streakCount = 0 // Will be calculated from real data later
    }
    
    // Create updated vision with photo URL
    func withPhoto(_ photoUrl: String?) -> Vision {
        return Vision(
            id: id,
            visionId: visionId,
            identity: identity,
            action: action,
            schedule: schedule,
            reminder_on: reminder_on,
            reminder_at: reminder_at,
            recentPhotoUrl: photoUrl,
            streakCount: streakCount
        )
    }
    
    // Private initializer for internal updates
    private init(id: UUID, visionId: UUID?, identity: String, action: String, schedule: String, reminder_on: Bool, reminder_at: String?, recentPhotoUrl: String?, streakCount: Int) {
        self.id = id
        self.visionId = visionId
        self.identity = identity
        self.action = action
        self.schedule = schedule
        self.reminder_on = reminder_on
        self.reminder_at = reminder_at
        self.recentPhotoUrl = recentPhotoUrl
        self.streakCount = streakCount
    }
    
    // Simplified schedule formatting
    private static func formatSchedule(from visionModel: VisionModel) -> String {
        let daysArray = visionModel.days.split(separator: ",").compactMap { Int($0.trimmingCharacters(in: .whitespaces)) }
        
        switch daysArray.count {
        case 0: return "No schedule set"
        case 7: return "Daily"
        case 5 where daysArray.sorted() == [1, 2, 3, 4, 5]: return "Weekdays"
        default:
            let dayNames = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
            let selectedDays = daysArray.compactMap { dayNames.indices.contains($0) ? dayNames[$0] : nil }
            return selectedDays.joined(separator: ", ")
        }
    }
}

// Modern Vision card component - Simplified
struct ModernVisionCard: View {
    let vision: Vision
    let onTap: () -> Void
    @State private var backgroundImage: UIImage?
    @State private var isLoadingImage = false
    
    var body: some View {
        Button(action: onTap) {
            ZStack(alignment: .bottomLeading) {
                // Background image or fallback
                Group {
                    if let backgroundImage = backgroundImage {
                        Image(uiImage: backgroundImage)
                            .resizable()
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else {
                        // Use VisionCardBackground as fallback
                        Image("VisionCardBackground")
                            .resizable()
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .overlay(
                                Group {
                                    if isLoadingImage {
                                        Color.black.opacity(0.3)
                                            .overlay(
                                                ProgressView()
                                                    .progressViewStyle(CircularProgressViewStyle(tint: .white))
                                                    .scaleEffect(0.8)
                                            )
                                    }
                                }
                            )
                    }
                }
                .clipped()
                
                // Text overlay with gradient background
                VStack(alignment: .leading, spacing: 2) {
                    // Vision title - bold and capitalized
                    Text(vision.action.uppercased())
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(.white)
                    
                    // Streak count
                    Text("\(vision.streakCount) streak")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.white.opacity(0.9))
                    
                    // Schedule
                    Text(vision.schedule)
                        .font(.system(size: 12, weight: .regular))
                        .foregroundColor(.white.opacity(0.8))
                        .lineLimit(1)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    LinearGradient(
                        gradient: Gradient(colors: [
                            Color.black.opacity(0.7),
                            Color.black.opacity(0.3),
                            Color.clear
                        ]),
                        startPoint: .bottom,
                        endPoint: .top
                    )
                )
            }
            .cornerRadius(16)
            .shadow(color: .black.opacity(0.2), radius: 3, x: 0, y: 2)
        }
        .aspectRatio(1, contentMode: .fit)
        .buttonStyle(PlainButtonStyle())
        .onAppear {
            loadBackgroundImage()
        }
    }
    
    private func loadBackgroundImage() {
        guard let photoUrl = vision.recentPhotoUrl, !photoUrl.isEmpty else { 
            return 
        }
        
        isLoadingImage = true
        ImageCache.shared.downloadAndCache(url: photoUrl) { image in
            DispatchQueue.main.async {
                self.backgroundImage = image
                self.isLoadingImage = false
            }
        }
    }
}

struct ProfileView: View {
    // Navigation state
    @State private var selectedVision: Vision? = nil
    @State private var showVisionTracker = false
    @State private var showProgressView = false
    @State private var showFriendsView = false
    @State private var showSettingsView = false
    @State private var showingVisionIdentityView = false
    @State private var selectedTab = 0 // 0: Posts, 1: Visions, 2: Highlight
    
    // Dynamic visions data from Supabase
    @State private var visions: [Vision] = []
    @State private var isLoadingVisions = false
    @State private var showError = false
    @State private var errorMessage = ""
    
    // Posts data from Supabase
    @State private var posts: [Post] = []
    @State private var isLoadingPosts = false
    @State private var postsError: String?
    
    // Friends data from Supabase
    @State private var friendsCount = 0
    @State private var isLoadingFriends = false
    
    @State private var showingNotificationSettings = false
    @State private var showingEditProfile = false
    
    @EnvironmentObject private var supabaseManager: SupabaseManager
    
    var body: some View {
        ZStack {
            // Background - black for main content
            Color.black.ignoresSafeArea(.all)
            
            // Main content - no background, let content show through
            VStack(spacing: 0) {
                // Profile content starts from top
                ScrollView {
                    VStack(spacing: 0) {
                        // Add top padding for header space
                        Spacer()
                            .frame(height: 100)
                        
                        // Profile image and info section
                        VStack(spacing: 16) {
                            // Profile image
                            ZStack {
                                // Profile image with white border instead of gradient
                                Circle()
                                    .stroke(Color.white, lineWidth: 4)
                                    .frame(width: 140, height: 140)
                                
                                // Profile image
                                if let profile = supabaseManager.userProfile,
                                   let profileImageUrl = profile.profileImageUrl,
                                   let url = URL(string: profileImageUrl) {
                                    AsyncImage(url: url) { image in
                                        image
                                            .resizable()
                                            .aspectRatio(contentMode: .fill)
                                            .frame(width: 134, height: 134)
                                            .clipShape(Circle())
                                    } placeholder: {
                                        Circle()
                                            .fill(Color.gray.opacity(0.3))
                                            .frame(width: 134, height: 134)
                                            .overlay(
                                                Image(systemName: "person.fill")
                                                    .font(.system(size: 50))
                                                    .foregroundColor(.white)
                                            )
                                    }
                                } else {
                                    // Sample profile image
                                    Image(systemName: "person.crop.circle.fill")
                                        .font(.system(size: 134))
                                        .foregroundColor(.white)
                                        .clipShape(Circle())
                                        .frame(width: 134, height: 134)
                                }
                            }
                            .padding(.top, 16)
                            
                            // User name
                            Text(supabaseManager.userProfile?.displayName ?? "David Pukha")
                                .font(.system(size: 28, weight: .bold))
                                .foregroundColor(.white)
                            
                            // Bio/Description
                            Text("Lorem ipsum dolor sit amet, consectetur adipiscing elit.")
                                .font(.system(size: 16))
                                .foregroundColor(.gray)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 20)
                            
                            // Stats row
                            HStack(spacing: 40) {
                                HStack(spacing: 4) {
                                    if isLoadingFriends {
                                        ProgressView()
                                            .progressViewStyle(CircularProgressViewStyle(tint: .white))
                                            .scaleEffect(0.8)
                                    }
                                    Text("\(friendsCount) Friend\(friendsCount == 1 ? "" : "s")")
                                    .font(.system(size: 18, weight: .semibold))
                                    .foregroundColor(.white)
                                }
                                
                                Text("4 Wins")
                                    .font(.system(size: 18, weight: .semibold))
                                    .foregroundColor(.white)
                            }
                            .padding(.top, 16)
                        }
                        .padding(.bottom, 24)
                        
                        // Action buttons
                        HStack(spacing: 8) {
                            // Create new vision button
                            Button(action: {
                                showingVisionIdentityView = true
                            }) {
                                Text("Create a new vision")
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundColor(.black)
                                    .frame(height: 56)
                                    .frame(maxWidth: .infinity)
                                    .background(Color.white)
                                    .cornerRadius(16)
                            }
                            
                            // Share button
                            Button(action: {
                                // Share action
                            }) {
                                Image(systemName: "square.and.arrow.up.fill")
                                    .font(.system(size: 18))
                                    .foregroundColor(.white)
                                    .frame(width: 56, height: 56)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 16)
                                            .stroke(Color.white.opacity(0.3), lineWidth: 2)
                                    )
                            }
                        }
                        .padding(.horizontal, 20)
                        .padding(.bottom, 30)
                        
                        // Tab selection
                        HStack(spacing: 12) {
                            ModernTabButton(title: "Posts", count: posts.count, isSelected: selectedTab == 0) {
                                selectedTab = 0
                            }
                            
                            ModernTabButton(title: "Visions", count: visions.count, isSelected: selectedTab == 1) {
                                selectedTab = 1
                            }
                            
                            ModernTabButton(title: "Highlight", count: 6, isSelected: selectedTab == 2) {
                                selectedTab = 2
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.horizontal, 20)
                        .padding(.bottom, 20)
                        
                        // Content based on selected tab
                        Group {
                            switch selectedTab {
                            case 0:
                                BeRealPostsGridView(posts: posts, isLoading: isLoadingPosts, error: postsError)
                            case 1:
                                VisionGridView(visions: visions, onVisionTap: { vision in
                                    selectedVision = vision
                                    showVisionTracker = true
                                })
                            case 2:
                                HighlightGridView()
                            default:
                                BeRealPostsGridView(posts: posts, isLoading: isLoadingPosts, error: postsError)
                            }
                        }
                    }
                }
            }
            
            // Header overlay - positioned on top with no background
            VStack {
                HStack {
                    // Friends button
                    Button(action: {
                        showFriendsView = true
                    }) {
                        Image(systemName: "person.2.badge.plus.fill")
                            .font(.system(size: 28))
                            .foregroundColor(.white)
                    }
                    
                    Spacer()
                    
                    // Settings button
                    Button(action: {
                        showSettingsView = true
                    }) {
                        Image(systemName: "gearshape.fill")
                            .font(.system(size: 28))
                            .foregroundColor(.white)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 24)
                .background(
                    LinearGradient(
                        stops: [
                            Gradient.Stop(color: .black.opacity(0.6), location: 0.00),
                            Gradient.Stop(color: .black.opacity(0), location: 1.00),
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                
                Spacer() // Push header to top
            }
            .background(Color.clear) // Make entire VStack transparent
        }
        .navigationBarHidden(true)
        .background(Color.clear)
        .preferredColorScheme(.dark) // Ensure dark mode
        .sheet(isPresented: $showVisionTracker) {
            if let vision = selectedVision, let visionId = vision.visionId {
                VisionTrackerView(
                    visionId: visionId,
                    identity: vision.identity,
                    action: vision.action,
                    schedule: vision.schedule,
                    streakDays: 0,
                    reminderOn: vision.reminder_on,
                    reminderAt: vision.reminder_at,
                    dismissEntireFlow: {
                        showVisionTracker = false
                    }
                )
            } else {
                // Fallback view if vision ID is missing
                VStack(spacing: 20) {
                    Text("Unable to load vision details")
                        .font(.title2)
                        .foregroundColor(.white)
                    
                    Text("This vision may not have been properly created.")
                        .font(.body)
                        .foregroundColor(.gray)
                        .multilineTextAlignment(.center)
                    
                    Button("Close") {
                        showVisionTracker = false
                    }
                    .padding()
                    .background(Color.white)
                    .foregroundColor(.black)
                    .cornerRadius(8)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.black)
            }
        }
        .fullScreenCover(isPresented: $showProgressView) {
            VisionProgressView()
        }
        .fullScreenCover(isPresented: $showFriendsView) {
            FriendsView()
        }
        .fullScreenCover(isPresented: $showSettingsView) {
            SettingsView()
        }
        .sheet(isPresented: $showingVisionIdentityView) {
            VisionIdentityView(onComplete: {
                showingVisionIdentityView = false
            })
        }
        .onAppear {
            fetchVisions()
            fetchUserPosts()
            fetchFriendsCount()
            
            NotificationCenter.default.addObserver(
                forName: NSNotification.Name("DismissVisionCreationFlow"),
                object: nil,
                queue: .main
            ) { _ in
                showingVisionIdentityView = false
            }
            
            NotificationCenter.default.addObserver(
                forName: NSNotification.Name("VisionCreated"),
                object: nil,
                queue: .main
            ) { _ in
                fetchVisions()
            }
            
            // Listen for new posts being created
            NotificationCenter.default.addObserver(
                forName: NSNotification.Name("PostCreated"),
                object: nil,
                queue: .main
            ) { _ in
                fetchUserPosts()
            }
        }
        .onDisappear {
            NotificationCenter.default.removeObserver(self, name: NSNotification.Name("DismissVisionCreationFlow"), object: nil)
            NotificationCenter.default.removeObserver(self, name: NSNotification.Name("VisionCreated"), object: nil)
            NotificationCenter.default.removeObserver(self, name: NSNotification.Name("PostCreated"), object: nil)
        }
        .alert("Error Loading Visions", isPresented: $showError) {
            Button("Retry") {
                fetchVisions()
            }
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage)
        }
        .refreshable {
            // Pull to refresh functionality
            await refreshData()
        }
    }
    
    // Fetch visions from Supabase - Simplified
    private func fetchVisions() {
        isLoadingVisions = true
        
        Task {
            do {
                let visionModels = try await VisionManager.fetchUserVisions()
                
                // Convert to Vision objects and fetch photos in parallel
                await withTaskGroup(of: Vision.self) { group in
                    for visionModel in visionModels {
                        group.addTask {
                            let vision = Vision(from: visionModel)
                            
                            // Try to get recent photo
                            if let visionId = visionModel.id {
                                return await withCheckedContinuation { continuation in
                                    self.supabaseManager.fetchMostRecentPost(for: visionId) { post, _ in
                                        let updatedVision = vision.withPhoto(post?.image_url_back)
                                        continuation.resume(returning: updatedVision)
                                    }
                                }
                            } else {
                                return vision
                            }
                        }
                    }
                    
                    var fetchedVisions: [Vision] = []
                    for await vision in group {
                        fetchedVisions.append(vision)
                    }
                    
                    await MainActor.run {
                        self.visions = fetchedVisions.sorted { $0.action < $1.action }
                        self.isLoadingVisions = false
                    }
                }
                
            } catch {
                await MainActor.run {
                    self.errorMessage = "Failed to load visions: \(error.localizedDescription)"
                    self.showError = true
                    self.isLoadingVisions = false
                }
            }
        }
    }
    
    // Fetch user's posts from Supabase
    private func fetchUserPosts() {
        guard !isLoadingPosts else { return }
        
        print("📱 ProfileView: Loading user posts...")
        isLoadingPosts = true
        postsError = nil
        
        supabaseManager.fetchUserPosts { [self] supabasePosts, error in
            DispatchQueue.main.async {
                self.isLoadingPosts = false
                
                if let supabasePosts = supabasePosts {
                    self.posts = supabasePosts.map { Post(from: $0) }
                    print("✅ ProfileView: Successfully loaded \(self.posts.count) user posts")
                } else if let error = error {
                    self.postsError = error
                    print("❌ ProfileView: Error loading user posts: \(error)")
                }
            }
        }
    }
    
    // Fetch friends count from Supabase
    private func fetchFriendsCount() {
        isLoadingFriends = true
        
        supabaseManager.fetchFriends { friends, error in
            DispatchQueue.main.async {
                self.isLoadingFriends = false
                
                if let friends = friends {
                    self.friendsCount = friends.count
                    print("✅ ProfileView: Successfully loaded \(self.friendsCount) friends")
                } else if let error = error {
                    print("❌ ProfileView: Error loading friends count: \(error)")
                }
            }
        }
    }
    
    // Refresh all data
    private func refreshData() async {
        await withTaskGroup(of: Void.self) { group in
            group.addTask {
                await MainActor.run {
                    self.fetchVisions()
                }
            }
            
            group.addTask {
                await MainActor.run {
                    self.fetchUserPosts()
                }
            }
            
            group.addTask {
                await MainActor.run {
                    self.fetchFriendsCount()
                }
            }
        }
    }
}

// Modern tab button component
struct ModernTabButton: View {
    let title: String
    let count: Int
    let isSelected: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            HStack(spacing: 2) {
                Text(title)
                    .font(.system(size: 16, weight: .semibold))
                
                Text("\(count)")
                    .font(.system(size: 12, weight: .semibold))
                    .offset(y: -2) // Slight vertical offset for superscript effect
            }
            .foregroundColor(isSelected ? .white : .white.opacity(0.6))
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(isSelected ? Color.white.opacity(0.2) : Color.clear)
            )
        }
        .buttonStyle(PlainButtonStyle())
    }
}

// BeReal-style Posts grid view with loading states
struct BeRealPostsGridView: View {
    let posts: [Post]
    let isLoading: Bool
    let error: String?
    
    private let columns = [
        GridItem(.flexible(), spacing: 4),
        GridItem(.flexible(), spacing: 4),
        GridItem(.flexible(), spacing: 4)
    ]
    
    var body: some View {
        Group {
            if isLoading {
                VStack(spacing: 20) {
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: .white))
                        .scaleEffect(1.2)
                    
                    Text("Loading posts...")
                        .font(.system(size: 16))
                        .foregroundColor(.gray)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 60)
            } else if let error = error {
                VStack(spacing: 20) {
                    Image(systemName: "exclamationmark.triangle")
                        .font(.system(size: 48))
                        .foregroundColor(.orange)
                    
                    Text("Failed to load posts")
                        .font(.title3)
                        .foregroundColor(.white)
                    
                    Text(error)
                        .font(.caption)
                        .foregroundColor(.gray)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 20)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 60)
            } else if posts.isEmpty {
                VStack(spacing: 20) {
                    Image(systemName: "camera")
                        .font(.system(size: 48))
                        .foregroundColor(.gray)
                    
                    Text("No posts yet")
                        .font(.title3)
                        .foregroundColor(.gray)
                    
                    Text("Start capturing your vision to see posts here")
                        .font(.caption)
                        .foregroundColor(.gray)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 60)
            } else {
                LazyVGrid(columns: columns, spacing: 4) {
                    ForEach(posts) { post in
                        BeRealPostCell(post: post)
                    }
                }
                .padding(.horizontal, 4)
                .padding(.bottom, 20)
            }
        }
    }
}

// BeReal-style post cell with dual camera overlay - Updated for real images with ImageCache
struct BeRealPostCell: View {
    let post: Post
    @State private var backImage: UIImage?
    @State private var frontImage: UIImage?
    @State private var isLoadingBack = false
    @State private var isLoadingFront = false
    
    private var isVideo: Bool {
        // Simple video detection - check if URL contains video indicators
        let backUrl = post.backCameraImageUrl.lowercased()
        let frontUrl = post.frontCameraImageUrl.lowercased()
        return backUrl.contains(".mp4") || backUrl.contains(".mov") || 
               frontUrl.contains(".mp4") || frontUrl.contains(".mov") ||
               backUrl.contains("video") || frontUrl.contains("video")
    }
    
    var body: some View {
        ZStack(alignment: .topLeading) {
            // Main back camera image
            Group {
                if let backImage = backImage {
                    Image(uiImage: backImage)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(maxWidth: .infinity)
                        .aspectRatio(4/5, contentMode: .fit)
                        .clipped()
                } else {
                    Rectangle()
                        .fill(Color.randomBackCamera)
                        .aspectRatio(4/5, contentMode: .fit)
                        .overlay(
                            Group {
                                if isLoadingBack {
                                    ProgressView()
                                        .progressViewStyle(CircularProgressViewStyle(tint: .white))
                                        .scaleEffect(0.8)
                                } else {
                                    Image(systemName: "photo")
                                        .font(.system(size: 24))
                                        .foregroundColor(.white.opacity(0.6))
                                }
                            }
                        )
                }
            }
            .cornerRadius(12)
            .overlay(
                // Video play icon if needed
                Group {
                    if isVideo || post.type == .video {
                        Image(systemName: "play.fill")
                            .font(.system(size: 16))
                            .foregroundColor(.white)
                            .background(
                                Circle()
                                    .fill(Color.black.opacity(0.6))
                                    .frame(width: 32, height: 32)
                            )
                    }
                }
            )
            
            // Front camera overlay (top-left corner)
            ZStack {
                // Front camera image
                Group {
                    if let frontImage = frontImage {
                        Image(uiImage: frontImage)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(width: 50, height: 66)
                            .clipped()
                    } else {
                        Rectangle()
                            .fill(Color.randomFrontCamera)
                            .frame(width: 50, height: 66)
                            .overlay(
                                Group {
                                    if isLoadingFront {
                                        ProgressView()
                                            .progressViewStyle(CircularProgressViewStyle(tint: .white))
                                            .scaleEffect(0.5)
                                    } else {
                                        Image(systemName: "person.crop.circle")
                                            .font(.system(size: 12))
                                            .foregroundColor(.white.opacity(0.6))
                                    }
                                }
                            )
                    }
                }
                .cornerRadius(8)
                
                // White border around front camera
                Rectangle()
                    .stroke(Color.white, lineWidth: 2)
                    .frame(width: 50, height: 66)
                    .cornerRadius(8)
            }
            .offset(x: 8, y: 8) // Position in top-left with some padding
        }
        .shadow(color: .black.opacity(0.1), radius: 2, x: 0, y: 1)
        .onAppear {
            loadImages()
        }
    }
    
    private func loadImages() {
        // Load back camera image using ImageCache
        if !post.backCameraImageUrl.isEmpty {
            isLoadingBack = true
            ImageCache.shared.downloadAndCache(url: post.backCameraImageUrl) { image in
                DispatchQueue.main.async {
                    self.backImage = image
                    self.isLoadingBack = false
                }
            }
        }
        
        // Load front camera image using ImageCache
        if !post.frontCameraImageUrl.isEmpty {
            isLoadingFront = true
            ImageCache.shared.downloadAndCache(url: post.frontCameraImageUrl) { image in
                DispatchQueue.main.async {
                    self.frontImage = image
                    self.isLoadingFront = false
                }
            }
        }
    }
}

// Vision grid view - Updated for perfect square cards
struct VisionGridView: View {
    let visions: [Vision]
    let onVisionTap: (Vision) -> Void
    
    private let columns = [
        GridItem(.flexible(), spacing: 16),
        GridItem(.flexible(), spacing: 16)
    ]
    
    var body: some View {
        if visions.isEmpty {
            VStack(spacing: 20) {
                Image(systemName: "eye.slash")
                    .font(.system(size: 48))
                    .foregroundColor(.gray)
                
                Text("No visions yet")
                    .font(.title3)
                    .foregroundColor(.gray)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 60)
        } else {
            LazyVGrid(columns: columns, spacing: 16) {
                ForEach(visions) { vision in
                    ModernVisionCard(vision: vision, onTap: {
                        onVisionTap(vision)
                    })
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 20)
        }
    }
}

// Highlight grid view
struct HighlightGridView: View {
    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "star.circle")
                .font(.system(size: 48))
                .foregroundColor(.gray)
            
            Text("No highlights yet")
                .font(.title3)
                .foregroundColor(.gray)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 60)
    }
}

// Simple color extensions for placeholders
extension Color {
    static var randomBackCamera: Color {
        return Color.gray.opacity(0.8)
    }
    
    static var randomFrontCamera: Color {
        return Color.gray.opacity(0.6)
    }
}

#Preview {
    ProfileView()
        .environmentObject(SupabaseManager.shared)
}
