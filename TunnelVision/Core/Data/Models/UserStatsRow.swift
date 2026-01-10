import Foundation

public struct UserStatsRow: Codable {
    public let stats: UserStats?
    
    public init(stats: UserStats?) {
        self.stats = stats
    }
}
