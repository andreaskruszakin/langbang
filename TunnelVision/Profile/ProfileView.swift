import SwiftUI

// Post model for the grid content - Updated to work with Supabase data
struct UserPost: Identifiable {
    let id: UUID
    let backCameraImageUrl: String // Main/back camera image URL
    let frontCameraImageUrl: String // Front camera image URL (overlaid)
    let type: PostType
    let timestamp: Date
    let visionId: UUID
    let userId: UUID
    var likeCount: Int = 0
    var isPinned: Bool = false
    
    // Convert from SupabaseManager.PostModel
    init(from supabasePost: SupabaseManager.PostModel) {
        self.id = supabasePost.id ?? UUID()
        self.backCameraImageUrl = supabasePost.image_url_back
        self.frontCameraImageUrl = supabasePost.image_url_front
        self.type = .image // Could be determined by analyzing the URLs or adding a type field to DB
        self.timestamp = supabasePost.created_at ?? Date()
        self.visionId = supabasePost.vision_id
        self.userId = supabasePost.user_id
        self.likeCount = 0
        self.isPinned = supabasePost.is_pinned ?? false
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
    let action: String
    let schedule: String
    let reminder_on: Bool
    let reminder_at: String?
    let recentPhotoUrl: String?
    let streakCount: Int
    let emoji: String?
    
    // Convert directly from VisionModel
    init(from visionModel: VisionModel) {
        self.id = UUID() // Generate new ID for SwiftUI List
        self.visionId = visionModel.id // Store the actual vision ID from database
        self.action = visionModel.action
        self.schedule = Self.formatSchedule(from: visionModel)
        self.reminder_on = visionModel.reminder_on
        self.reminder_at = visionModel.reminder_at
        self.recentPhotoUrl = nil // Will be set later if available
        self.streakCount = 0 // Will be calculated from real data later
        self.emoji = visionModel.emoji
    }
    
    // Create updated vision with photo URL
    func withPhoto(_ photoUrl: String?) -> Vision {
        return Vision(
            id: id,
            visionId: visionId,
            action: action,
            schedule: schedule,
            reminder_on: reminder_on,
            reminder_at: reminder_at,
            recentPhotoUrl: photoUrl,
            streakCount: streakCount,
            emoji: emoji
        )
    }
    
    // Private initializer for internal updates
    private init(id: UUID, visionId: UUID?, action: String, schedule: String, reminder_on: Bool, reminder_at: String?, recentPhotoUrl: String?, streakCount: Int, emoji: String?) {
        self.id = id
        self.visionId = visionId
        self.action = action
        self.schedule = schedule
        self.reminder_on = reminder_on
        self.reminder_at = reminder_at
        self.recentPhotoUrl = recentPhotoUrl
        self.streakCount = streakCount
        self.emoji = emoji
    }
    
    // Simplified schedule formatting
    private static func formatSchedule(from visionModel: VisionModel) -> String {
        let daysArray: [Int] = visionModel.days ?? []
        if daysArray.isEmpty { return "No schedule set" }
        let setDays = Set(daysArray)
        if setDays.count == 7 { return "Daily" }
        if setDays == Set([1,2,3,4,5]) { return "Weekdays" }
        if setDays == Set([6,7]) { return "Weekends" }
        if setDays.count == 1 { return "Weekly" }
        let nameMap: [Int: String] = [1:"Mon",2:"Tue",3:"Wed",4:"Thu",5:"Fri",6:"Sat",7:"Sun"]
        let selected = daysArray.sorted().compactMap { nameMap[$0] }
        return selected.joined(separator: ", ")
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
    // Legacy tracker states removed
    @State private var showFriendsView = false
    @State private var showSettingsView = false
    @State private var showingVisionIdentityView = false
    // Remove tabs and post grid
    
    @State private var posts: [UserPost] = []
    @State private var navPath = NavigationPath()
    
    // Dynamic visions data from Supabase
    @State private var visions: [Vision] = []
    @State private var isLoadingVisions = false
    @State private var showError = false
    @State private var errorMessage = ""
    
    // Posts removed from ProfileView
    
    // Friends data from Supabase
    @State private var friendsCount = 0
    @State private var isLoadingFriends = false
    
    // Unused flags removed for clarity
    
    @EnvironmentObject private var supabaseManager: SupabaseManager
    
    var body: some View {
        NavigationStack(path: $navPath) {
        ZStack {
            // Background - black for main content (respect top safe area)
            Color.black
            
            // Main content inside a ScrollView
            VStack(spacing: 0) {
                ScrollView {
                    VStack(spacing: 0) {
                        // Compact header (avatar + username + badge) with centered Share button
                        CompactProfileHeader(
                            avatarURL: supabaseManager.userProfile?.profileImageUrl,
                            username: supabaseManager.userProfile?.username ?? ""
                        ) {
                            // Share action
                            let shareText = "@" + (supabaseManager.userProfile?.username ?? "profile")
                            let activityVC = UIActivityViewController(activityItems: [shareText], applicationActivities: nil)
                            UIApplication.shared.windows.first?.rootViewController?.present(activityVC, animated: true)
                        }
                        .padding(.bottom, 16)

                        // Visions section (unchanged)
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Visions")
                                .font(.system(size: 22, weight: .semibold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 20)
                            
                            // Wrapping flow layout for chips to fit content width
                            FlowLayout(spacing: 8) {
                                ForEach(visions, id: \.id) { v in
                                    HStack(alignment: .center, spacing: 8) {
                                        if let emoji = v.emoji, !emoji.isEmpty {
                                            Text(emoji)
                                                .font(.system(size: 17))
                                        }
                                        Text(v.action)
                                    .foregroundColor(.white)
                                            .font(.system(size: 17))
                                            .lineLimit(1)
                                    }
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .background(Color(red: 0.14618, green: 0.14662, blue: 0.15795))
                                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .circular))
                                }
                                Button(action: { showingVisionIdentityView = true }) {
                        HStack(spacing: 8) {
                                        Image(systemName: "plus")
                                        Text("New vision")
                                    }
                                    .font(.system(size: 17))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8, style: .circular)
                                            .stroke(Color(red: 0.14618, green: 0.14662, blue: 0.15795))
                                    )
                            }
                        }
                        .padding(.horizontal, 20)

                            // spacing below the grid
                            .padding(.top, 4)
                        }
                        .padding(.bottom, 20)
                        
                        // Info note before posts grid (unchanged)
                        HStack(spacing: 0.0) {
                            Text("Unpinned posts delete in 30 days unless you pin them")
                                .font(.system(.caption, weight: .medium))
                                .fixedSize(horizontal: false, vertical: true)
                                .foregroundStyle(.gray)
                            Image(systemName: "pin.fill")
                                .rotationEffect(.degrees(40))
                                .font(.system(size: 11.0))
                                .foregroundStyle(.gray)
                                .frame(width: 16.0, height: 16.0)
                        }
                        .frame(maxWidth: .infinity)
                        .clipped()

                        // Posts grid
                        PostsGridView(posts: posts, onPostTap: { post in
                            navPath.append(post.id)
                        })
                            .padding(.top, 12)
                            .padding(.bottom, 40)
                    }
                    .padding(.top, 64)
                }
                .coordinateSpace(name: "profileScroll")
            }
            // Minimal top bar (friends + settings)
            VStack {
                HStack {
                    Button(action: { showFriendsView = true }) {
                        Image(systemName: "person.2.badge.plus.fill")
                            .font(.system(size: 22))
                            .foregroundColor(.white)
                    }
                    Spacer()
                    Button(action: { showSettingsView = true }) {
                        Image(systemName: "gearshape.fill")
                            .font(.system(size: 22))
                            .foregroundColor(.white)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                Spacer()
            }
            .zIndex(50)
        }
        .navigationDestination(for: UUID.self) { pid in
            CommentView(postId: pid)
        }
        }
        .navigationBarHidden(true)
        .background(Color.clear)
        .preferredColorScheme(.dark) // Ensure dark mode
        // Removed legacy VisionTracker sheet
        .fullScreenCover(isPresented: $showFriendsView) {
            FriendsView()
        }
        .sheet(isPresented: $showSettingsView) {
            SettingsView()
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showingVisionIdentityView) {
            VisionIdentityView(onAddOwn: {
                showingVisionIdentityView = false
            })
        }
        .onAppear {
            fetchVisions()
            // Posts no longer used on profile
            fetchFriendsCount()
            fetchUserPosts()
            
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
            // Removed PostCreated listener
        }
        .onDisappear {
            NotificationCenter.default.removeObserver(self, name: NSNotification.Name("DismissVisionCreationFlow"), object: nil)
            NotificationCenter.default.removeObserver(self, name: NSNotification.Name("VisionCreated"), object: nil)
            NotificationCenter.default.removeObserver(self, name: NSNotification.Name("PostCreated"), object: nil)
        }
        .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("PostPinToggled"))) { notif in
            // Update the specific post's isPinned, then re-sort
            if let info = notif.userInfo,
               let idString = info["postId"] as? String,
               let toggledId = UUID(uuidString: idString),
               let newPinned = info["isPinned"] as? Bool {
                if let idx = self.posts.firstIndex(where: { $0.id == toggledId }) {
                    self.posts[idx].isPinned = newPinned
                }
            }
            self.posts.sort { lhs, rhs in
                if lhs.isPinned != rhs.isPinned { return lhs.isPinned && !rhs.isPinned }
                return lhs.timestamp > rhs.timestamp
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("PostDeleted"))) { notif in
            if let info = notif.userInfo,
               let idString = info["postId"] as? String,
               let deletedId = UUID(uuidString: idString) {
                self.posts.removeAll { $0.id == deletedId }
            }
        }
        .alert("Error Loading Visions", isPresented: $showError) {
            Button("Retry") {
                fetchVisions()
            }
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage)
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
    
    // Removed posts fetch
    private func fetchUserPosts() {
        supabaseManager.fetchUserPosts { models, error in
            DispatchQueue.main.async {
                if let models = models {
                    let mapped = models.map { UserPost(from: $0) }
                    // Pinned first, then by created time desc
                    self.posts = mapped.sorted { lhs, rhs in
                        if lhs.isPinned != rhs.isPinned { return lhs.isPinned && !rhs.isPinned }
                        return lhs.timestamp > rhs.timestamp
                    }
                } else {
                    self.posts = []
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
    
}

// MARK: - Profile Tabs
// Removed CustomTabBar and bookmarks

// MARK: - Simple FlowLayout for wrapping content-sized chips
private struct FlowLayout<Content: View>: View {
    let spacing: CGFloat
    let content: () -> Content

    init(spacing: CGFloat = 8, @ViewBuilder content: @escaping () -> Content) {
        self.spacing = spacing
        self.content = content
    }
    
    var body: some View {
        WrappingLayout(spacing: spacing) {
            content()
        }
    }
}

private struct WrappingLayout: Layout {
    var spacing: CGFloat = 8

    init(spacing: CGFloat = 8) {
        self.spacing = spacing
    }

    func makeCache(subviews: Subviews) -> () { () }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var currentX: CGFloat = 0
        var totalHeight: CGFloat = 0
        var lineHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            let interitem = currentX > 0 ? spacing : 0
            if currentX > 0 && currentX + interitem + size.width > maxWidth {
                totalHeight += lineHeight + spacing
                currentX = 0
                lineHeight = 0
            }
            lineHeight = max(lineHeight, size.height)
            currentX += interitem + size.width
        }

        totalHeight += lineHeight

        let width = maxWidth.isFinite ? maxWidth : currentX
        return CGSize(width: width, height: totalHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let maxWidth = bounds.width
        var currentX: CGFloat = 0
        var currentY: CGFloat = bounds.minY
        var lineHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            let interitem = currentX > 0 ? spacing : 0
            if currentX > 0 && currentX + interitem + size.width > maxWidth {
                currentX = 0
                currentY += lineHeight + spacing
                lineHeight = 0
            }

            let origin = CGPoint(x: bounds.minX + currentX + interitem, y: currentY)
            subview.place(at: origin, proposal: ProposedViewSize(width: size.width, height: size.height))
            lineHeight = max(lineHeight, size.height)
            currentX += interitem + size.width
        }
    }
}

// MARK: - Button Styles
private struct ProfileButtonStyle: ButtonStyle {
    var alignment: Alignment = .center
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 16, weight: .regular))
            .foregroundColor(.white)
            .frame(height: 51)
            .frame(maxWidth: .infinity, alignment: alignment)
            .padding(.horizontal, 16)
            .background(Color(red: 0.14618, green: 0.14662, blue: 0.15795))
            .cornerRadius(24)
            .opacity(configuration.isPressed ? 0.85 : 1)
    }
}

