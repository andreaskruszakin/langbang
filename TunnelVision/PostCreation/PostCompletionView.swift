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
    
    var body: some View {
        NavigationStack {
            VStack(spacing: 8) {
                PostCompletionImagePreview(primaryImage: primaryImage, selfieImage: selfieImage, useFakePhotos: useFakePhotos)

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
                }
                ToolbarItem(placement: .principal) {
                    Text("TUNNELVISION")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.white)
                }
            }
        }
        .onAppear { vm.onAppear() }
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
    
    private var canSubmit: Bool { !isSubmitting && vm.selectedVisionId != nil }
    
    private func submitPost() {
        guard let habitId = vm.selectedVisionId else {
            print("❌ No habit selected")
            return
        }
        guard let item = vm.habitItems.first(where: { $0.id == habitId }) else {
            print("❌ Selected habit not found in items")
            return
        }
        
        Task {
            await MainActor.run { isSubmitting = true }
            defer { Task { @MainActor in isSubmitting = false } }
            
            do {
                try await supabaseManager.createPost(
                    backImage: primaryImage,
                    frontImage: selfieImage,
                    habitId: habitId,
                    visionGroupId: item.visionGroupId
                )
                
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
                    dismiss()
                }
                
                if let onPostSubmitted {
                    await onPostSubmitted()
                }
            } catch {
                await MainActor.run {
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
