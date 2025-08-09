import SwiftUI

struct MainTabView: View {
    @State private var selectedTab = 0 // Default to Home tab
    @State private var showingCamera = false // For fullscreen camera presentation
    @EnvironmentObject private var supabaseManager: SupabaseManager
    
    var body: some View {
        ZStack {
            // Main content based on selected tab
            Group {
                switch selectedTab {
                case 0:
                    HomeView()
                case 2:
                    ProfileView()
                default:
                HomeView()
                }
            }
            
            // Custom Tab Bar at bottom
            VStack {
                Spacer()
                
                HStack {
                    // Home Tab
                    Button {
                        selectedTab = 0
                    } label: {
                        VStack(spacing: DesignSystem.Spacing.xs) {
                        Image(systemName: "house.fill")
                                .font(DesignSystem.Typography.tabBarIcon)
                                .foregroundColor(selectedTab == 0 ? DesignSystem.Colors.textPrimary : DesignSystem.Colors.textSecondary)
                        Text("Home")
                                .font(DesignSystem.Typography.tabBarText)
                                .foregroundColor(selectedTab == 0 ? DesignSystem.Colors.textPrimary : DesignSystem.Colors.textSecondary)
                        }
                    }
                    
                    Spacer()
                    
                    // Camera Tab (Center)
                    Button {
                        showingCamera = true
                    } label: {
                        HStack(alignment: .top, spacing: DesignSystem.Spacing.small) {
                            Image("logoBlack")
                                .resizable()
                                .scaledToFit()
                                .frame(
                                    width: DesignSystem.Dimensions.cameraButtonWidth,
                                    height: DesignSystem.Dimensions.cameraButtonHeight
                                )
                        }
                        .padding(.horizontal, DesignSystem.Dimensions.cameraButtonPadding)
                        .padding(.vertical, DesignSystem.Spacing.medium)
                        .background(DesignSystem.Colors.primary)
                        .cornerRadius(DesignSystem.Dimensions.cameraButtonCornerRadius)
                    }
                    
                    Spacer()
                    
                    // Profile Tab
                    Button {
                        selectedTab = 2
                    } label: {
                        VStack(spacing: DesignSystem.Spacing.xs) {
                            if hasProfilePicture,
                               let profileImageUrl = supabaseManager.userProfile?.profileImageUrl,
                               let url = URL(string: profileImageUrl) {
                                AsyncImage(url: url) { image in
                                    image
                                        .resizable()
                                        .aspectRatio(contentMode: .fill)
                                        .frame(
                                            width: DesignSystem.Dimensions.profileImageSmall,
                                            height: DesignSystem.Dimensions.profileImageSmall
                                        )
                                        .clipShape(Circle())
                                        .overlay(
                                            Circle()
                                                .stroke(
                                                    selectedTab == 2 ? DesignSystem.Colors.primary : Color.clear,
                                                    lineWidth: DesignSystem.Dimensions.borderWidthMedium
                                                )
                                        )
                                } placeholder: {
                                    Circle()
                                        .fill(DesignSystem.Colors.placeholderBackground)
                                        .frame(
                                            width: DesignSystem.Dimensions.profileImageSmall,
                                            height: DesignSystem.Dimensions.profileImageSmall
                                        )
                                        .overlay(
                                            ProgressView()
                                                .scaleEffect(0.5)
                                        )
                                }
                            } else {
                        Image(systemName: "person.circle")
                                    .font(DesignSystem.Typography.tabBarIcon)
                                    .foregroundColor(selectedTab == 2 ? DesignSystem.Colors.textPrimary : DesignSystem.Colors.textSecondary)
                            }
                            
                        Text("Profile")
                                .font(DesignSystem.Typography.tabBarText)
                                .foregroundColor(selectedTab == 2 ? DesignSystem.Colors.textPrimary : DesignSystem.Colors.textSecondary)
                        }
                    }
                }
                .padding(.horizontal, DesignSystem.Spacing.xxl)
                .padding(.vertical, DesignSystem.Spacing.tabBarPadding)
                .background(DesignSystem.Colors.background)
            }
            .ignoresSafeArea(.keyboard) // Keep tab bar visible when keyboard appears
        }
            .onAppear {
                // Listen for navigation notifications
                NotificationCenter.default.addObserver(
                    forName: NSNotification.Name("NavigateToProfile"),
                    object: nil,
                    queue: .main
                ) { _ in
                    print("🔄 Received navigation notification - switching to ProfileView")
                    selectedTab = 2 // Switch to Profile tab
                }
                
                NotificationCenter.default.addObserver(
                    forName: NSNotification.Name("OpenCamera"),
                    object: nil,
                    queue: .main
                ) { notification in
                    print("🔄 Received camera notification - switching to CameraCaptureView")
                    showingCamera = true // Show fullscreen camera
                    // The vision object could be passed in notification.object if needed
                }
            }
            .onDisappear {
                // Clean up notification observers
                NotificationCenter.default.removeObserver(self, name: NSNotification.Name("NavigateToProfile"), object: nil)
                NotificationCenter.default.removeObserver(self, name: NSNotification.Name("OpenCamera"), object: nil)
            }
            .fullScreenCover(isPresented: $showingCamera) {
                CameraCaptureView()
            }
    }
    
    // Helper computed property to check if user has profile picture
    private var hasProfilePicture: Bool {
        guard let profileImageUrl = supabaseManager.userProfile?.profileImageUrl,
              !profileImageUrl.isEmpty else {
            return false
        }
        return true
    }
}

#Preview {
    MainTabView()
        .environmentObject(SupabaseManager.shared)
        .environmentObject(DataCache.shared)
} 
