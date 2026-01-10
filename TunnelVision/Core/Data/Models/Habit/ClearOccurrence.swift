import Foundation
import Supabase

public struct ClearOccurrence: Encodable {
    public let start_at: AnyJSON
    public let end_at: AnyJSON

    public init(start_at: AnyJSON, end_at: AnyJSON) {
        self.start_at = start_at
        self.end_at = end_at
    }
}
