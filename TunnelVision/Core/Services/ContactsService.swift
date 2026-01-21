import Foundation
import Contacts

public protocol ContactsServiceProtocol {
    func requestAccess() async throws -> Bool
    func fetchContacts() async -> [ContactItem]
}

public final class ContactsService: ContactsServiceProtocol {
    public init() {}
    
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
    }
}