private struct ProfileIconButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 16, weight: .regular))
                        .foregroundColor(.white)
            .frame(width: 38, height: 38)
            .background(Color(red: 0.118, green: 0.118, blue: 0.118))
            .cornerRadius(12)
            .opacity(configuration.isPressed ? 0.85 : 1)
    }
}

// MARK: - Compact header component
private struct CompactProfileHeader: View {
    let avatarURL: String?
    let username: String
    var onShare: () -> Void
    
    var body: some View {
        VStack(spacing: 16) {
            HStack(spacing: 16) {
                AvatarView(urlString: avatarURL)
                    .frame(width: 75, height: 75)

                VStack(alignment: .leading, spacing: 6) {
                    Text(username)
                        .font(.system(.title2, weight: .semibold))
                            .foregroundColor(.white)

                    HStack(alignment: .top, spacing: 4) {
                        HStack(alignment: .top, spacing: 0) {
                            Image(systemName: "laurel.leading")
                                .font(.system(size: 10))
                                .foregroundColor(Color(red: 0.9192, green: 0.6894, blue: 0.1814))
                                .frame(width: 7, height: 14)
                                .clipShape(RoundedRectangle(cornerRadius: 8, style: .circular))
                            Image(systemName: "trophy.fill")
                                .font(.system(size: 10))
                                .foregroundColor(Color(red: 0.9192, green: 0.6894, blue: 0.1814))
                                .frame(width: 11, height: 14)
                            Image(systemName: "laurel.trailing")
                                .font(.system(size: 10))
                                .foregroundColor(Color(red: 0.9192, green: 0.6894, blue: 0.1814))
                                .frame(width: 7, height: 14)
                                .clipShape(RoundedRectangle(cornerRadius: 8, style: .circular))
                        }
                        .clipped()
                        HStack(alignment: .top, spacing: 2) {
                            Text("Top")
                                .font(.system(.caption, weight: .semibold))
                                .fixedSize()
                                .foregroundColor(Color(red: 0.9192, green: 0.6894, blue: 0.1814))
                            Text("--%")
                                .font(.system(.caption, weight: .semibold))
                                .fixedSize()
                                .foregroundColor(Color(red: 0.9192, green: 0.6894, blue: 0.1814))
                        }
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .circular))
                    .overlay {
                        RoundedRectangle(cornerRadius: 8, style: .circular)
                            .stroke(Color.gray.opacity(0.25))
                    }
                }
                Spacer()
            }
            .padding(.horizontal, 16)

            // Share button centered
            HStack {
                Button(action: onShare) {
                    HStack(spacing: 8) {
                        Image(systemName: "square.and.arrow.up.fill")
                            .font(.system(size: 18, weight: .regular))
                            .symbolRenderingMode(.monochrome)
                        Text("Share Profile")
                            .font(.system(.body, weight: .semibold))
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(ProfileButtonStyle())
            }
            .padding(.horizontal, 16)
        }
    }
}

private struct AvatarView: View {
    let urlString: String?

