import Foundation
import Supabase

public struct ResetProgress: Encodable {
    public let completed: Bool
    public let is_skipped: Bool
    public let completed_at: AnyJSON

    public init(completed: Bool, is_skipped: Bool, completed_at: AnyJSON) {
        self.completed = completed
        self.is_skipped = is_skipped
        self.completed_at = completed_at
    }
}
