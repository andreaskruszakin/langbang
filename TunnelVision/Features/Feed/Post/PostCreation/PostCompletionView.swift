import SwiftUI

struct PostCompletionView: View {
    // primaryImage is the main/back camera image; selfieImage is optional
    let primaryImage: UIImage
    let selfieImage: UIImage?
    var useFakePhotos: Bool = false
    var onPostSubmitted: (() async -> Void)? = nil
    @Environment(\.dismiss) private var dismiss
    @StateObject private var postManager = PostDataManager.shared
    @EnvironmentObject private var supabaseManager: SupabaseManager
    @StateObject private var vm = PostCompletionViewModel()
    
    @State private var isSubmitting = false
    @State private var submitError: String?
    @State private var showSuccessAnimation = false
    
    // Pre-compress images on init for faster submission
    @State private var preparedBackData: Data?
    @State private var preparedFrontData: Data?
    
    var body: some View {
        NavigationStack {
            VStack(spacing: 8) {
                PostCompletionImagePreview(primaryImage: primaryImage, selfieImage: selfieImage, useFakePhotos: useFakePhotos)

                if vm.isLoading && vm.habitItems.isEmpty {
                    // Show loading indicator only if no cached items
                    ProgressView()
                        .frame(height: 50)
                        .padding(.vertical, 6)
                } else {
                    HabitModeSelector(
                        items: vm.habitItems.map { .init(id: $0.id, title: $0.title) },
                        selectedId: vm.selectedVisionId,
                        onSelect: { vm.selectVision($0) },
                        onBeginDrag: { vm.beginDrag() },
                        onUpdateDrag: { vm.updateDrag($0) },
                        onEndDrag: { vm.endDrag(predicted: $0) },
                        isExpanded: vm.isExpanded
                    )
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                    .padding(.horizontal)
                }

                Spacer(minLength: 0)
            }
            .background(Color.black.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.black, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button(action: { dismiss() }) {
                        Image(systemName: "xmark")
                            .font(.system(size: 16, weight: .bold))
                            .frame(width: 34, height: 34)
                            .foregroundStyle(.white)
                    }
                    .accessibilityLabel("Close")
                    .disabled(isSubmitting)
                }
                ToolbarItem(placement: .principal) {
                    Text("TUNNELVISION")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.white)
                }
            }
        }
        .onAppear {
            vm.onAppear()
            prepareImagesForUpload()
        }
        .onDisappear { vm.onDisappear() }
        .safeAreaInset(edge: .bottom) {
            PostCompletionButton(title: isSubmitting ? "Sending…" : "Send") { submitPost() }
                .allowsHitTesting(canSubmit)
                .opacity(canSubmit ? 1 : 0.6)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
        }
        .alert("Upload failed", isPresented: errorAlertBinding) {
            Button("OK", role: .cancel) { submitError = nil }
        } message: {
            Text(submitError ?? "Unknown error")
        }
    }
    
    private var canSubmit: Bool { !isSubmitting && vm.selectedVisionId != nil && !vm.habitItems.isEmpty }
    
    /// Pre-compress images in background so they're ready when user taps Send
    private func prepareImagesForUpload() {
        Task.detached(priority: .userInitiated) {
            let backData = ImageCompression.prepareImageForUpload(primaryImage)
            let frontData = selfieImage.flatMap { ImageCompression.prepareImageForUpload($0) }
            
            await MainActor.run {
                self.preparedBackData = backData
                self.preparedFrontData = frontData
            }
            
            #if DEBUG
            print("✅ [PostCompletionView] Images pre-compressed: back=\(backData?.count ?? 0) bytes, front=\(frontData?.count ?? 0) bytes")
            #endif
        }
    }
    
    private func submitPost() {
        guard let habitId = vm.selectedVisionId else {
            print("❌ No habit selected")
            return
        }
        guard let item = vm.habitItems.first(where: { $0.id == habitId }) else {
            print("❌ Selected habit not found in items")
            return
        }
        
        // Haptic feedback immediately
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        
        Task {
            await MainActor.run { isSubmitting = true }
            
            do {
                // Use pre-compressed data if available, otherwise compress now
                let backData = preparedBackData ?? ImageCompression.prepareImageForUpload(primaryImage)
                let frontData = preparedFrontData ?? selfieImage.flatMap { ImageCompression.prepareImageForUpload($0) }
                
                guard let backData else {
                    throw NSError(domain: "PostCompletion", code: -1, userInfo: [NSLocalizedDescriptionKey: "Unable to process image"])
                }
                
                // Use optimized createPost that takes pre-compressed data / Removed for now
                // try await supabaseManager.createPostOptimized(
                //     backImageData: backData,
                //     frontImageData: frontData,
                //     habitId: habitId,
                //     visionGroupId: item.visionGroupId
                // )
                
                // Success - dismiss immediately for snappy feel
                await MainActor.run {
                    if let username = supabaseManager.userProfile?.username {
                        let title = vm.habitItems.first(where: { $0.id == habitId })?.title ?? "POST"
                        postManager.addPost(
                            username: username,
                            visionTitle: title,
                            mainPhoto: primaryImage,
                            selfiePhoto: selfieImage,
                            profileImage: nil
                        )
                    }
                    isSubmitting = false
                    dismiss()
                }
                
                // Fire callback in background after dismiss
                if let onPostSubmitted {
                    await onPostSubmitted()
                }
            } catch {
                await MainActor.run {
                    isSubmitting = false
                    submitError = error.localizedDescription
                }
            }
        }
    }
    
    private var errorAlertBinding: Binding<Bool> {
        Binding(
            get: { submitError != nil },
            set: { newValue in
                if !newValue { submitError = nil }
            }
        )
    }
}

#Preview {
    // Preview using placeholders so layout can be visualized immediately
    PostCompletionView(primaryImage: UIImage(), selfieImage: nil, useFakePhotos: true)
        .environmentObject(SupabaseManager.shared)
        .preferredColorScheme(.dark)
}