    var body: some View {
        ZStack {
            if let urlString, let url = URL(string: urlString) {
                AsyncImage(url: url) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    ProgressView()
                }
            } else {
                Color.gray.opacity(0.3)
                    .overlay(Image(systemName: "person.fill").foregroundColor(.white))
            }
        }
        .clipShape(Circle())
        .overlay {
            ZStack {
                Circle().stroke(.white, lineWidth: 2)
                Circle().stroke(.black)
            }
        }
    }
}



// Compact icon tab bar to match Play reference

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

// MARK: - Posts Grid (2 columns, 266pt cards with overlays)
private struct PostsGridView: View {
    let posts: [UserPost]
    var onPostTap: ((UserPost) -> Void)? = nil
    private let columns: [GridItem] = [
        GridItem(.flexible(), spacing: 4),
        GridItem(.flexible(), spacing: 4),
        GridItem(.flexible(), spacing: 4)
    ]

    var body: some View {
                LazyVGrid(columns: columns, spacing: 4) {
                    ForEach(posts) { post in
                Button(action: { onPostTap?(post) }) {
                    PostCardView(post: post)
                    }
                .buttonStyle(.plain)
                }
        }
                .padding(.bottom, 20)
    }
}

private struct PostCardView: View {
    let post: UserPost
    @State private var isPinnedLocal: Bool

