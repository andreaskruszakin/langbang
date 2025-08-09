import SwiftUI

struct VisionTrackerView: View {
    // Vision data passed from ProfileView
    let visionId: UUID
    let identity: String
    let action: String
    let schedule: String
    let streakDays: Int
    let reminderOn: Bool
    let reminderAt: String?
    
    // State for dismissing the sheet
    @Environment(\.presentationMode) var presentationMode
    @Environment(\.dismiss) var dismiss
    
    // Dismiss handler to exit the entire flow
    var dismissEntireFlow: () -> Void
    
    // Posts data from Supabase
    @State private var visionPosts: [SupabaseManager.PostModel] = []
    @State private var isLoadingPosts = false
    @State private var postsError: String?
    
    @EnvironmentObject private var supabaseManager: SupabaseManager
    
    // State for menu actions
    @State private var showingEditAlert = false
    @State private var showingDeleteAlert = false
    
    var body: some View {
        ZStack {
            // Background
            Color.black.ignoresSafeArea()
            
            VStack(spacing: 0) {
                // Drag indicator
                Capsule()
                    .fill(Color.white)
                    .frame(width: 36, height: 5)
                    .padding(.top, 20)
                    .padding(.bottom, 20)
                
                // Header
                HStack {
                    Text("\(streakDays) Day Streak")
                        .font(.system(size: 32, weight: .bold))
                        .foregroundColor(.white)
                    
                    Spacer()
                    
                    Button(action: {
                        // Only call dismissEntireFlow to exit the entire vision creation flow
                        dismissEntireFlow()
                    }) {
                        Image(systemName: "xmark")
                        .font(.title2)
                        .foregroundColor(.white)
                    }
                }
                .padding(.horizontal)
                .padding(.top, 20)
                .padding(.bottom, 16)
                
                // Divider
                Rectangle()
                    .frame(height: 1)
                    .foregroundColor(.gray.opacity(0.3))
                    .padding(.bottom, 24)
                
                // Scrollable content
                ScrollView {
                    VStack(spacing: 0) {
                        // Vision Statement
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 6) {
                                Text("I am")
                                    .font(.system(size: 28))
                                    .foregroundColor(Color.gray)
                                
                                Text(identity)
                                    .font(.system(size: 28, weight: .semibold))
                                    .foregroundColor(.white)
                            }
                            
                            HStack(spacing: 6) {
                                Text("so I")
                                    .font(.system(size: 28))
                                    .foregroundColor(Color.gray)
                                
                                Text(action)
                                    .font(.system(size: 28, weight: .semibold))
                                    .foregroundColor(.white)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal)
                        .padding(.bottom, 24)
                        
                        // Schedule
                        HStack {
                            Image(systemName: "clock")
                                .foregroundColor(.white)
                                .font(.body)
                            
                            Text(schedule)
                                .foregroundColor(.white)
                                .font(.body)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal)
                        .padding(.bottom, 24)
                        
                        // Start now button and ellipsis menu
                        HStack(spacing: 12) {
                            // Start now button
                            Button(action: {
                                // Action for starting
                            }) {
                                HStack {
                                    Image("logoBlack")
                                        .font(.title3)
                                    
                                    Text("Start now")
                                        .font(.system(size: 20, weight: .semibold))
                                }
                                .foregroundColor(.black)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 16)
                                .background(Color.white)
                                .cornerRadius(12)
                            }
                            
                            // Ellipsis menu button
                            Menu {
                                Button(action: {
                                    showingEditAlert = true
                                }) {
                                    Label("Edit", systemImage: "pencil")
                                }
                                
                                Button(action: {
                                    shareProgress()
                                }) {
                                    Label("Share", systemImage: "square.and.arrow.up")
                                }
                                
                                Button(action: {
                                    showingDeleteAlert = true
                                }) {
                                    Label("Delete", systemImage: "trash")
                                }
                            } label: {
                                Image(systemName: "ellipsis")
                                    .font(.title2)
                                    .foregroundColor(.white)
                                    .frame(width: 50, height: 50)
                                    .background(Color.gray.opacity(0.3))
                                    .cornerRadius(12)
                            }
                        }
                        .padding(.horizontal)
                        .padding(.bottom, 32)
                        
                        // Date picker using WeeklyCalendarView
                        WeeklyCalendarView()
                            .padding(.bottom, 32)
                        
                        // Progress section
                        HStack {
                            Text("Your Progress")
                                .font(.title3)
                                .fontWeight(.bold)
                                .foregroundColor(.white)
                            
                            Image(systemName: "chevron.right")
                                .foregroundColor(.white)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal)
                        .padding(.bottom, 8)
                        
                        // Posts display
                        if isLoadingPosts {
                            HStack {
                                ProgressView()
                                    .progressViewStyle(CircularProgressViewStyle(tint: .white))
                                    .scaleEffect(0.8)
                                
                                Text("Loading your progress...")
                                    .font(.body)
                                    .foregroundColor(.gray)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal)
                            .padding(.bottom, 20)
                        } else if let error = postsError {
                            Text("Failed to load progress: \(error)")
                                .font(.body)
                                .foregroundColor(.red.opacity(0.8))
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal)
                                .padding(.bottom, 20)
                        } else if visionPosts.isEmpty {
                            Text("No steps yet, start building your streak.")
                                .font(.body)
                                .foregroundColor(.gray)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal)
                                .padding(.bottom, 20)
                        } else {
                            VStack(spacing: 16) {
                                ForEach(visionPosts, id: \.id) { post in
                                    VisionProgressCard(post: post)
                                }
                            }
                            .padding(.horizontal, 16)
                            .padding(.bottom, 20)
                            
                            // Progress summary
                            Text("You've completed \(visionPosts.count) step\(visionPosts.count == 1 ? "" : "s") of this vision!")
                                .font(.body)
                                .foregroundColor(.gray)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal)
                                .padding(.bottom, 20)
                        }
                    }
                }
            }
        }
        .ignoresSafeArea(.all, edges: .bottom)
        .interactiveDismissDisabled(false)
        .gesture(
            DragGesture()
                .onEnded { gesture in
                    if gesture.translation.height > 100 {
                        dismissEntireFlow()
                    }
                }
        )
        .onAppear {
            fetchVisionPosts()
        }
        // Menu action alerts and sheets
        .alert("Edit Vision", isPresented: $showingEditAlert) {
            Button("Cancel", role: .cancel) { }
            Button("Edit") {
                // Navigate to edit vision
                // This would typically push to an edit view
            }
        } message: {
            Text("Edit your vision statement, schedule, or reminder settings.")
        }
        .alert("Delete Vision", isPresented: $showingDeleteAlert) {
            Button("Cancel", role: .cancel) { }
            Button("Delete", role: .destructive) {
                deleteVision()
            }
        } message: {
            Text("Are you sure you want to delete this vision? This action cannot be undone.")
        }
    }
    
    // Fetch posts for this specific vision
    private func fetchVisionPosts() {
        isLoadingPosts = true
        postsError = nil
        
        print(" VisionTrackerView: Fetching posts for vision: \(visionId)")
        
        supabaseManager.fetchVisionPosts(for: visionId) { [self] posts, error in
            DispatchQueue.main.async {
                self.isLoadingPosts = false
                
                if let posts = posts {
                    self.visionPosts = posts
                    print(" VisionTrackerView: Successfully loaded \(posts.count) posts for vision")
                } else if let error = error {
                    self.postsError = error
                    print(" VisionTrackerView: Error loading posts: \(error)")
                }
            }
        }
    }
    
    // Helper functions for menu actions
    private func shareProgress() {
        let shareText = "I'm building my streak! Day \(streakDays) of being \(identity) and \(action.replacingOccurrences(of: "ing", with: ""))ing. #TunnelVision"
        
        let activityViewController = UIActivityViewController(
            activityItems: [shareText],
            applicationActivities: nil
        )
        
        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
           let window = windowScene.windows.first {
            window.rootViewController?.present(activityViewController, animated: true)
        }
    }
    
    private func deleteVision() {
        // TODO: Implement vision deletion with Supabase
        print("Delete vision: \(visionId)")
        // For now, just dismiss the view
        dismissEntireFlow()
    }
}

