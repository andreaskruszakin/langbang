import SwiftUI

/// Sheet for editing username in Settings - styled like auth flow
struct EditUsernameSheet: View {
    @Binding var username: String
    let onSave: (String) -> Void
    let onCancel: () -> Void

    let factory: PresentationDependencyFactory

    init(
        username: Binding<String>,
        factory: PresentationDependencyFactory,
        onSave: @escaping (String) -> Void,
        onCancel: @escaping () -> Void
    ) {
        self._username = username
        self.factory = factory
        self.onSave = onSave
        self.onCancel = onCancel
    }
    
    @State private var draft: String = ""
    @State private var isLoading: Bool = false
    @State private var errorMessage: String?
    @SwiftUI.FocusState private var isFocused: Bool
    
    private var isValid: Bool {
        let trimmed = draft.trimmed
        return trimmed.count >= 3 && trimmed.count <= 30
    }
    
    private var hasChanges: Bool {
        draft.trimmed != username
    }
    
    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()
                
                ScrollView {
                    VStack(spacing: 40) {
                        headerSection
                        formSection
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, 40)
                }
            }
            .safeAreaInset(edge: .bottom) {
                saveButton
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        onCancel()
                    }
                    .foregroundStyle(.white)
                }
            }
        }
        .onAppear {
            draft = username
            isFocused = true
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .preferredColorScheme(.dark)
    }
    
    // MARK: - Header
    
    private var headerSection: some View {
        VStack(spacing: 12) {
            Text("Edit Username")
                .font(.system(size: 28, weight: .bold))
                .foregroundStyle(.white)
            
            Text("Choose a unique username for the community.")
                .font(.system(size: 16))
                .foregroundStyle(.gray)
                .multilineTextAlignment(.center)
        }
    }
    
    // MARK: - Form
    
    private var formSection: some View {
        VStack(spacing: 16) {
            // Username text field styled like auth
            StyledTextField(
                placeholder: "Your Username",
                text: $draft,
                isFocused: $isFocused
            )
            
            // Character count hint
            HStack {
                Text("\(draft.count)/30 characters")
                    .font(.caption)
                    .foregroundStyle(draft.count > 30 ? .red : .gray)
                Spacer()
                if draft.count < 3 && !draft.isEmpty {
                    Text("Minimum 3 characters")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
            }
            
            if let error = errorMessage {
                Text(error)
                    .font(.footnote)
                    .foregroundStyle(.red)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
    
    // MARK: - Save Button
    
    private var saveButton: some View {
        VStack(spacing: 0) {
            Button {
                save()
            } label: {
                Group {
                    if isLoading {
                        InlineLoadingView(tint: .black)
                    } else {
                        Text("Save")
                            .font(.system(size: 17, weight: .semibold))
                    }
                }
                .frame(maxWidth: .infinity)
                .frame(height: 56)
                .background(isValid && hasChanges ? Color.white : Color.white.opacity(0.3))
                .foregroundStyle(isValid && hasChanges ? .black : .gray)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .disabled(!isValid || !hasChanges || isLoading)
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 8)
        .background(Color.black)
    }
    
    // MARK: - Actions
    
    private func save() {
        let trimmed = draft.trimmed
        guard isValid, hasChanges else { return }
        
        isLoading = true
        errorMessage = nil
        
        Task {
            do {
                // Check availability first
                let isAvailable = try await factory.profile.profileManagerService.checkUsernameAvailability(trimmed)
                
                if !isAvailable {
                    self.errorMessage = "Username already taken"
                    self.isLoading = false
                    return
                }
                
                // Update profile
                try await factory.profile.profileManagerService.updateProfile(username: trimmed, displayName: trimmed)
                
                self.username = trimmed
                self.isLoading = false
                self.onSave(trimmed)
            } catch {
                self.errorMessage = error.localizedDescription
                self.isLoading = false
            }
        }
    }
}

#Preview {
    let factory = MockAppContainer()
    EditUsernameSheet(
        username: .constant("johndoe"),
        factory: factory,
        onSave: { _ in },
        onCancel: {}
    )
}
