import Foundation

public struct UpdateOcc: Encodable {
    public let start_at: String
    public let end_at: String

    public init(start_at: String, end_at: String) {
        self.start_at = start_at
        self.end_at = end_at
    }
}