// Vision progress card component - matches screenshot design
struct VisionProgressCard: View {
    let post: SupabaseManager.PostModel
    @State private var backImage: UIImage?
    @State private var frontImage: UIImage?
    @State private var isLoadingBack = false
    @State private var isLoadingFront = false
    
    var body: some View {
        ZStack(alignment: .topLeading) {
            // Main back camera image
            Group {
                if let backImage = backImage {
                    Image(uiImage: backImage)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: 180, height: 240)
                        .clipped()
                } else {
                    Rectangle()
                        .fill(Color.gray.opacity(0.8))
                        .frame(width: 180, height: 240)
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
            .cornerRadius(16)
            
            // Front camera overlay (top-left corner)
            ZStack {
                // Front camera image
                Group {
                    if let frontImage = frontImage {
                        Image(uiImage: frontImage)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(width: 60, height: 80)
                            .clipped()
                    } else {
                        Rectangle()
                            .fill(Color.gray.opacity(0.6))
                            .frame(width: 60, height: 80)
                            .overlay(
                                Group {
                                    if isLoadingFront {
                                        ProgressView()
                                            .progressViewStyle(CircularProgressViewStyle(tint: .white))
                                            .scaleEffect(0.5)
                                    } else {
                                        Image(systemName: "person.crop.circle")
                                            .font(.system(size: 16))
                                            .foregroundColor(.white.opacity(0.6))
                                    }
                                }
                            )
                    }
                }
                .cornerRadius(12)
                
                // White border around front camera
                Rectangle()
                    .stroke(Color.white, lineWidth: 3)
                    .frame(width: 60, height: 80)
                    .cornerRadius(12)
            }
            .offset(x: 12, y: 12) // Position in top-left with padding
            
            // Date caption overlay (bottom)
            VStack {
                Spacer()
                
                HStack {
                    Text(formatPostDate(post.created_at))
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(
                            Capsule()
                                .fill(Color.black.opacity(0.7))
                        )
                    
                    Spacer()
                }
                .padding(.bottom, 12)
                .padding(.leading, 12)
            }
        }
        .frame(width: 180, height: 240)
        .onAppear {
            loadImages()
        }
    }
    
    private func loadImages() {
        // Load back camera image
        if !post.image_url_back.isEmpty {
            isLoadingBack = true
            ImageCache.shared.downloadAndCache(url: post.image_url_back) { image in
                DispatchQueue.main.async {
                    self.backImage = image
                    self.isLoadingBack = false
                }
            }
        }
        
        // Load front camera image
        if !post.image_url_front.isEmpty {
            isLoadingFront = true
            ImageCache.shared.downloadAndCache(url: post.image_url_front) { image in
                DispatchQueue.main.async {
                    self.frontImage = image
                    self.isLoadingFront = false
                }
            }
        }
    }
    
    private func formatPostDate(_ date: Date?) -> String {
        guard let date = date else { return "Unknown" }
        
        let calendar = Calendar.current
        let now = Date()
        
        if calendar.isDateInToday(date) {
            // Show time for today's posts
            let formatter = DateFormatter()
            formatter.dateFormat = "HH:mm:ss"
            return formatter.string(from: date)
        } else if calendar.isDateInYesterday(date) {
            return "yesterday"
        } else {
            // Show date for older posts
            let formatter = DateFormatter()
            formatter.dateFormat = "d MMM yyyy"
            return formatter.string(from: date)
        }
    }
}

// Updated preview with vision ID
#Preview {
    VisionTrackerView(
        visionId: UUID(),
        identity: "a fitness enthusiast",
        action: "workout",
        schedule: "Weekdays at 3:27 PM",
        streakDays: 7,
        reminderOn: true,
        reminderAt: "18:00",
        dismissEntireFlow: {}
    )
    .environmentObject(SupabaseManager.shared)
}
