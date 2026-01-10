import Foundation

public struct ClearSkipped: Encodable {
    public let is_skipped: Bool

    public init(is_skipped: Bool) {
        self.is_skipped = is_skipped
    }
}
