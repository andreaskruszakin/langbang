import SwiftUI
import Contacts

struct AddFriendsView: View {
    @EnvironmentObject private var authManager: AuthFlowManager
    @State private var searchText: String = ""
    @State private var contacts: [ContactItem] = []
    @State private var isLoadingContacts: Bool = false
    @State private var permissionError: Bool = false
    
    // Filtered contacts based on search
    var filteredContacts: [ContactItem] {
        if searchText.isEmpty {
            return contacts
        } else {
            return contacts.filter { contact in
                return contact.name.localizedCaseInsensitiveContains(searchText)
            }
        }
    }
    
    init(mockContacts: [ContactItem] = []) {
        self._contacts = State(initialValue: mockContacts)
    }
    
    var body: some View {
        ZStack {
            AppBackground()
            
            VStack(spacing: 0) {
                // Top Bar with Skip
                HStack {
                    Spacer()
                    Button {
                        authManager.proceedToGravity()
                    } label: {
                        Text("Skip")
                            .font(.subheadline)
                            .foregroundStyle(.gray)
                    }
                    .padding(.horizontal, 24)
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
                    TextField("Search", text: $searchText)
                        .foregroundStyle(.white)
                        .tint(.white)
                }
                .padding(12)
                .background(Color(white: 0.1))
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .padding(.horizontal, 16)
                .padding(.bottom, 16)
                
                // Contacts List
                if isLoadingContacts {
                    Spacer()
                    ProgressView()
                        .tint(.white)
                    Spacer()
                } else if permissionError {
                    Spacer()
                    VStack(spacing: 12) {
                        Text("Please enable contact access in Settings to find friends.")
                            .foregroundStyle(.gray)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 32)
                        
                        Button("Open Settings") {
                            if let url = URL(string: UIApplication.openSettingsURLString) {
                                UIApplication.shared.open(url)
                            }
                        }
                    }
                    Spacer()
                } else {
                    ScrollView {
                        LazyVStack(spacing: 12) {
                            ForEach(filteredContacts, id: \.id) { contact in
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
                        authManager.proceedToGravity()
                    }
                )
                
                SecondaryButton(
                    title: "Share Profile",
                    systemImage: "square.and.arrow.up",
                    action: {
                        // Action to share profile URL
                        shareProfile()
                    }
                )
                .background(Color.clear) // Ensure no background as requested
                .padding(.bottom, 8)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 16)
        }
        .onAppear {
            requestContacts()
        }
    }
    
    private func requestContacts() {
        // If contacts were injected (e.g. for previews), don't request access
        if !contacts.isEmpty {
            return
        }
        
        isLoadingContacts = true
        Task {
            let store = CNContactStore()
            do {
                let granted = try await store.requestAccess(for: .contacts)
                if granted {
                    await fetchContacts()
                } else {
                    await MainActor.run {
                        permissionError = true
                        isLoadingContacts = false
                    }
                }
            } catch {
                await MainActor.run {
                    permissionError = true
                    isLoadingContacts = false
                }
            }
        }
    }
    
    private func fetchContacts() async {
        // ✅ Move blocking contact enumeration to background thread
        // Create store and request inside closure to avoid Sendable capture issues
        let result: [ContactItem] = await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let backgroundStore = CNContactStore()
                let keys = [CNContactGivenNameKey, CNContactFamilyNameKey] as [CNKeyDescriptor]
                let request = CNContactFetchRequest(keysToFetch: keys)
                request.sortOrder = .userDefault
                
                var items: [ContactItem] = []
                do {
                    try backgroundStore.enumerateContacts(with: request) { contact, _ in
                        let name = [contact.givenName, contact.familyName].filter { !$0.isEmpty }.joined(separator: " ")
                        if !name.isEmpty {
                            let initials = String(contact.givenName.prefix(1) + contact.familyName.prefix(1))
                            let item = ContactItem(id: contact.identifier, name: name, initials: initials)
                            items.append(item)
                        }
                    }
                } catch {
                    // Silently fail, return empty list
                }
                continuation.resume(returning: items)
            }
        }
        
        await MainActor.run {
            self.contacts = result
            self.isLoadingContacts = false
        }
    }
    
    private func shareProfile() {
        // Mock referral link as per functionality request
        guard let url = URL(string: "https://applink.tunnelvision.so/invite-friend?referralCode=PUMEA") else { return }
        
        let activityVC = UIActivityViewController(activityItems: ["Join me on TunnelVision!", url], applicationActivities: nil)
        
        // Find the top-most window scene to present
        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
           let rootVC = windowScene.windows.first?.rootViewController {
            // Present from root - might need better handling for SwiftUI present but this works for basic action
            rootVC.present(activityVC, animated: true)
        }
    }
}

#Preview {
    let deps = AppDependencies()
    return AddFriendsView(mockContacts: [
        ContactItem(id: "1", name: "Jack Doe", initials: "JD"),
        ContactItem(id: "2", name: "Jane Smith", initials: "JS"),
        ContactItem(id: "3", name: "Jessica Rabbit", initials: "JR")
    ])
    .withAppDependencies(deps)
}
