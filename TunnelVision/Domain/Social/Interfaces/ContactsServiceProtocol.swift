import Foundation

public protocol ContactsServiceProtocol: Sendable {
    func requestAccess() async throws -> Bool
    func fetchContacts() async -> [ContactItem]
}
