import SwiftUI
import PhotosUI

struct EditProfileView: View {
    @Environment(\.presentationMode) var presentationMode
    @ObservedObject private var supabaseManager = SupabaseManager.shared
    
    // Current profile data
    let initialUsername: String
    let initialDisplayName: String
    let initialProfileImageUrl: String?
    
    // Form state
    @State private var username: String
    @State private var displayName: String
    @State private var isLoading = false
    @State private var showError = false
    @State private var errorMessage = ""
    @State private var showSuccess = false
    
    // Photo picker state
    @State private var selectedItem: PhotosPickerItem? = nil
    @State private var selectedImage: UIImage? = nil
    @State private var isUploadingImage = false
    
    // Focus states
    @FocusState private var isUsernameFieldFocused: Bool
    @FocusState private var isDisplayNameFieldFocused: Bool
    
    // Initialize with current profile data
    init(username: String, displayName: String, profileImageUrl: String? = nil) {
        self.initialUsername = username
        self.initialDisplayName = displayName
        self.initialProfileImageUrl = profileImageUrl
        self._username = State(initialValue: username)
        self._displayName = State(initialValue: displayName)
    }
    
    var body: some View {
        ZStack {
            // Background
            Color.black.ignoresSafeArea()
            
            VStack(spacing: 0) {
                // Header
                HStack {
                    Button(action: {
                        presentationMode.wrappedValue.dismiss()
                    }) {
                        Image(systemName: "chevron.left")
                            .font(.title2)
                            .foregroundColor(.white)
                            .padding()
                    }
                    
                    Spacer()
                    
                    Text("Edit Profile")
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundColor(.white)
                    
                    Spacer()
                    
                    // Empty space to balance the header
                    Image(systemName: "chevron.left")
                        .font(.title2)
                        .foregroundColor(.clear)
                        .padding()
                }
                
                // Content
                ScrollView {
                    VStack(spacing: 32) {
                        // Profile Picture Section
                        VStack(spacing: 16) {
                            // Profile image
                            ZStack {
                                Circle()
                                    .fill(
                                        LinearGradient(
                                            gradient: Gradient(colors: [.orange.opacity(0.6), .blue.opacity(0.6)]),
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        )
                                    )
                                    .frame(width: 100, height: 100)
                                
                                if let selectedImage = selectedImage {
                                    // Show selected image
                                    Image(uiImage: selectedImage)
                                        .resizable()
                                        .aspectRatio(contentMode: .fill)
                                        .frame(width: 100, height: 100)
                                        .clipShape(Circle())
                                } else if let profileImageUrl = initialProfileImageUrl,
                                          let url = URL(string: profileImageUrl) {
                                    // Show current profile image
                                    AsyncImage(url: url) { image in
                                        image
                                            .resizable()
                                            .aspectRatio(contentMode: .fill)
                                            .frame(width: 100, height: 100)
                                            .clipShape(Circle())
                                    } placeholder: {
                                        Image(systemName: "person.fill")
                                            .resizable()
                                            .aspectRatio(contentMode: .fit)
                                            .frame(width: 40)
                                            .foregroundColor(.white)
                                    }
                                } else {
                                    // Default placeholder
                                    Image(systemName: "person.fill")
                                        .resizable()
                                        .aspectRatio(contentMode: .fit)
                                        .frame(width: 40)
                                        .foregroundColor(.white)
                                }
                                
                                // Upload loading indicator
                                if isUploadingImage {
                                    Circle()
                                        .fill(Color.black.opacity(0.5))
                                        .frame(width: 100, height: 100)
                                    
                                    ProgressView()
                                        .progressViewStyle(CircularProgressViewStyle(tint: .white))
                                }
                            }
                            
                            // Change photo button with PhotosPicker
                            PhotosPicker(
                                selection: $selectedItem,
                                matching: .images,
                                photoLibrary: .shared()
                            ) {
                                Text("Change Photo")
                                    .font(.system(size: 16, weight: .medium))
                                    .foregroundColor(.white.opacity(0.7))
                            }
                            .disabled(isUploadingImage)
                        }
                        
                        // Form Fields Section
                        VStack(spacing: 24) {
                            // Display Name Field
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Display Name")
                                    .font(.system(size: 16, weight: .medium))
                                    .foregroundColor(.white)
                                
                                TextField("Your display name", text: $displayName)
                                    .font(.system(size: 18))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 16)
                                    .background(Color(UIColor.systemGray6).opacity(0.2))
                                    .cornerRadius(12)
                                    .focused($isDisplayNameFieldFocused)
                            }
                            
                            // Username Field
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Username")
                                    .font(.system(size: 16, weight: .medium))
                                    .foregroundColor(.white)
                                
                                TextField("Your username", text: $username)
                                    .font(.system(size: 18))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 16)
                                    .background(Color(UIColor.systemGray6).opacity(0.2))
                                    .cornerRadius(12)
                                    .focused($isUsernameFieldFocused)
                                    .autocapitalization(.none)
                                    .disableAutocorrection(true)
                            }
                            
                            // Helper text
                            Text("Your username is how others can find and mention you. Choose something unique!")
                                .font(.system(size: 14))
                                .foregroundColor(.gray)
                                .multilineTextAlignment(.leading)
                        }
                        
                        // Save Button Section
                        VStack(spacing: 16) {
                            Button(action: {
                                saveChanges()
                            }) {
                                if isLoading {
                                    ProgressView()
                                        .progressViewStyle(CircularProgressViewStyle(tint: .black))
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 16)
                                        .background(Color.white.opacity(0.3))
                                        .cornerRadius(16)
                                } else {
                                    Text("Save Changes")
                                        .font(.headline)
                                        .fontWeight(.semibold)
                                        .foregroundColor(.black)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 16)
                                        .background(
                                            hasChanges ? Color.white : Color.gray.opacity(0.3)
                                        )
                                        .cornerRadius(16)
                                }
                            }
                            .disabled(!hasChanges || isLoading || !isFormValid)
                            
