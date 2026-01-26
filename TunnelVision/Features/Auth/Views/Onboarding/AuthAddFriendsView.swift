import SwiftUI
import Observation

struct AuthAddFriendsView: View {
    @Environment(AuthFlowManager.self) private var authManager
    @State private var vm: AuthAddFriendsViewModel
    private let dependencies: AppDependencies
    
    init(dependencies: AppDependencies, contactsService: ContactsServiceProtocol? = nil, mockContacts: [ContactItem] = []) {
        self.dependencies = dependencies
        let service = contactsService ?? dependencies.contactsService
        let viewModel = AuthAddFriendsViewModel(contactsService: service)
        if !mockContacts.isEmpty {
            viewModel.contacts = mockContacts
        }
        _vm = State(initialValue: viewModel)
    }
    
    var body: some View {
        @Bindable var vm = vm
        ZStack {
            AppBackground()
            
            VStack(spacing: 0) {
                // Top Bar with Skip
                HStack {
                    Spacer()
                    AuthActionButton(title: "Skip", style: .tertiary) {
                        authManager.proceed(to: .profileGravity)
                    }
                    .padding(.top, 16)
                }
                
                // Header
                VStack(spacing: 8) {
                    Text("Add your friends to see their\nhabits")
                        .font(.title2.weight(.bold))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                    
                    Text("Connect with friends to get started!")
                        .font(.subheadline)
                        .foregroundStyle(.gray)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
                
                // Search Bar
                HStack {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(.gray)
                    TextField("Search", text: $vm.searchText)
                        .foregroundStyle(.white)
                        .tint(.white)
                }
                .padding(12)
                .background(Color(white: 0.1))
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .padding(.horizontal, 16)
                .padding(.bottom, 16)
                
                // Contacts List
                if vm.isLoadingContacts {
                    Spacer()
                    ProgressView()
                        .tint(.white)
                    Spacer()
                } else if vm.permissionError {
                    Spacer()
                    VStack(spacing: 12) {
                        Text("Please enable contact access in Settings to find friends.")
                            .foregroundStyle(.gray)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 32)
                        
                        Button("Open Settings") {
                            if let url = URL(string: UIApplication.openSettingsURLString) {
                                dependencies.urlOpener.open(url)
                            }
                        }
                    }
                    Spacer()
                } else {
                    ScrollView {
                        LazyVStack(spacing: 12) {
                            ForEach(vm.filteredContacts, id: \.id) { contact in
                                InviteContactRow(contact: contact)
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.bottom, 100) // Space for button
                    }
                }
                
                Spacer()
            }
            
            // Bottom Button
            VStack(spacing: 12) {
                Spacer()
                
                PrimaryButton(
                    title: "Next",
                    action: {
                        authManager.proceed(to: .profileGravity)
                    }
                )
                
                SecondaryButton(
                    title: "Share Profile",
                    systemImage: "square.and.arrow.up",
                    action: {
                        shareProfile()
                    }
                )
                .background(Color.clear)
                .padding(.bottom, 8)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 16)
        }
        .onAppear {
            vm.requestContacts()
        }
    }
    
    private func shareProfile() {
        // Referral link could be moved to a configuration file in a larger project
        guard let url = URL(string: AuthConstants.referralBaseURL) else { return }
        
        let activityVC = UIActivityViewController(activityItems: ["Join me on TunnelVision!", url], applicationActivities: nil)
        
        if let rootVC = KeyWindowProvider.keyWindow()?.rootViewController {
            rootVC.present(activityVC, animated: true)
        }
    }
}

#Preview {
    let deps = AppDependencies()
    AuthAddFriendsView(dependencies: deps, mockContacts: [
        ContactItem(id: "1", name: "Jack Doe", initials: "JD"),
        ContactItem(id: "2", name: "Jane Smith", initials: "JS"),
        ContactItem(id: "3", name: "Jessica Rabbit", initials: "JR")
    ])
    .withAppDependencies(deps)
}
