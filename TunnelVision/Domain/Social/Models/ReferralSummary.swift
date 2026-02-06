import Foundation

public struct ReferralSummary: Equatable, Sendable {
    public let code: String
    public let count: Int
    public let goal: Int
    public let offerCode: String?

    public init(code: String, count: Int, goal: Int, offerCode: String?) {
        self.code = code
        self.count = count
        self.goal = goal
        self.offerCode = offerCode
    }

    public var isEligible: Bool {
        count >= goal
    }
}