    init(post: UserPost) {
        self.post = post
        _isPinnedLocal = State(initialValue: post.isPinned)
    }
    
    var body: some View {
        ZStack(alignment: .top) {
        }
        .frame(maxWidth: .infinity)
        .frame(height: 180.0, alignment: .top)
        .background(alignment: .topLeading) {
        ZStack(alignment: .topLeading) {
                // Main image with robust loading + fallback
                if !post.backCameraImageUrl.isEmpty {
                    let thumb = SupabaseImageURL.transformed(post.backCameraImageUrl, width: 300, quality: 60)
                    AsyncImage(url: URL(string: thumb)) { phase in
                        switch phase {
                        case .success(let image):
                            image.resizable()
                        .aspectRatio(contentMode: .fill)
                        case .failure(_):
                            Color(red: 0.12, green: 0.12, blue: 0.12)
                        case .empty:
                            ProgressView()
                        @unknown default:
                            Color.black
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .clipped()
                } else {
                    Color(red: 0.12, green: 0.12, blue: 0.12)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .clipped()
                }

                // (moved) pin badge overlay added below

                // Small top-left overlay image with border
                if !post.frontCameraImageUrl.isEmpty {
                    let thumb = SupabaseImageURL.transformed(post.frontCameraImageUrl, width: 120, quality: 60)
                    AsyncImage(url: URL(string: thumb)) { phase in
                        switch phase {
                        case .success(let image):
                            image.resizable()
                                .aspectRatio(contentMode: .fill)
                        case .failure(_):
                            Color(red: 0.2, green: 0.2, blue: 0.2)
                        case .empty:
                                    ProgressView()
                        @unknown default:
                            Color(red: 0.2, green: 0.2, blue: 0.2)
                        }
                    }
                    .frame(width: 48.0, height: 64.0)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .circular))
                    .overlay {
                        RoundedRectangle(cornerRadius: 8, style: .circular)
                            .stroke(Color(red: 0.07843, green: 0.07843, blue: 0.07843), lineWidth: 2)
                    }
                    .zIndex(10)
                    .offset(x: 8, y: 8)
                                } else {
                    Color(red: 0.2, green: 0.2, blue: 0.2)
                        .frame(width: 48.0, height: 64.0)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .circular))
                        .overlay {
                            RoundedRectangle(cornerRadius: 8, style: .circular)
                                .stroke(Color(red: 0.07843, green: 0.07843, blue: 0.07843), lineWidth: 2)
                        }
                        .zIndex(10)
                        .offset(x: 8, y: 8)
                }
            }
        }
        .overlay(alignment: .topTrailing) {
            if isPinnedLocal {
                ZStack(alignment: .topTrailing) {
                    Image(systemName: "pin.fill")
                        .rotationEffect(.degrees(40))
                        .font(.system(size: 10.0, weight: .bold))
                        .foregroundStyle(.black)
                        .frame(width: 20.0, height: 20.0)
                        .background(Color.white)
                        .clipShape(RoundedRectangle(cornerRadius: 64.0, style: .circular))
                        .zIndex(10.0)
                        .offset(x: -8.0, y: 8.0)
                }
            }
        }
        .overlay(alignment: .bottomLeading) {
            ZStack(alignment: .bottomLeading) {
                HStack(spacing: 0) {
                    Image(systemName: "flame.fill")
                        .font(.system(size: 13.0))
                        .frame(width: 17, height: 25)
                    Text("\(post.likeCount)")
                        .font(.system(.footnote, weight: .medium))
                        .foregroundStyle(.primary)
                }
                .opacity(post.likeCount > 0 ? 1 : 0)
                            .clipped()
                .zIndex(10)
                .offset(x: 8, y: -8)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .circular))
        .contextMenu {
            Button { pinSelf() } label: {
                // Apple guidance: place a Label followed by a Text for subtitle
                if isPinnedLocal {
                    Label("Unpin", systemImage: "pin.slash.fill")
                    Text("No longer saved forever")
                    } else {
                    Label("Pin", systemImage: "pin.fill")
                    Text("Saves the post forever in your profile")
                }
            }
            Button {
                UIPasteboard.general.string = post.backCameraImageUrl
            } label: {
                Label("Save", systemImage: "square.and.arrow.down")
            }
            Button {
                if let url = URL(string: post.backCameraImageUrl) {
                    let av = UIActivityViewController(activityItems: [url], applicationActivities: nil)
                    UIApplication.shared.windows.first?.rootViewController?.present(av, animated: true)
                }
            } label: {
                Label("Share", systemImage: "square.and.arrow.up")
            }
            Divider()
            Button(role: .destructive) {
                confirmAndDelete()
            } label: {
                Label("Delete", systemImage: "trash")
            }
        }
    }

    private func confirmAndDelete() {
        let alert = UIAlertController(title: "Delete my Post.", message: "Are you really sure?", preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel, handler: nil))
        alert.addAction(UIAlertAction(title: "Delete", style: .destructive, handler: { _ in
            performDelete()
        }))
        UIApplication.shared.windows.first?.rootViewController?.present(alert, animated: true)
    }

    private func performDelete() {
        let model = SupabaseManager.PostModel(
            id: post.id,
            user_id: post.userId,
            vision_id: post.visionId,
            image_url_back: post.backCameraImageUrl,
            image_url_front: post.frontCameraImageUrl,
            caption: nil,
            created_at: post.timestamp
        )
        SupabaseManager.shared.deletePost(model) { success, error in
            if success {
                NotificationCenter.default.post(name: NSNotification.Name("PostDeleted"), object: nil, userInfo: ["postId": post.id.uuidString])
            } else {
                print("❌ Delete failed: \(error ?? "unknown")")
            }
        }
    }

    private func pinSelf() {
        let postId = post.id
        let target = !isPinnedLocal
        // Optimistically update UI
        isPinnedLocal = target
        SupabaseManager.shared.pinPost(postId: postId, isPinned: target) { success, error in
            if !success {
                // Revert if backend fails
                isPinnedLocal.toggle()
                print("❌ Pin toggle failed: \(error ?? "unknown")")
            } else {
                // Notify parent to re-sort: pinned items first
                NotificationCenter.default.post(
                    name: NSNotification.Name("PostPinToggled"),
                    object: nil,
                    userInfo: [
                        "postId": postId.uuidString,
                        "isPinned": target
                    ]
                )
            }
        }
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

// MARK: - Profile Cover (Play-style)
private struct StretchyCoverView: View {
    let coverURL: URL?
    let name: String
    let bio: String?
    let friendsCount: Int
    var onFriends: () -> Void
    var onSettings: () -> Void
    
    var body: some View {
        ZStack(alignment: .topLeading) {
            // Background handled below; content overlay moved to .overlay
            Color.clear
        }
        .frame(maxWidth: .infinity, alignment: .top)
        .frame(height: 420)
        .background(alignment: .top) {
            GeometryReader { geo in
                let y = geo.frame(in: .named("profileScroll")).minY
                let pull = max(0, y)
                let safeTop = geo.safeAreaInsets.top
                ZStack(alignment: .top) {
                    // Cover image that stretches as you pull down
                    Group {
                        if let coverURL {
                            AsyncImage(url: coverURL) { image in
                                image.resizable().scaledToFill()
                            } placeholder: {
                                Color.black
                            }
        } else {
                            Color.black
                        }
                    }
                    // Extend under the status bar by accounting for top safe area
                    .frame(width: geo.size.width, height: 420 + pull + safeTop + 1)
                    .offset(y: -(pull + safeTop + 1))
                    .clipped()

                    // Restore full linear gradient: black -> clear -> black
                    Rectangle()
                        .fill(
                            .linearGradient(colors: [
                                .black,
                                .clear,
                                .clear,
                                .black
                            ], startPoint: .top, endPoint: .bottom),
                        )
                        .frame(width: geo.size.width, height: 420 + pull + safeTop + 1)
                        .offset(y: -(pull + safeTop + 1))
                        .allowsHitTesting(false)
                }
            }
        }
        // Bottom-left content overlay (name, bio, friends)
        .overlay(alignment: .bottomLeading) {
            VStack(alignment: .leading, spacing: 16) {
                Text(name)
                    .font(.system(.title, weight: .semibold))
                    .foregroundColor(.white)
                if let bio, !bio.isEmpty {
                    Text(bio)
                        .font(.system(.body))
                        .foregroundColor(.white)
                }
                HStack(spacing: 0) {
                    Text("\(friendsCount)")
                        .font(.system(.body))
                        .foregroundColor(.white)
                    Text(" Friends")
                        .font(.system(.body))
                .foregroundColor(.gray)
        }
            }
            .padding(.leading, 16)
            .padding(.bottom, 24)
        }
        .clipped()
    }
}

#Preview {
    ProfileView()
        .environmentObject(SupabaseManager.shared)
}

