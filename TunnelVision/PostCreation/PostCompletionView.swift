import SwiftUI

struct PostCompletionView: View {
    // primaryImage is the main/back camera image; selfieImage is optional
    let primaryImage: UIImage
    let selfieImage: UIImage?
    var useFakePhotos: Bool = false
    @Environment(\.presentationMode) var presentationMode
    @StateObject private var postManager = PostDataManager.shared
    @EnvironmentObject private var supabaseManager: SupabaseManager
    @StateObject private var vm = PostCompletionViewModel()
    
    @State private var isSubmitting = false
    
    var body: some View {
        NavigationStack {
            VStack(spacing: 8) {
                PostCompletionImagePreview(primaryImage: primaryImage, selfieImage: selfieImage, useFakePhotos: useFakePhotos)

                HabitModeSelector(
                    items: vm.habitItems.map { .init(id: $0.visionId, title: $0.title) },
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

                Spacer(minLength: 0)
            }
            .background(Color.black.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.black, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button(action: { presentationMode.wrappedValue.dismiss() }) {
                        Image(systemName: "xmark")
                            .font(.system(size: 16, weight: .bold))
                            .frame(width: 34, height: 34)
                            .foregroundStyle(.white)
                    }
                    .accessibilityLabel("Close")
                }
                ToolbarItem(placement: .principal) {
                    Text("TUNNELVISION")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.white)
                }
            }
        }
        .onAppear { vm.loadHabits() }
        .safeAreaInset(edge: .bottom) {
            PostCompletionButton(title: "Send") { submitPost() }
                .allowsHitTesting(canSubmit)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
        }
    }
    
    private var canSubmit: Bool { !isSubmitting && vm.selectedVisionId != nil }
    
    private func submitPost() {
        guard let visionId = vm.selectedVisionId else { print("❌ No vision selected"); return }
        
        isSubmitting = true
        
        // Prepare images for upload (resize + compress) and create post
        supabaseManager.createPost(
            backImage: primaryImage,
            frontImage: selfieImage ?? primaryImage,
            visionId: visionId,
            caption: nil // No caption for now since we removed the caption input
        ) { success, error in
            Task { @MainActor in
                if success {
                    print("✅ Post created successfully!")
                    
                    // Also add to local PostDataManager for immediate UI updates
                    if let username = self.supabaseManager.userProfile?.username {
                        let title = self.vm.habitItems.first(where: { $0.visionId == visionId })?.title ?? "POST"
                        self.postManager.addPost(
                            username: username,
                            visionTitle: title,
                            mainPhoto: self.primaryImage,
                            selfiePhoto: self.selfieImage ?? self.primaryImage,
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
}

#Preview {
    // Preview using placeholders so layout can be visualized immediately
    PostCompletionView(primaryImage: UIImage(), selfieImage: nil, useFakePhotos: true)
        .environmentObject(SupabaseManager.shared)
        .preferredColorScheme(.dark)
}
