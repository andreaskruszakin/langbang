import SwiftUI

struct PostCompletionView: View {
    let backImage: UIImage
    let frontImage: UIImage
    @Environment(\.presentationMode) var presentationMode
    @StateObject private var postManager = PostDataManager.shared
    
    @State private var isSubmitting = false
    @State private var showVisionSelectionSheet = false
    @State private var selectedVision: Vision?
    @State private var userVisions: [Vision] = []
    @State private var isLoadingVisions = false
    @EnvironmentObject private var supabaseManager: SupabaseManager
    
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            
            VStack(spacing: 0) {
                // Top navigation
                HStack {
                    Button("Cancel") {
                        presentationMode.wrappedValue.dismiss()
                    }
                    .foregroundColor(.white)
                    
                    Spacer()
                    
                    Text("New Post")
                        .font(.headline)
                        .fontWeight(.bold)
                        .foregroundColor(.white)
                    
                    Spacer()
                }
                .padding(.horizontal, 20)
                .padding(.top, 10)
                
                ScrollView {
                    VStack(spacing: 24) {
                        // BeReal-style Image Preview - Large and Dominant
                        ZStack(alignment: .topLeading) {
                            // Back camera image (main) - Large and properly constrained
                            Image(uiImage: backImage)
                                .resizable()
                                .aspectRatio(3/4, contentMode: .fit)
                                .frame(maxWidth: .infinity)
                                .frame(maxHeight: 400)
                                .clipShape(RoundedRectangle(cornerRadius: 16))
                                .clipped()
                            
                            // Front camera image (selfie) overlay
                            Image(uiImage: frontImage)
                                .resizable()
                                .aspectRatio(contentMode: .fill)
                                .frame(width: 80, height: 106)
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12)
                                        .stroke(Color.white, lineWidth: 3)
                                )
                                .padding(.top, 16)
                                .padding(.leading, 16)
                        }
                        .padding(.horizontal, 20)
                        
                        // Vision Selection - Updated to match reference UI
                        VStack(spacing: 16) {
                            // Select a vision row
                            Button(action: {
                                if !userVisions.isEmpty {
                                    showVisionSelectionSheet = true
                                } else if !isLoadingVisions {
                                    // If not loading and no visions, try to reload
                                    loadUserVisions()
                                }
                            }) {
                                HStack(spacing: 12) {
                                    // Target icon
                                    Image(systemName: "target")
                                        .font(.system(size: 20, weight: .medium))
                                        .foregroundColor(.white)
                                    
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("Select a vision")
                                            .font(.system(size: 16, weight: .medium))
                                            .foregroundColor(.white)
                                        
                                        Text(isLoadingVisions ? "Loading visions..." : 
                                             userVisions.isEmpty ? "No visions found" :
                                             selectedVision != nil ? "Vision selected" : "shoot content")
                                            .font(.system(size: 14))
                                            .foregroundColor(.gray)
                                    }
                                    
                                    Spacer()
                                    
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 14))
                                        .foregroundColor(.gray)
                                }
                                .padding(.vertical, 12)
                                .padding(.horizontal, 16)
                                .background(Color.gray.opacity(0.1))
                                .cornerRadius(12)
                            }
                            .buttonStyle(PlainButtonStyle())
                        }
                        .padding(.horizontal, 20)
                        
                        if isSubmitting {
                            HStack {
                                ProgressView()
                                Text("Uploading post...")
                                    .foregroundColor(.white)
                            }
                            .padding()
                        }
                    }
                }
                
                // Push everything up and keep button at bottom
                Spacer()
                
                // Send Button - Fixed at bottom
                Button(action: {
                    submitPost()
                }) {
                    Text("Send")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(.black)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(Color.white)
                        .cornerRadius(15)
                }
                .disabled(!canSubmit)
                .opacity(canSubmit ? 1.0 : 0.6)
                .padding(.horizontal, 20)
                .padding(.bottom, 34) // Space for home indicator
            }
        }
        .navigationBarHidden(true)
        .onAppear {
            loadUserVisions()
        }
        .sheet(isPresented: $showVisionSelectionSheet) {
            let _ = print("🔍 Sheet presentation: userVisions has \(userVisions.count) visions")
            VisionSelectionSheet(
                visions: userVisions,
                selectedVision: selectedVision,
                onVisionSelected: { vision in
                    print("🔍 Vision selected: \(vision.identity) to \(vision.action)")
                    selectedVision = vision
                    showVisionSelectionSheet = false
                }
            )
        }
    }
    
    private var canSubmit: Bool {
        !isSubmitting && selectedVision != nil
    }
    
    private func submitPost() {
        guard let selectedVision = selectedVision,
              let visionId = selectedVision.visionId else {
            // Show error or prompt user to select a vision
            print("❌ No vision selected")
            return
        }
        
        isSubmitting = true
        
        // Create post using SupabaseManager
        supabaseManager.createPost(
            backImage: backImage,
            frontImage: frontImage,
            visionId: visionId,
            caption: nil // No caption for now since we removed the caption input
        ) { success, error in
            DispatchQueue.main.async {
                if success {
                    print("✅ Post created successfully!")
                    
                    // Also add to local PostDataManager for immediate UI updates
                    if let username = self.supabaseManager.userProfile?.username {
                        self.postManager.addPost(
                            username: username,
                            visionTitle: "\(selectedVision.identity) to \(selectedVision.action)",
                            mainPhoto: self.backImage,
                            selfiePhoto: self.frontImage,
                            profileImage: nil // Can be added later if needed
                        )
                    }
                    
                    self.isSubmitting = false
                    self.presentationMode.wrappedValue.dismiss()
                } else {
                    print("❌ Failed to create post: \(error ?? "Unknown error")")
                    self.isSubmitting = false
                    // Could show an error alert here
                }
            }
        }
    }
    
    private func loadUserVisions() {
        print("🔍 PostCompletionView: Starting to load user visions...")
        isLoadingVisions = true
        
        Task {
            do {
                print("🔍 PostCompletionView: Calling VisionManager.fetchUserVisions()...")
                let visionModels = try await VisionManager.fetchUserVisions()
                print("🔍 PostCompletionView: Fetched \(visionModels.count) vision models from VisionManager")
                
                // Convert to Vision objects and fetch photos in parallel
                await withTaskGroup(of: Vision.self) { group in
                    for visionModel in visionModels {
                        group.addTask {
                            let vision = Vision(from: visionModel)
                            print("🔍 PostCompletionView: Converting vision: \(vision.identity) to \(vision.action)")
                            
                            // Try to get recent photo
                            if let visionId = visionModel.id {
                                return await withCheckedContinuation { continuation in
                                    SupabaseManager.shared.fetchMostRecentPost(for: visionId) { post, _ in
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
                        print("🔍 PostCompletionView: Setting userVisions to \(fetchedVisions.count) visions")
                        self.userVisions = fetchedVisions.sorted { $0.action < $1.action }
                        self.isLoadingVisions = false
                        print("✅ PostCompletionView: Successfully loaded \(self.userVisions.count) visions")
                    }
                }
                
            } catch {
                await MainActor.run {
                    self.isLoadingVisions = false
                    print("❌ PostCompletionView: Failed to load visions: \(error.localizedDescription)")
                    print("❌ PostCompletionView: Error details: \(error)")
                }
            }
        }
    }
}

struct VisionSelectionSheet: View {
    let visions: [Vision]
    let selectedVision: Vision?
    let onVisionSelected: (Vision) -> Void
    
    @Environment(\.presentationMode) var presentationMode
    @State private var visionImages: [UUID: UIImage] = [:]
    @EnvironmentObject private var supabaseManager: SupabaseManager
    
    // Grid layout configuration
    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]
    
    var body: some View {
        let _ = print("🔍 VisionSelectionSheet: Displaying sheet with \(visions.count) visions")
        
        NavigationView {
            ZStack {
                Color.black.ignoresSafeArea()
                
                VStack(spacing: 0) {
                    // Drag indicator
                    RoundedRectangle(cornerRadius: 2.5)
                        .fill(Color.gray)
                        .frame(width: 36, height: 5)
                        .padding(.top, 8)
                        .padding(.bottom, 16)
                    
                    // Header
                    HStack {
                        Spacer()
                        
                        Text("Select a vision")
                            .font(.headline)
                            .fontWeight(.bold)
                            .foregroundColor(.white)
                        
                        Spacer()
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 24)
                    
                    // Vision grid
                    if visions.isEmpty {
                        Spacer()
                        
                        VStack(spacing: 12) {
                            Image(systemName: "target")
                                .font(.system(size: 48))
                                .foregroundColor(.gray)
                            
                            Text("No visions yet")
                                .font(.title2)
                                .fontWeight(.medium)
                                .foregroundColor(.white)
                            
                            Text("Create your first vision to get started")
                                .font(.body)
                                .foregroundColor(.gray)
                                .multilineTextAlignment(.center)
                        }
                        
                        Spacer()
                    } else {
                        ScrollView {
                            LazyVGrid(columns: columns, spacing: 16) {
                                ForEach(visions, id: \.id) { vision in
                                    VisionGridCard(
                                        vision: vision,
                                        isSelected: selectedVision?.id == vision.id,
                                        previewImage: visionImages[vision.id]
                                    ) {
                                        print("🔍 Vision selected: \(vision.identity) to \(vision.action)")
                                        onVisionSelected(vision)
                                    }
                                }
                            }
                            .padding(.horizontal, 20)
                            .padding(.bottom, 32)
                        }
                    }
                }
            }
        }
        .navigationBarHidden(true)
        .onAppear {
            loadVisionImages()
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.hidden) // We have our own
    }
    
    private func loadVisionImages() {
        Task {
            for vision in visions {
                guard let visionId = vision.visionId else { continue }
                
                DispatchQueue.main.async {
                    SupabaseManager.shared.fetchMostRecentPost(for: visionId) { post, _ in
                        if let imageUrl = post?.image_url_back,
                           let url = URL(string: imageUrl) {
                            
                            URLSession.shared.dataTask(with: url) { data, _, _ in
                                if let data = data, let image = UIImage(data: data) {
                                    DispatchQueue.main.async {
                                        self.visionImages[vision.id] = image
                                    }
                                }
                            }.resume()
                        }
                    }
                }
            }
        }
    }
}

struct VisionGridCard: View {
    let vision: Vision
    let isSelected: Bool
    let previewImage: UIImage?
    let onTap: () -> Void
    
    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 12) {
                // Vision preview image
                ZStack {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Color.gray.opacity(0.3))
                        .frame(height: 140)
                    
                    if let previewImage = previewImage {
                        Image(uiImage: previewImage)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(height: 140)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                    } else if let photoUrl = vision.recentPhotoUrl, !photoUrl.isEmpty {
                        AsyncImage(url: URL(string: photoUrl)) { image in
                            image
                                .resizable()
                                .aspectRatio(contentMode: .fill)
                        } placeholder: {
                            ProgressView()
                                .tint(.white)
                        }
                        .frame(height: 140)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    } else {
                        VStack(spacing: 8) {
                            Image(systemName: "target")
                                .font(.system(size: 24))
                                .foregroundColor(.white.opacity(0.6))
                            
                            Text("No photo yet")
                                .font(.caption)
                                .foregroundColor(.white.opacity(0.6))
                        }
                    }
                    
                    // Selection indicator
                    if isSelected {
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Color.blue, lineWidth: 3)
                        
                        VStack {
                            HStack {
                                Spacer()
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 24))
                                    .foregroundColor(.blue)
                                    .background(Color.black.clipShape(Circle()))
                            }
                            Spacer()
                        }
                        .padding(8)
                    }
                }
                
                // Vision label
                VStack(spacing: 4) {
                    Text(vision.identity.uppercased())
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.white)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                }
            }
        }
        .buttonStyle(PlainButtonStyle())
    }
}

#Preview {
    PostCompletionView(
        backImage: UIImage(systemName: "photo")!,
        frontImage: UIImage(systemName: "person.crop.square")!
    )
} 