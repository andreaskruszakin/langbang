import SwiftUI
import PhotosUI
import RevenueCatUI
import Observation

// MARK: - Settings Container View
struct SettingsView: View {
    private enum ActiveAlert: Identifiable {
        case signOut
        case deleteAccount
        case error(String)
        
        var id: String {
            switch self {
            case .signOut: return "signOut"
            case .deleteAccount: return "deleteAccount"
            case .error(let message): return "error_\(message)"
            }
        }
    }
    
    private let factory: PresentationDependencyFactory
    @State private var vm: SettingsViewModel
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var activeAlert: ActiveAlert?
    @State private var showUsernameSheet = false
    @State private var showRevenueCatPaywall = false
    
    /// App version string from bundle info
    private var appVersion: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "v\(version) (\(build))"
    }

    init(factory: PresentationDependencyFactory) {
        self.factory = factory
        _vm = State(initialValue: factory.settings.makeSettingsViewModel())
    }

    var body: some View {
        @Bindable var vm = vm
        ZStack {
            DSColors.surfaceSecondary.ignoresSafeArea()
            VStack(spacing: 0) {
                ScrollView {
                    VStack(spacing: 0) {
                        // Premium Status or Upgrade Banner
                        if vm.isPremium {
                            SettingsPremiumStatusCard(subscriptionStorefront: vm.premiumStatusStorefront)
                                .padding(.top, 16)
                        } else {
                            SettingsUpgradeBanner(
                                priceText: "€0.00",
                                onUpgrade: {
                                    showRevenueCatPaywall = true
                                }
                            )
                            .padding(.top, 16)
                        }
                        
                        ProfileHeaderCard(
                            userId: vm.userId,
                            username: vm.username,
                            email: vm.email,
                            avatarURL: vm.profileImageURL,
                            onPickPhoto: { vm.isPhotosPickerPresented = true },
                            onEditUsername: { showUsernameSheet = true }
                        )
                        .padding(.top, 24)

                        NotificationsToggleRow(
                            notificationAuthorizationService: vm.notificationSettingsService,
                            isOn: $vm.notificationsEnabled,
                            onOpenSettings: { vm.openSystemSettings() }
                        )
                        .padding(.top, 16)

                        SoundEffectsToggleRow(
                            isOn: $vm.soundEffectsEnabled,
                            onToggle: { vm.updateSoundEffectsEnabled($0) }
                        )
                        .padding(.top, 16)

                        HabitPrivacyToggleRow(
                            isOn: $vm.showHabitsOnPublicProfile,
                            onToggle: { vm.updateShowHabitsOnPublicProfile($0) }
                        )
                        .padding(.top, 16)

                        if !vm.isPremium {
                            SettingsSection(title: "SUBSCRIPTION") {
                                VStack(spacing: 1) {
                                    ListRow(icon: "bolt.fill", title: "View Subscription Plans") {
                                        showRevenueCatPaywall = true
                                    }
                                }
                            }
                            .padding(.top, 24)
                        }

                        // ABOUT
                        SettingsSection(title: "ABOUT") {
                            VStack(spacing: 1) {
                                ListRow(icon: "square.and.arrow.up", title: "Share TUNNELVISION") {
                                    AppShareHelper.shareApp()
                                }
                                StyledDivider(.subtle, padding: 20)
                                ListRow(icon: "star", title: "Rate TUNNELVISION") {
                                    vm.open(.rateApp)
                                }
                                StyledDivider(.subtle, padding: 20)
                                ListRow(icon: "info.circle", title: "About", value: appVersion) {}
                            }
                        }
                        .padding(.top, 24)
                        
                        // SUPPORT
                        SettingsSection(title: "SUPPORT") {
                            VStack(spacing: 1) {
                                ListRow(icon: "lightbulb", title: "Suggest Improvements") {
                                    vm.open(.suggestImprovements)
                                }
                                StyledDivider(.subtle, padding: 20)
                                ListRow(icon: "envelope", title: "Contact Us") {
                                    vm.open(.contactUs)
                                }
                                StyledDivider(.subtle, padding: 20)
                                ListRow(icon: "doc.text", title: "Terms of Service") {
                                    vm.open(.termsOfService)
                                }
                                StyledDivider(.subtle, padding: 20)
                                ListRow(icon: "hand.raised", title: "Privacy Policy") {
                                    vm.open(.privacyPolicy)
                                }
                            }
                        }
                        .padding(.top, 24)

                        ActionButton(
                            title: "Log Out",
                            style: .destructive,
                            isDisabled: vm.isDeletingAccount
                        ) {
                            activeAlert = .signOut
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 40)
                        
                        ActionButton(
                            title: "Delete Account",
                            style: .destructive,
                            isLoading: vm.isDeletingAccount,
                            isDisabled: vm.isDeletingAccount
                        ) {
                            activeAlert = .deleteAccount
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 12)
                        
                        Text("Permanently delete your account and all associated data.")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(.gray)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 24)
                            .padding(.top, 8)

                        Spacer(minLength: 60)
                    }
                }
                .scrollIndicators(.hidden)
                .scrollBounceBehavior(.basedOnSize)
            }
        }
        .sheet(isPresented: $showUsernameSheet) {
            EditUsernameSheet(
                username: $vm.username,
                factory: factory,
                onSave: { _ in showUsernameSheet = false },
                onCancel: { showUsernameSheet = false }
            )
        }
        .photosPicker(isPresented: $vm.isPhotosPickerPresented, selection: $selectedPhotoItem, matching: .images)
        .onChange(of: selectedPhotoItem) { _, newItem in
            vm.handlePhotoPicked(newItem)
            if newItem != nil {
                selectedPhotoItem = nil
            }
        }
        .onChange(of: vm.errorMessage) { _, message in
            if let message, !message.isEmpty {
                activeAlert = .error(message)
            }
        }
        .alert(item: $activeAlert) { alert in
            switch alert {
            case .signOut:
                return Alert(
                    title: Text("Log Out"),
                    message: Text("Are you sure you want to log out?"),
                    primaryButton: .destructive(Text("Log Out")) {
                        vm.signOut { _ in }
                    },
                    secondaryButton: .cancel()
                )
            case .deleteAccount:
                return Alert(
                    title: Text("Delete Account?"),
                    message: Text("This action permanently deletes your account and cannot be undone."),
                    primaryButton: .destructive(Text("Delete Account")) {
                        vm.deleteAccount { _ in }
                    },
                    secondaryButton: .cancel()
                )
            case .error(let message):
                return Alert(
                    title: Text("Something Went Wrong"),
                    message: Text(message),
                    dismissButton: .default(Text("OK")) {
                        vm.errorMessage = nil
                    }
                )
            }
        }
        .onAppear { vm.onAppear() }
        .sheet(isPresented: $showRevenueCatPaywall) {
            RevenueCatUI.PaywallView(displayCloseButton: true)
                .onPurchaseCompleted { _ in
                    vm.syncSubscriptionStateAfterPaywall()
                    showRevenueCatPaywall = false
                }
                .onRestoreCompleted { _ in
                    vm.syncSubscriptionStateAfterPaywall()
                    showRevenueCatPaywall = false
                }
                .onRequestedDismissal {
                    showRevenueCatPaywall = false
                }
                .onPurchaseFailure { error in
                    vm.errorMessage = error.localizedDescription
                }
                .onRestoreFailure { error in
                    vm.errorMessage = error.localizedDescription
                }
        }
        .navigationBarHidden(true)
    }
}

#Preview {
    let factory = MockAppContainer()
    SettingsView(factory: factory)
        .preferredColorScheme(.dark)
        .withAppContainer(factory)
}
