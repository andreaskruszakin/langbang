import SwiftUI

struct RealPostCard: View {
    let post: SupabaseManager.PostModel
    @State private var backImage: UIImage?
    @State private var frontImage: UIImage?
    @State private var isLoadingImages = true
    
    @State private var visionAction: String = "Loading..."
    @State private var userName: String = "Loading..."
    @State private var userProfileImage: String?
    @State private var isLoadingData = true
    
    // Like system state
    @State private var likeCount: Int = 0
    @State private var isLikedByUser: Bool = false
    @State private var isLikingInProgress: Bool = false
    
    // Comment system state
    @State private var commentCount: Int = 0
    @State private var recentComments: [SupabaseManager.CommentModel] = []
    @State private var showingCommentSheet: Bool = false
    @State private var newCommentText: String = ""
    @State private var isAddingComment: Bool = false
    
    // Share system state
    @State private var showingShareSheet: Bool = false
    @State private var shareItems: [Any] = []
    
    @EnvironmentObject private var supabaseManager: SupabaseManager
    
    var body: some View {
        VStack(spacing: 0) {
            // Header with user info
            HStack(spacing: 8) {
                if let profileImageUrl = userProfileImage, let url = URL(string: profileImageUrl) {
                    AsyncImage(url: url) { image in
                        image
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(width: 36, height: 36)
                            .clipShape(Circle())
                    } placeholder: {
                        Circle()
                            .fill(Color.gray.opacity(0.3))
                            .frame(width: 36, height: 36)
                            .overlay(
                                ProgressView()
                                    .scaleEffect(0.6)
                            )
                    }
                } else {
                    Circle()
                        .fill(Color.gray.opacity(0.3))
                        .frame(width: 36, height: 36)
                        .overlay(
                            Image(systemName: "person.fill")
                                .font(.system(size: 18))
                                .foregroundColor(.white)
                        )
                }
                
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(userName)
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(.white)
                        
                        Text(timeAgoDisplay)
                            .font(.system(size: 14))
                            .foregroundColor(.gray)
                    }
                    
                    Text(visionAction)
                        .font(.system(size: 14))
                        .foregroundColor(.gray)
                }
                
                Spacer()
                
                // More options button
                Button(action: {
                    // Handle more options
                }) {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 18))
                        .foregroundColor(.white)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 8)
            
            // BeReal-style dual images - much taller and cleaner
            ZStack {
                // Main back camera image (full background)
                Rectangle()
                    .fill(Color.gray.opacity(0.2))
                    .frame(height: 520) // Much taller like BeReal
                    .overlay(
                        Group {
                            if isLoadingImages {
                                ProgressView()
                                    .progressViewStyle(CircularProgressViewStyle(tint: .white))
                            } else if let backImage = backImage {
                                Image(uiImage: backImage)
                                    .resizable()
                                    .aspectRatio(contentMode: .fill)
                                    .frame(height: 520)
                                    .clipShape(RoundedRectangle(cornerRadius: 16))
                                    .clipped()
                            } else {
                                VStack(spacing: 12) {
                                    Image(systemName: "camera")
                                        .font(.system(size: 32))
                                        .foregroundColor(.gray)
                                    Text("Failed to load image")
                                        .font(.system(size: 14))
                                        .foregroundColor(.gray)
                                }
                            }
                        }
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                
                // Front camera image (small overlay in top-left)
                VStack {
                    HStack {
                        ZStack {
                            // Black background with slight transparency
                            RoundedRectangle(cornerRadius: 16)
                                .fill(Color.black.opacity(0.9))
                                .frame(width: 120, height: 160)
                            
                            if let frontImage = frontImage {
                                Image(uiImage: frontImage)
                                    .resizable()
                                    .aspectRatio(contentMode: .fill)
                                    .frame(width: 116, height: 156)
                                    .clipShape(RoundedRectangle(cornerRadius: 14))
                                    .clipped()
                            } else if !isLoadingImages {
                                VStack(spacing: 6) {
                                    Image(systemName: "person.crop.circle")
                                        .font(.system(size: 20))
                                        .foregroundColor(.gray)
                                    Text("No selfie")
                                        .font(.system(size: 11))
                                        .foregroundColor(.gray)
                                }
                            }
                        }
                        .padding(.top, 16)
                        .padding(.leading, 16)
                        
                        Spacer()
                    }
                    
                    Spacer()
                }
            }
            
            // Bottom section with interactions
            VStack(spacing: 0) {
                // Interaction buttons
                HStack(spacing: 24) {
                    Button(action: {
                        handleLikeToggle()
                    }) {
                        HStack(spacing: 4) {
                            Image(systemName: isLikedByUser ? "flame.fill" : "flame")
                            .font(.system(size: 22))
                                .foregroundColor(isLikedByUser ? .orange : .white)
                                .scaleEffect(isLikingInProgress ? 1.2 : 1.0)
                                .animation(.easeInOut(duration: 0.1), value: isLikingInProgress)
                        }
                    }
                    .disabled(isLikingInProgress)
                    
                    Button(action: {
                        showingCommentSheet = true
                    }) {
                        HStack(spacing: 4) {
                        Image(systemName: "message")
                            .font(.system(size: 22))
                            .foregroundColor(.white)
                            
                            if commentCount > 0 {
                                Text("\(commentCount)")
                                    .font(.system(size: 14, weight: .medium))
                                    .foregroundColor(.white)
                            }
                        }
                    }
                    
                    Button(action: {
                        sharePost()
                    }) {
                        Image(systemName: "paperplane")
                            .font(.system(size: 22))
                            .foregroundColor(.white)
                    }
                    
                    Spacer()
                }
                .padding(.horizontal, 16)
                .padding(.top, 16)
                .padding(.bottom, 12)
                
                HStack {
                    if likeCount > 0 {
                        Text("\(likeCount) \(likeCount == 1 ? "respect" : "respects")")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.white)
                    } else {
                        Text("Be the first to respect this")
                            .font(.system(size: 14))
                            .foregroundColor(.gray)
                    }
                    
                    Spacer()
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 8)
                
                // Caption
                if let caption = post.caption, !caption.isEmpty {
                    HStack {
                        Text(caption)
                            .font(.system(size: 15))
                            .foregroundColor(.white)
                            .multilineTextAlignment(.leading)
                            .lineLimit(nil)
                        Spacer()
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 8)
                }
                
                // Recent comments preview
                if !recentComments.isEmpty {
                    VStack(spacing: 8) {
                        ForEach(recentComments.prefix(2), id: \.id) { comment in
                            HStack(spacing: 8) {
                                // Profile image
                                AsyncImage(url: comment.profileImageUrl.flatMap(URL.init)) { image in
                                    image
                                        .resizable()
                                        .aspectRatio(contentMode: .fill)
                                } placeholder: {
                    Circle()
                        .fill(Color.pink)
                                }
                        .frame(width: 24, height: 24)
                                .clipShape(Circle())
                                
                                // Comment text with username
                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(spacing: 4) {
                                        Text(comment.displayName ?? comment.username ?? "Unknown")
                                            .font(.system(size: 14, weight: .semibold))
                                            .foregroundColor(.white)
                                        
                                        Text(comment.comment_text)
                        .font(.system(size: 14))
                        .foregroundColor(.white)
                                            .lineLimit(2)
                                    }
                                }
                    
                    Spacer()
                            }
                        }
                    
                        if commentCount > 2 {
                            HStack {
                                Text("View all \(commentCount) comments")
                        .font(.system(size: 14))
                        .foregroundColor(.gray)
                                    .onTapGesture {
                                        showingCommentSheet = true
                                    }
                                Spacer()
                            }
                        }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 16)
                }
            }
        }
        .background(Color.black)
        .cornerRadius(16)
        .padding(.horizontal, 0)
        .padding(.bottom, 20)
        .onAppear {
            loadImages()
            loadPostData()
            loadLikeInfo()
            loadCommentInfo()
        }
        .sheet(isPresented: $showingCommentSheet) {
            CommentSheet(
                post: post,
                comments: $recentComments,
                commentCount: $commentCount,
                newCommentText: $newCommentText,
                isAddingComment: $isAddingComment
            )
            .environmentObject(supabaseManager)
        }
        .sheet(isPresented: $showingShareSheet) {
            ShareSheet(activityItems: shareItems)
        }
    }
    
    private var timeAgoDisplay: String {
        guard let createdAt = post.created_at else { return "1h" }
        
        let now = Date()
        let interval = now.timeIntervalSince(createdAt)
        
        if interval < 60 {
            return "now"
        } else if interval < 3600 {
            let minutes = Int(interval / 60)
            return "\(minutes)m"
        } else if interval < 86400 {
            let hours = Int(interval / 3600)
            return "\(hours)h"
        } else {
            let days = Int(interval / 86400)
            return "\(days)d"
        }
    }
    
    private func loadImages() {
        guard !post.image_url_back.isEmpty,
              !post.image_url_front.isEmpty else {
            isLoadingImages = false
            return
        }
        
        let group = DispatchGroup()
        
        // Load back camera image using cache
        group.enter()
        ImageCache.shared.downloadAndCache(url: post.image_url_back) { image in
            DispatchQueue.main.async {
                self.backImage = image
                group.leave()
            }
        }
        
        // Load front camera image using cache
        group.enter()
        ImageCache.shared.downloadAndCache(url: post.image_url_front) { image in
            DispatchQueue.main.async {
                self.frontImage = image
                group.leave()
            }
        }
        
        // Update loading state when both requests complete
        group.notify(queue: .main) {
            self.isLoadingImages = false
        }
    }
    
    private func loadPostData() {
        Task {
            await loadVisionData()
            await loadUserData()
            
            await MainActor.run {
                isLoadingData = false
            }
        }
    }
    
    private func loadVisionData() async {
        do {
            let response = try await SupabaseManager.shared.client.from("visions")
                .select("action, identity")
                .eq("id", value: post.vision_id.uuidString)
                .limit(1)
                .execute()
            
            if response.status == 200, !response.data.isEmpty {
                if let jsonArray = try? JSONSerialization.jsonObject(with: response.data) as? [[String: Any]],
                   let visionData = jsonArray.first,
                   let action = visionData["action"] as? String {
                    
                    await MainActor.run {
                        self.visionAction = action.capitalized
                    }
                }
            }
        } catch {
            print("❌ Error loading vision data: \(error)")
            await MainActor.run {
                self.visionAction = "Vision"
            }
        }
    }
    
    private func loadUserData() async {
        do {
            let response = try await SupabaseManager.shared.client.from("user_profiles")
                .select("displayName, username, profile_image_url")
                .eq("id", value: post.user_id.uuidString)
                .limit(1)
                .execute()
            
            if response.status == 200, !response.data.isEmpty {
                if let jsonArray = try? JSONSerialization.jsonObject(with: response.data) as? [[String: Any]],
                   let userData = jsonArray.first {
                    
                    let displayName = userData["displayName"] as? String
                    let username = userData["username"] as? String
                    let profileImageUrl = userData["profile_image_url"] as? String
                    
                    await MainActor.run {
                        self.userName = displayName ?? username ?? "User"
                        self.userProfileImage = profileImageUrl
                    }
                }
            }
        } catch {
            print("❌ Error loading user data: \(error)")
            await MainActor.run {
                self.userName = "User"
            }
        }
    }
    
    private func loadLikeInfo() {
        guard let postId = post.id else {
            print("❌ Post ID is nil, cannot load like info")
            return
        }
        
        supabaseManager.fetchPostLikeInfo(postId: postId) { likeInfo, error in
            DispatchQueue.main.async {
                if let likeInfo = likeInfo {
                    self.likeCount = likeInfo.likeCount
                    self.isLikedByUser = likeInfo.isLikedByCurrentUser
                    print("✅ Like info loaded - Count: \(likeInfo.likeCount), User liked: \(likeInfo.isLikedByCurrentUser)")
                } else if let error = error {
                    print("❌ Error loading like info: \(error)")
                }
            }
        }
    }
    
    private func handleLikeToggle() {
        guard let postId = post.id else {
            print("❌ Post ID is nil, cannot toggle like")
            return
        }
        
        // Prevent multiple simultaneous like requests
        if isLikingInProgress { return }
        
        isLikingInProgress = true
        
        // Optimistic UI update
        let wasLiked = isLikedByUser
        let originalCount = likeCount
        
        isLikedByUser.toggle()
        likeCount += isLikedByUser ? 1 : -1
        
        let action: (UUID, @escaping (Bool, String?) -> Void) -> Void = isLikedByUser ? supabaseManager.likePost : supabaseManager.unlikePost
        
        action(postId) { success, error in
            DispatchQueue.main.async {
                self.isLikingInProgress = false
                
                if !success {
                    // Revert optimistic update on failure
                    self.isLikedByUser = wasLiked
                    self.likeCount = originalCount
                    
                    if let error = error {
                        print("❌ Like toggle failed: \(error)")
                    }
                } else {
                    print("✅ Like toggle successful")
                }
            }
        }
    }
    
    private func loadCommentInfo() {
        guard let postId = post.id else { return }
        
        // Load comment count
        supabaseManager.fetchCommentCount(postId: postId) { count, error in
            DispatchQueue.main.async {
                if let error = error {
                    print("❌ Error loading comment count: \(error)")
                } else {
                    self.commentCount = count
                    print("✅ Comment count loaded: \(count)")
                }
            }
        }
        
        // Load recent comments
        supabaseManager.fetchCommentsForPost(postId: postId, limit: 3) { comments, error in
            DispatchQueue.main.async {
                if let error = error {
                    print("❌ Error loading comments: \(error)")
                } else if let comments = comments {
                    self.recentComments = comments
                    print("✅ Loaded \(comments.count) recent comments")
                }
            }
        }
    }
    
    private func sharePost() {
        // Create share content
        var shareText = "Check out this vision progress on TunnelVision!"
        
        if !visionAction.isEmpty && visionAction != "Loading..." {
            shareText = "Check out this vision: \"\(visionAction)\" on TunnelVision!"
        }
        
        var items: [Any] = [shareText]
        
        // Add the front image if available
        if let frontImage = frontImage {
            items.append(frontImage)
        }
        
        // Add app store link or website (you can customize this)
        if let appURL = URL(string: "https://apps.apple.com/app/tunnelvision") {
            items.append(appURL)
        }
        
        shareItems = items
        showingShareSheet = true
        
        print("🔗 Sharing post with vision: \(visionAction)")
    }
}

