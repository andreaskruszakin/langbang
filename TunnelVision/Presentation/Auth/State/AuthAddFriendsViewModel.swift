import SwiftUI
import Observation

/// ViewModel for AddFriendsView.
/// Handles contact access requests and fetching.
@MainActor
@Observable
final class AuthAddFriendsViewModel {
    var searchText: String = ""
    var contacts: [ContactItem] = []
    var isLoadingContacts: Bool = false
    var permissionError: Bool = false
    
    // Dependencies
    private let contactsService: ContactsServiceProtocol
    private let urlOpener: URLOpeningProtocol
    
    init(
        contactsService: ContactsServiceProtocol,
        urlOpener: URLOpeningProtocol
    ) {
        self.contactsService = contactsService
        self.urlOpener = urlOpener
    }
    
    // Filtered contacts based on search
    var filteredContacts: [ContactItem] {
        if searchText.isEmpty {
            return contacts
        } else {
            return contacts.filter { contact in
                contact.name.localizedStandardContains(searchText)
            }
        }
    }

    func openSettings() {
        guard let settingsURL = URL(string: UIApplication.openSettingsURLString) else { return }
        urlOpener.open(settingsURL)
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
