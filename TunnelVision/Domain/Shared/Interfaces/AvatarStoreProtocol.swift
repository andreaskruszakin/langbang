import Foundation

@MainActor
public protocol AvatarStoreProtocol: AnyObject, Sendable {
    static var shared: AvatarStoreProtocol { get }
    func record(for userId: String) -> AvatarRecord?
    func url(for userId: String) -> String?
    func upsert(_ record: AvatarRecord)
    func upsert(records: [AvatarRecord])
    func upsert(userId: String, url: String?, username: String?, displayName: String?)
    func remove(userId: String)
    func reset()
}
