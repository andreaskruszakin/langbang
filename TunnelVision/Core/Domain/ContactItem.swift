import Foundation

/// Represents a contact from the system address book.
public struct ContactItem: Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let initials: String
    
    public init(id: String, name: String, initials: String) {
        self.id = id
        self.name = name
        self.initials = initials
    }
}
