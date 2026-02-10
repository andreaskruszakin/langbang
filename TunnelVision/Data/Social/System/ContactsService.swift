import Foundation
import Contacts

public final class ContactsService: ContactsServiceProtocol {
    public init() {}

    public func authorizationStatus() -> ContactsAuthorizationStatus {
        switch CNContactStore.authorizationStatus(for: .contacts) {
        case .notDetermined:
            return .notDetermined
        case .restricted:
            return .restricted
        case .denied:
            return .denied
        case .authorized:
            return .authorized
        case .limited:
            return .limited
        @unknown default:
            return .denied
        }
    }
    
    public func requestAccess() async throws -> Bool {
        let store = CNContactStore()
        do {
            return try await store.requestAccess(for: .contacts)
        } catch {
            throw error
        }
    }
    
    public func fetchContacts() async -> [ContactItem] {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let store = CNContactStore()
                let keys = [CNContactGivenNameKey, CNContactFamilyNameKey] as [CNKeyDescriptor]
                let request = CNContactFetchRequest(keysToFetch: keys)
                request.sortOrder = .userDefault
                
                var items: [ContactItem] = []
                do {
                    try store.enumerateContacts(with: request) { contact, _ in
                        let name = [contact.givenName, contact.familyName]
                            .filter { !$0.isEmpty }
                            .joined(separator: " ")
                        
                        if !name.isEmpty {
                            let initials = String(contact.givenName.prefix(1).uppercased() + contact.familyName.prefix(1).uppercased())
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
    }
}
