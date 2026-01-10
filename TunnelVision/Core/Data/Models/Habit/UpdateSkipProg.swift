import Foundation

public struct UpdateSkipProg: Encodable {
    public let completed: Bool
    public let is_skipped: Bool
    public let completed_at: String?

    public init(completed: Bool, is_skipped: Bool, completed_at: String?) {
        self.completed = completed
        self.is_skipped = is_skipped
        self.completed_at = completed_at
    }
}
