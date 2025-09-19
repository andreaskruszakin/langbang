import SwiftUI
import PhotosUI
import UserNotifications

// MARK: - Reusable Components

/// Reusable row component for settings
struct SettingsRowView: View {
    let iconName: String
    let title: String
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            HStack {
                // Icon on the left
                Image(systemName: iconName)
                    .font(.system(size: 22))
                    .foregroundColor(.white)
                    .frame(width: 36)
                
                // Title
                Text(title)
                    .font(.system(size: 18))
                    .foregroundColor(.white)
                
                Spacer()
                
                // Chevron on the right
                Image(systemName: "chevron.right")
                    .foregroundColor(.gray)
            }
            .padding(.vertical, 16)
            .padding(.horizontal, 20)
        }
        .background(Color(red: 0.1549, green: 0.14864, blue: 0.16295))
    }
}

/// User profile section component
struct UserInfoView: View {
    let username: String
    let displayName: String
    let profileImageUrl: String?
    let imageRefreshId: UUID
    let onTap: () -> Void
    
    private var debuggedAsyncImage: some View {
        Group {
            if let profileImageUrl = profileImageUrl,
               let url = URL(string: profileImageUrl) {
                let cacheBustingUrlString = "\(profileImageUrl)?v=\(imageRefreshId.uuidString)"
                let cacheBustingUrl = URL(string: cacheBustingUrlString)
                
                let _ = print("🖼️ AsyncImage DEBUG:")
                let _ = print("🖼️ Original URL: \(profileImageUrl)")
                let _ = print("🖼️ Cache-busting URL string: \(cacheBustingUrlString)")
                let _ = print("🖼️ Cache-busting URL: \(String(describing: cacheBustingUrl))")
                let _ = print("🖼️ imageRefreshId: \(imageRefreshId)")
                
                AsyncImage(url: cacheBustingUrl ?? url) { phase in
                    switch phase {
                    case .success(let image):
                        let _ = print("✅ AsyncImage SUCCESS: Image loaded successfully")
                        image
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(width: 70, height: 70)
                            .clipShape(Circle())
                    case .failure(let error):
                        let _ = print("❌ AsyncImage FAILURE: \(error.localizedDescription)")
                        let _ = print("❌ AsyncImage ERROR DETAILS: \(error)")
                        let _ = print("❌ Failed URL: \(cacheBustingUrl?.absoluteString ?? url.absoluteString)")
                        // Show error state with default icon
                        Image(systemName: "person.fill")
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: 30)
                            .foregroundColor(.white.opacity(0.7))
                    case .empty:
                        let _ = print("⏳ AsyncImage EMPTY: Loading...")
                        // Loading placeholder
                        ProgressView()
                            .progressViewStyle(CircularProgressViewStyle(tint: .white))
                            .frame(width: 70, height: 70)
                    @unknown default:
                        let _ = print("🤔 AsyncImage UNKNOWN state")
                        // Fallback
                        Image(systemName: "person.fill")
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: 30)
                            .foregroundColor(.white.opacity(0.7))
                    }
                }
                .id(imageRefreshId) // Force view refresh when ID changes
                .onAppear {
                    print("🖼️ AsyncImage appeared with URL: \(cacheBustingUrl?.absoluteString ?? url.absoluteString)")
                }
            } else {
                let _ = print("🖼️ No profile image URL - showing default icon")
                // Default user silhouette
                Image(systemName: "person.fill")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 30)
                    .foregroundColor(.white)
            }
        }
    }
    
    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 20) {
                // Profile image
                ZStack {
                    // Background gradient - this will be hidden when image loads
                    Circle()
                        .fill(
                            LinearGradient(
                                gradient: Gradient(colors: [.orange.opacity(0.6), .blue.opacity(0.6)]),
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 70, height: 70)
                    
                    // Profile image overlay - this should cover the gradient completely
                    debuggedAsyncImage
                        .frame(width: 70, height: 70) // Ensure it matches the gradient size exactly
                        .clipShape(Circle()) // Ensure it's circular
                }
                .frame(width: 70, height: 70) // Constrain the ZStack size
                
                // User text info
                VStack(alignment: .leading, spacing: 6) {
                    Text(displayName)
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundColor(.white)
                    
                    Text(username)
                        .font(.system(size: 16))
                        .foregroundColor(.gray)
                }
                
                Spacer()
                
                // Chevron
                Image(systemName: "chevron.right")
                    .foregroundColor(.gray)
            }
            .padding(.vertical, 20)
            .padding(.horizontal, 20)
        }
        .background(Color.secondary.opacity(0.2))
        .cornerRadius(16)
        .padding(.horizontal, 16)
        .padding(.vertical, 20)
    }
}