// MARK: - Comment Sheet
struct CommentSheet: View {
    let post: SupabaseManager.PostModel
    @Binding var comments: [SupabaseManager.CommentModel]
    @Binding var commentCount: Int
    @Binding var newCommentText: String
    @Binding var isAddingComment: Bool
    
    @State private var allComments: [SupabaseManager.CommentModel] = []
    @State private var isLoadingComments = true
    
    @EnvironmentObject private var supabaseManager: SupabaseManager
    @Environment(\.presentationMode) var presentationMode
    
    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                // Header
                HStack {
                    Button("Cancel") {
                        presentationMode.wrappedValue.dismiss()
                    }
                    .foregroundColor(.blue)
                    
                    Spacer()
                    
                    Text("Comments")
                        .font(.headline)
                        .fontWeight(.bold)
                    
                    Spacer()
                }
                .padding()
                .background(Color(.systemBackground))
                
                Divider()
                
                // Comments list
                if isLoadingComments {
                    Spacer()
                    ProgressView("Loading comments...")
                    Spacer()
                } else if allComments.isEmpty {
                    Spacer()
                    VStack(spacing: 16) {
                        Image(systemName: "message")
                            .font(.system(size: 48))
                            .foregroundColor(.gray)
                        Text("No comments yet")
                            .font(.title2)
                            .fontWeight(.medium)
                            .foregroundColor(.gray)
                        Text("Be the first to comment!")
                            .font(.body)
                            .foregroundColor(.gray)
                    }
                    Spacer()
                } else {
                    ScrollView {
                        LazyVStack(spacing: 16) {
                            ForEach(allComments, id: \.id) { comment in
                                CommentRow(comment: comment)
                            }
                        }
                        .padding()
                    }
                }
                