                            // Cancel button
                            Button(action: {
                                presentationMode.wrappedValue.dismiss()
                            }) {
                                Text("Cancel")
                                    .font(.system(size: 16, weight: .medium))
                                    .foregroundColor(.white.opacity(0.7))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                            }
                        }
                        
                        // Test Storage Button (temporary for debugging)
                        Button("🧪 Test Storage") {
                            testStorage()
                        }
                        .foregroundColor(.orange)
                        .padding(.top, 8)
                        
                        // Debug Profile Button (temporary for debugging)
                        Button("🔍 Debug Profile") {
                            debugProfile()
                        }
                        .foregroundColor(.blue)
                        .padding(.top, 4)
                        
                        // Manual Refresh Button (temporary for debugging)
                        Button("🔄 Refresh Profile") {
                            refreshProfile()
                        }
                        .foregroundColor(.green)
                        .padding(.top, 4)
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 32)
                }
            }
        }
        .alert("Error", isPresented: $showError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage)
        }
        .alert("Profile Updated", isPresented: $showSuccess) {
            Button("OK") {
                presentationMode.wrappedValue.dismiss()
            }
        } message: {
            Text("Your profile has been updated successfully!")
        }
        .onTapGesture {
            hideKeyboard()
        }
        .onChange(of: selectedItem) { _, item in
            Task {
                if let data = try? await item?.loadTransferable(type: Data.self),
                   let uiImage = UIImage(data: data) {
                    selectedImage = uiImage
                }
            }
        }
    }
    
    // MARK: - Computed Properties
    
    private var hasChanges: Bool {
        let usernameChanged = username.trimmingCharacters(in: .whitespacesAndNewlines) != initialUsername
        let displayNameChanged = displayName.trimmingCharacters(in: .whitespacesAndNewlines) != initialDisplayName
        let imageChanged = selectedImage != nil
        
        return usernameChanged || displayNameChanged || imageChanged
    }
    
    private var isFormValid: Bool {
        !username.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !displayName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    
    // MARK: - Methods
    
    private func saveChanges() {
        guard hasChanges else { return }
        
        isLoading = true
        hideKeyboard()
        
        // First, handle image upload if there's a new image
        if let newImage = selectedImage {
            isUploadingImage = true
            supabaseManager.uploadProfileImage(newImage) { [self] success, message in
                DispatchQueue.main.async {
                    self.isUploadingImage = false
                    
                    if success {
                        // Image upload successful, now update text fields if changed
                        if self.username.trimmingCharacters(in: .whitespacesAndNewlines) != self.initialUsername ||
                           self.displayName.trimmingCharacters(in: .whitespacesAndNewlines) != self.initialDisplayName {
                            self.updateTextFields()
                        } else {
                            // Only image was changed, show success and refresh profile
                            print("✅ EditProfileView: Image upload successful, refreshing profile")
                            self.isLoading = false
                            
                            // Force multiple refresh attempts to ensure UI updates
                            self.supabaseManager.fetchUserProfile()
                            
                            // Clear URL cache to force image reload
                            URLCache.shared.removeAllCachedResponses()
                            
                            // Add a delay and refresh again
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                                print("🔄 EditProfileView: Second profile refresh attempt")
                                self.supabaseManager.fetchUserProfile()
                                self.showSuccess = true
                            }
                        }
                    } else {
                        self.isLoading = false
                        self.errorMessage = message ?? "Failed to upload image"
                        self.showError = true
                    }
                }
            }
        } else {
            // No image upload needed, just update text fields
            updateTextFields()
        }
    }
    
    private func updateTextFields() {
        let trimmedUsername = username.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedDisplayName = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        
        supabaseManager.updateProfile(username: trimmedUsername, displayName: trimmedDisplayName) { [self] success, message in
            DispatchQueue.main.async {
                self.isLoading = false
                
                if success {
                    self.showSuccess = true
                    self.refreshProfileAndDismiss()
                } else {
                    self.errorMessage = message ?? "Failed to update profile"
                    self.showError = true
                }
            }
        }
    }
    
    private func refreshProfileAndDismiss() {
        // Refresh the user profile to ensure UI reflects latest changes
        print("🔄 EditProfileView: Refreshing profile after successful update")
        supabaseManager.fetchUserProfile()
        
        // Add a small delay to allow profile refresh to complete
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            print("✅ EditProfileView: Dismissing after profile refresh")
            self.presentationMode.wrappedValue.dismiss()
        }
    }
    
    private func hideKeyboard() {
        isUsernameFieldFocused = false
        isDisplayNameFieldFocused = false
        
        #if canImport(UIKit)
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        #endif
    }
    
    private func testStorage() {
        print("🧪 EditProfileView: Starting storage test")
        isLoading = true
        
        supabaseManager.testStorageUpload { success, message in
            isLoading = false
            
            if success {
                errorMessage = "✅ Storage test successful! \(message ?? "")"
                showSuccess = true
            } else {
                errorMessage = "❌ Storage test failed: \(message ?? "Unknown error")"
                showError = true
            }
        }
    }
    
    private func debugProfile() {
        print("🔍 EditProfileView: Debug Profile Info")
        print("🔍 Current user: \(String(describing: supabaseManager.currentUser?.id))")
        
        if let profile = supabaseManager.userProfile {
            print("🔍 Profile ID: \(profile.id)")
            print("🔍 Profile username: \(profile.username)")
            print("🔍 Profile displayName: \(profile.displayName)")
            print("🔍 Profile imageUrl: \(profile.profileImageUrl ?? "nil")")
            print("🔍 Profile createdAt: \(profile.createdAt)")
            
            // Show in alert for easy viewing
            errorMessage = """
            Profile Debug Info:
            ID: \(profile.id)
            Username: \(profile.username)
            Display Name: \(profile.displayName)
            Image URL: \(profile.profileImageUrl ?? "nil")
            """
        } else {
            print("🔍 No profile found!")
            errorMessage = "No profile found in SupabaseManager!"
        }
        
        showError = true
    }
    
    private func refreshProfile() {
        // Implement the logic to refresh the profile
        print("🔄 EditProfileView: Refreshing profile")
        supabaseManager.fetchUserProfile()
    }
}

// MARK: - Preview
struct EditProfileView_Previews: PreviewProvider {
    static var previews: some View {
        EditProfileView(
            username: "davidpukha", 
            displayName: "David Pukha",
            profileImageUrl: nil
        )
    }
} 