// MARK: - Main View
struct SettingsView: View {
    @Environment(\.presentationMode) var presentationMode
    @State private var showSignOutAlert = false
    @State private var isSigningOut = false
    @State private var showEditProfile = false
    @State private var imageRefreshId = UUID()
    @State private var notificationsEnabled = false
    @State private var showingNotifDeniedAlert = false
    // Inline edit states
    @State private var showEditName = false
    @State private var showEditUsername = false
    @State private var nameDraft: String = ""
    @State private var usernameDraft: String = ""
    // Photo picker
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var isUploadingPhoto = false
    
    // Reference to SupabaseManager
    @ObservedObject private var supabaseManager = SupabaseManager.shared
    
    var body: some View {
        ZStack {
            // Background
            Color(red: 0.10588, green: 0.10588, blue: 0.1106).ignoresSafeArea()
            
            // Content (no in-view header)
            VStack(spacing: 0) {
                ScrollView {
                    VStack(spacing: 0) {
                        // Account section (inline editing)
                        VStack(alignment: .leading, spacing: 0) {
                            Text("ACCOUNT")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundColor(.gray)
                                .padding(.horizontal, 20)
                                .padding(.vertical, 12)

                            VStack(spacing: 0) {
                                // Profile Photo row
                                PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                                    HStack {
                                        // avatar
                                        ZStack {
                                            if let urlStr = supabaseManager.userProfile?.profileImageUrl,
                                               let url = URL(string: urlStr) {
                                                AsyncImage(url: url) { phase in
                                                    switch phase {
                                                    case .success(let image):
                                                        image.resizable().scaledToFill()
                                                    case .empty:
                                                        Color.gray.opacity(0.3)
                                                            .overlay(Image(systemName: "person.fill").foregroundColor(.white))
                                                    case .failure(_):
                                                        Color.gray.opacity(0.3)
                                                            .overlay(Image(systemName: "person.fill").foregroundColor(.white))
                                                    @unknown default:
                                                        Color.gray.opacity(0.3)
                                                            .overlay(Image(systemName: "person.fill").foregroundColor(.white))
                                                    }
                                                }
                                                .frame(width: 32, height: 32)
                                                .clipShape(Circle())
                                            } else {
                                                Color.gray.opacity(0.3)
                                                    .overlay(Image(systemName: "person.fill").foregroundColor(.white))
                                                    .frame(width: 32, height: 32)
                                                    .clipShape(Circle())
                                            }
                                        }
                                        .frame(width: 36)

                                        Text("Profile Photo")
                                            .font(.system(size: 18))
                                            .foregroundColor(.white)

                                        Spacer()

                                        Image(systemName: "chevron.right")
                                            .foregroundColor(.gray)
                                    }
                                    .padding(.vertical, 16)
                                    .padding(.horizontal, 20)
                                }

                                Divider().background(Color.gray.opacity(0.3)).padding(.horizontal, 20)

                                // Name row
                                Button(action: {
                                    nameDraft = supabaseManager.userProfile?.displayName ?? ""
                                    showEditName = true
                                }) {
                                    HStack {
                                        Image(systemName: "person.fill.viewfinder")
                                            .font(.system(size: 22))
                                            .foregroundColor(.white)
                                            .frame(width: 36)
                                        Text("Name")
                                            .font(.system(size: 18))
                                            .foregroundColor(.white)
                                        Spacer()
                                        Text(supabaseManager.userProfile?.displayName ?? "")
                                            .foregroundColor(.gray)
                                        Image(systemName: "chevron.right")
                                            .foregroundColor(.gray)
                                    }
                                    .padding(.vertical, 16)
                                    .padding(.horizontal, 20)
                                }

                                Divider().background(Color.gray.opacity(0.3)).padding(.horizontal, 20)

                                // Username row
                                Button(action: {
                                    usernameDraft = supabaseManager.userProfile?.username ?? ""
                                    showEditUsername = true
                                }) {
                                    HStack {
                                        Image(systemName: "app.badge.fill")
                                            .font(.system(size: 22))
                                            .foregroundColor(.white)
                                            .frame(width: 36)
                                        Text("Username")
                                            .font(.system(size: 18))
                                            .foregroundColor(.white)
                                        Spacer()
                                        Text(supabaseManager.userProfile?.username ?? "")
                                            .foregroundColor(.gray)
                                        Image(systemName: "chevron.right")
                                            .foregroundColor(.gray)
                                    }
                                    .padding(.vertical, 16)
                                    .padding(.horizontal, 20)
                                }

                                Divider().background(Color.gray.opacity(0.3)).padding(.horizontal, 20)

                                // Email row (read-only)
                                HStack {
                                    Image(systemName: "envelope.fill")
                                        .font(.system(size: 22))
                                        .foregroundColor(.white)
                                        .frame(width: 36)
                                    Text("Email")
                                        .font(.system(size: 18))
                                        .foregroundColor(.white)
                                    Spacer()
                                    Text(supabaseManager.currentUser?.email ?? "")
                                        .foregroundColor(.gray)
                                    Image(systemName: "chevron.right")
                                        .foregroundColor(.gray)
                                        .opacity(0.5)
                                }
                                .padding(.vertical, 16)
                                .padding(.horizontal, 20)
                            }
                            .background(Color(red: 0.1549, green: 0.14864, blue: 0.16295))
                            .cornerRadius(16)
                            .padding(.horizontal, 16)
                        }
                        
                        // Features section
                        VStack(alignment: .leading, spacing: 0) {
                            Text("FEATURES")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundColor(.gray)
                                .padding(.horizontal, 20)
                                .padding(.vertical, 12)

                            VStack(spacing: 0) {
                                HStack {
                                    Image(systemName: "bell.fill")
                                        .font(.system(size: 22))
                                        .foregroundColor(.white)
                                        .frame(width: 36)
                                    Text("Notifications")
                                        .font(.system(size: 18))
                                        .foregroundColor(.white)
                                    Spacer()
                                    Toggle("", isOn: $notificationsEnabled)
                                        .labelsHidden()
                                }
                                .padding(.vertical, 16)
                                .padding(.horizontal, 20)
                            }
                            .background(Color(red: 0.1549, green: 0.14864, blue: 0.16295))
                            .cornerRadius(16)
                            .padding(.horizontal, 16)
                        }
                        .padding(.top, 16)
                        
                        // About section
                        VStack(alignment: .leading, spacing: 0) {
                            Text("ABOUT")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundColor(.gray)
                                .padding(.horizontal, 20)
                                .padding(.vertical, 12)
                            
                            VStack(spacing: 1) {
                                SettingsRowView(
                                    iconName: "square.and.arrow.up",
                                    title: "Share Your TUNNELVISION",
                                    action: {
                                        // Handle share tap
                                    }
                                )
                                
                                Divider()
                                    .background(Color.gray.opacity(0.3))
                                    .padding(.horizontal, 20)
                                
                                SettingsRowView(
                                    iconName: "star",
                                    title: "Rate TUNNELVISION",
                                    action: {
                                        // Handle rate tap
                                    }
                                )
                                
                                Divider()
                                    .background(Color.gray.opacity(0.3))
                                    .padding(.horizontal, 20)
                                
                                SettingsRowView(
                                    iconName: "lifepreserver",
                                    title: "Help",
                                    action: {
                                        // Handle help tap
                                    }
                                )
                                
                                Divider()
                                    .background(Color.gray.opacity(0.3))
                                    .padding(.horizontal, 20)
                                
                                SettingsRowView(
                                    iconName: "info.circle",
                                    title: "About",
                                    action: {
                                        // Handle about tap
                                    }
                                )
                            }
        .background(Color(red: 0.1549, green: 0.14864, blue: 0.16295))
                            .cornerRadius(16)
                            .padding(.horizontal, 16)
                        }
                        .padding(.top, 24)
                        
                        // Log out button
                        Button(action: {
                            showSignOutAlert = true
                        }) {
                            if isSigningOut {
                                ProgressView()
                                    .progressViewStyle(CircularProgressViewStyle(tint: .red))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 16)
                            } else {
                                Text("Log Out")
                                    .font(.system(size: 18, weight: .medium))
                                    .foregroundColor(.red)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 16)
                            }
                        }
                            .background(Color(red: 0.1549, green: 0.14864, blue: 0.16295))
                        .background(Color(red: 0.1549, green: 0.14864, blue: 0.16295))
                        .cornerRadius(16)
                        .padding(.horizontal, 16)
                        .padding(.top, 40)
                        .disabled(isSigningOut)
                        
                        Spacer(minLength: 60)
                    }
                    .padding(.top, 40)
                }
            }
        }
        .navigationBarHidden(true)
        .alert("Log Out", isPresented: $showSignOutAlert) {
            Button("Cancel", role: .cancel) { }
            Button("Log Out", role: .destructive) {
                signOut()
            }
        } message: {
            Text("Are you sure you want to log out?")
        }
        // removed NotificationSettingsView; notifications handled inline
        // Edit name
        .sheet(isPresented: $showEditName) {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("Edit Name").font(.title2).bold()
                    Spacer()
                    Button("Done") {
                        let newDisplay = nameDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                        let currentUsername = supabaseManager.userProfile?.username ?? ""
                        if !newDisplay.isEmpty {
                            supabaseManager.updateProfile(username: currentUsername, displayName: newDisplay) { success, _ in
                                showEditName = false
                            }
                        } else {
                            showEditName = false
                        }
                    }
                }
                TextField("Name", text: $nameDraft)
                    .textFieldStyle(.roundedBorder)
                Spacer()
            }
            .padding()
            .presentationDetents([.medium])
        }
        // Edit username
        .sheet(isPresented: $showEditUsername) {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("Edit Username").font(.title2).bold()
                    Spacer()
                    Button("Done") {
                        let newUsername = usernameDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                        let currentName = supabaseManager.userProfile?.displayName ?? ""
                        if !newUsername.isEmpty {
                            supabaseManager.updateProfile(username: newUsername, displayName: currentName) { success, _ in
                                showEditUsername = false
                            }
                        } else {
                            showEditUsername = false
                        }
                    }
                }
                TextField("Username", text: $usernameDraft)
                    .textFieldStyle(.roundedBorder)
                    .autocorrectionDisabled(true)
                    .textInputAutocapitalization(.never)
                Spacer()
            }
            .padding()
            .presentationDetents([.medium])
        }
        .onChange(of: supabaseManager.userProfile?.profileImageUrl) { _, newImageUrl in
            // Force AsyncImage to refresh when profile image URL changes
            print("🔄 SettingsView: Profile image URL changed to: \(newImageUrl ?? "nil")")
            print("🔍 SettingsView DEBUG: Full profile object: \(String(describing: supabaseManager.userProfile))")
            imageRefreshId = UUID()
            
            // Also force a slight delay to ensure the change propagates
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                self.imageRefreshId = UUID()
            }
        }
        // Keep app switch in sync with system authorization
        .onAppear {
            UNUserNotificationCenter.current().getNotificationSettings { settings in
                DispatchQueue.main.async {
                    self.notificationsEnabled = settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional
                }
            }
        }
        // React to toggle changes
        .onChange(of: notificationsEnabled) { _, isOn in
            if isOn {
                UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound]) { granted, _ in
                    DispatchQueue.main.async {
                        self.notificationsEnabled = granted
                        if !granted { self.showingNotifDeniedAlert = true }
                    }
                }
            } else {
                // Can't revoke programmatically; inform user
                self.showingNotifDeniedAlert = true
            }
        }
        .alert("Notifications", isPresented: $showingNotifDeniedAlert) {
            Button("OK", role: .cancel) {}
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
        } message: {
            Text("To change notification permissions, use iOS Settings > Notifications.")
        }
        // Handle photo picking and upload
        .onChange(of: selectedPhotoItem) { _, newItem in
            guard let item = newItem else { return }
            isUploadingPhoto = true
            Task {
                if let data = try? await item.loadTransferable(type: Data.self),
                   let image = UIImage(data: data) {
                    supabaseManager.uploadProfileImage(image) { success, _ in
                        DispatchQueue.main.async {
                            self.imageRefreshId = UUID()
                            self.isUploadingPhoto = false
                        }
                    }
                } else {
                    DispatchQueue.main.async { self.isUploadingPhoto = false }
                }
            }
        }
        .onChange(of: supabaseManager.userProfile) { oldProfile, newProfile in
            // Debug: Track when the entire profile object changes
            print("🔍 SettingsView DEBUG: Entire userProfile object changed to: \(String(describing: newProfile))")
            if let profile = newProfile {
                print("🔍 SettingsView DEBUG: New profile image URL in object: \(profile.profileImageUrl ?? "nil")")
                
                // Check if the profile image URL specifically changed
                let oldImageUrl = oldProfile?.profileImageUrl
                let newImageUrl = profile.profileImageUrl
                
                print("🔍 SettingsView DEBUG: Comparing URLs:")
                print("🔍 Old URL: '\(oldImageUrl ?? "nil")'")
                print("🔍 New URL: '\(newImageUrl ?? "nil")'")
                print("🔍 URLs are equal: \(oldImageUrl == newImageUrl)")
                
                if oldImageUrl != newImageUrl {
                    print("🔄 SettingsView: Profile image URL changed from '\(oldImageUrl ?? "nil")' to '\(newImageUrl ?? "nil")'")
                    
                    // Force AsyncImage cache refresh
                    let oldRefreshId = imageRefreshId
                    imageRefreshId = UUID()
                    print("🔄 SettingsView: Updated imageRefreshId from \(oldRefreshId) to \(imageRefreshId)")
                    
                    // Clear URL cache to force image reload
                    URLCache.shared.removeAllCachedResponses()
                    print("🔄 SettingsView: Cleared URL cache")
                    
                    // Force another refresh after a delay
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        let secondRefreshId = UUID()
                        print("🔄 SettingsView: Second refresh - updating imageRefreshId to \(secondRefreshId)")
                        self.imageRefreshId = secondRefreshId
                    }
                } else {
                    print("🔍 SettingsView DEBUG: URLs are the same, no cache refresh needed")
                }
            }
        }
    }
    
    private func signOut() {
        isSigningOut = true
        supabaseManager.signOut { success, error in
            isSigningOut = false
            if success {
                // The auth state listener in SupabaseManager will handle navigation
            }
        }
    }
}

// MARK: - Preview
struct SettingsView_Previews: PreviewProvider {
    static var previews: some View {
        SettingsView()
    }
} 