                Divider()
                
                // Comment input
                HStack(spacing: 12) {
                    // User profile image
                    AsyncImage(url: supabaseManager.userProfile?.profileImageUrl.flatMap(URL.init)) { image in
                        image
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                    } placeholder: {
                        Circle()
                            .fill(Color.blue)
                    }
                    .frame(width: 36, height: 36)
                    .clipShape(Circle())
                    
                    // Text field
                    TextField("Add a comment...", text: $newCommentText, axis: .vertical)
                        .textFieldStyle(RoundedBorderTextFieldStyle())
                        .lineLimit(1...4)
                        .disabled(isAddingComment)
                    
                    // Send button
                    Button(action: addComment) {
                        if isAddingComment {
                            ProgressView()
                                .scaleEffect(0.8)
                        } else {
                            Image(systemName: "arrow.up.circle.fill")
                                .font(.system(size: 28))
                                .foregroundColor(newCommentText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? .gray : .blue)
                        }
                    }
                    .disabled(newCommentText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isAddingComment)
                }
                .padding()
                .background(Color(.systemBackground))
            }
        }
        .onAppear {
            loadAllComments()
        }
    }
    
    private func loadAllComments() {
        guard let postId = post.id else { return }
        
        isLoadingComments = true
        supabaseManager.fetchCommentsForPost(postId: postId, limit: 100) { comments, error in
            DispatchQueue.main.async {
                self.isLoadingComments = false
                if let comments = comments {
                    self.allComments = comments
                }
            }
        }
    }
    
    private func addComment() {
        guard let postId = post.id else { return }
        
        let commentText = newCommentText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !commentText.isEmpty else { return }
        
        isAddingComment = true
        
        supabaseManager.addComment(postId: postId, commentText: commentText) { success, error in
            DispatchQueue.main.async {
                self.isAddingComment = false
                
                if success {
                    self.newCommentText = ""
                    self.loadAllComments() // Reload comments
                    
                    // Update parent view
                    self.commentCount += 1
                    
                    // Update recent comments in parent
                    self.supabaseManager.fetchCommentsForPost(postId: postId, limit: 3) { comments, _ in
                        DispatchQueue.main.async {
                            if let comments = comments {
                                self.comments = comments
                            }
                        }
                    }
                } else if let error = error {
                    print("❌ Failed to add comment: \(error)")
                }
            }
        }
    }
}

