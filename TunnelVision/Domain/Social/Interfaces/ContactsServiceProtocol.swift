import Foundation

public protocol ContactsServiceProtocol: Sendable {
    func authorizationStatus() -> ContactsAuthorizationStatus
    func requestAccess() async throws -> Bool
    func fetchContacts() async -> [ContactItem]
}
