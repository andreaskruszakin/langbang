import SwiftUI
import Combine

/// ViewModel for AddFriendsView.
/// Handles contact access requests and fetching.
@MainActor
final class AuthAddFriendsViewModel: ObservableObject {
    @Published var searchText: String = ""
    @Published var contacts: [ContactItem] = []
    @Published var isLoadingContacts: Bool = false
    @Published var permissionError: Bool = false
    
    // Dependencies
    private let contactsService: ContactsServiceProtocol
    
    init(contactsService: ContactsServiceProtocol) {
        self.contactsService = contactsService
    }
    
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
    
    func requestContacts() {
        // If contacts were injected (e.g. for previews/mock), don't request access
        if !contacts.isEmpty {
            return
        }
        
        isLoadingContacts = true
        Task {
            do {
                let granted = try await contactsService.requestAccess()
                if granted {
                    await fetchContacts()
                } else {
                    permissionError = true
                    isLoadingContacts = false
                }
            } catch {
                permissionError = true
                isLoadingContacts = false
            }
        }
    }
    
    private func fetchContacts() async {
        let items = await contactsService.fetchContacts()
        self.contacts = items
        self.isLoadingContacts = false
    }
}
