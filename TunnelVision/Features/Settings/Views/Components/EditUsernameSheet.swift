import SwiftUI

/// Sheet for editing username in Settings - styled like auth flow
struct EditUsernameSheet: View {
    @Binding var username: String
    let onSave: (String) -> Void
    let onCancel: () -> Void

    @Environment(\.appDependencies) private var dependencies
    
    @State private var draft: String = ""
    @State private var isLoading: Bool = false
    @State private var errorMessage: String?
    @FocusState private var isFocused: Bool
    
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
            TextField(
                "Your Username",
                text: $draft,
                prompt: Text("Your Username").foregroundStyle(Color.gray.opacity(0.6))
            )
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled(true)
            .foregroundStyle(.white)
            .padding()
            .frame(height: 56)
            .background(Color.white.opacity(0.05))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(Color.white.opacity(0.1), lineWidth: 1)
            }
            .focused($isFocused)
            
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
                        ProgressView()
                            .tint(.black)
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
        
        // Check availability first
        dependencies.profileManager.checkUsernameAvailability(trimmed) { isAvailable, error in
            DispatchQueue.main.async {
                if let error {
                    self.errorMessage = error
                    self.isLoading = false
                    return
                }
                
                if !isAvailable {
                    self.errorMessage = "Username already taken"
                    self.isLoading = false
                    return
                }
                
                // Update profile
                dependencies.profileManager.updateProfile(username: trimmed, displayName: trimmed) { success, errorMsg in
                    DispatchQueue.main.async {
                        self.isLoading = false
                        if success {
                            self.username = trimmed
                            self.onSave(trimmed)
                        } else {
                            self.errorMessage = errorMsg ?? "Failed to update username"
                        }
                    }
                }
            }
        }
    }
}

#Preview {
    let deps = AppDependencies()
    return EditUsernameSheet(
        username: .constant("pukhadavid"),
        onSave: { _ in },
        onCancel: {}
    )
    .withAppDependencies(deps)
}
