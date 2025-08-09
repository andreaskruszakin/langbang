import SwiftUI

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
        .background(Color.secondary.opacity(0.2))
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
    @State private var showNotificationSettings = false
    @State private var imageRefreshId = UUID()
    
    // Reference to SupabaseManager
    @ObservedObject private var supabaseManager = SupabaseManager.shared
    
    var body: some View {
        ZStack {
            // Background
            Color.black.ignoresSafeArea()
            
            // Content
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
                    
                    Text("Settings")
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
                
                ScrollView {
                    VStack(spacing: 0) {
                        // User info section
                        if let profile = supabaseManager.userProfile {
                            UserInfoView(
                                username: profile.username,
                                displayName: profile.displayName,
                                profileImageUrl: profile.profileImageUrl,
                                imageRefreshId: imageRefreshId,
                                onTap: {
                                    showEditProfile = true
                                }
                            )
                        } else {
                            // Fallback if profile isn't loaded
                            UserInfoView(
                                username: "user",
                                displayName: "User",
                                profileImageUrl: nil,
                                imageRefreshId: imageRefreshId,
                                onTap: {
                                    showEditProfile = true
                                }
                            )
                        }
                        
                        // Features section
                        VStack(alignment: .leading, spacing: 0) {
                            Text("FEATURES")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundColor(.gray)
                                .padding(.horizontal, 20)
                                .padding(.vertical, 12)
                            
                            SettingsRowView(
                                iconName: "bell",
                                title: "Notifications",
                                action: {
                                    showNotificationSettings = true
                                }
                            )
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
                            .background(Color.secondary.opacity(0.2))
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
                        .background(Color.secondary.opacity(0.2))
                        .cornerRadius(16)
                        .padding(.horizontal, 16)
                        .padding(.top, 40)
                        .disabled(isSigningOut)
                        
                        Spacer(minLength: 60)
                    }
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
        .sheet(isPresented: $showEditProfile) {
            if let profile = supabaseManager.userProfile {
                EditProfileView(
                    username: profile.username,
                    displayName: profile.displayName,
                    profileImageUrl: profile.profileImageUrl
                )
            } else {
                EditProfileView(
                    username: "user",
                    displayName: "User",
                    profileImageUrl: nil
                )
            }
        }
        .sheet(isPresented: $showNotificationSettings) {
            NotificationSettingsView()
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