// MARK: - Comment Row
struct CommentRow: View {
    let comment: SupabaseManager.CommentModel
    
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            // Profile image
            AsyncImage(url: comment.profileImageUrl.flatMap(URL.init)) { image in
                image
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            } placeholder: {
                Circle()
                    .fill(Color.blue)
            }
            .frame(width: 40, height: 40)
            .clipShape(Circle())
            
            VStack(alignment: .leading, spacing: 4) {
                // Username and time
                HStack {
                    Text(comment.displayName ?? comment.username ?? "Unknown")
                        .font(.system(size: 15, weight: .semibold))
                    
                    Spacer()
                    
                    if let createdAt = comment.created_at {
                        Text(timeAgoString(from: createdAt))
                            .font(.system(size: 13))
                            .foregroundColor(.gray)
                    }
                }
                
                // Comment text
                Text(comment.comment_text)
                    .font(.system(size: 15))
                    .multilineTextAlignment(.leading)
            }
        }
    }
    
    private func timeAgoString(from date: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: date, relativeTo: Date())
    }
}

#Preview {
    let samplePost = SupabaseManager.PostModel(
        id: UUID(),
        user_id: UUID(),
        vision_id: UUID(),
        image_url_back: "https://example.com/back.jpg",
        image_url_front: "https://example.com/front.jpg",
        caption: "Making progress on my fitness journey! 💪",
        created_at: Date()
    )
    
    return RealPostCard(post: samplePost)
        .environmentObject(SupabaseManager.shared)
        .background(Color.black)
}

// MARK: - Share Sheet
struct ShareSheet: UIViewControllerRepresentable {
    let activityItems: [Any]
    
    func makeUIViewController(context: Context) -> UIActivityViewController {
        let controller = UIActivityViewController(
            activityItems: activityItems,
            applicationActivities: nil
        )
        
        // Customize the share sheet
        controller.excludedActivityTypes = [
            .addToReadingList,
            .assignToContact,
            .openInIBooks,
            .markupAsPDF
        ]
        
        return controller
    }
    
    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {
        // No updates needed
    }
}
