import Foundation

// MARK: - Q1: Days Followed Through This Week

enum DaysFollowedThrough: Int, CaseIterable, Identifiable {
    case zeroToOne = 0
    case twoToThree = 1
    case fourToFive = 2
    case sixToSeven = 3
    
    var id: Int { rawValue }
    
    var title: String {
        switch self {
        case .zeroToOne: return "0-1 days"
        case .twoToThree: return "2-3 days"
        case .fourToFive: return "4-5 days"
        case .sixToSeven: return "6-7 days"
        }
    }
    
    /// Midpoint value for calculation
    var estimatedDays: Double {
        switch self {
        case .zeroToOne: return 0.5   // midpoint of 0-1
        case .twoToThree: return 2.5  // midpoint of 2-3
        case .fourToFive: return 4.5  // midpoint of 4-5
        case .sixToSeven: return 6.5  // midpoint of 6-7
        }
    }
}

// MARK: - Q2: Primary Blocker Type

enum BlockerType: String, CaseIterable, Identifiable {
    case forgets = "forget"
    case distracted = "distracted"
    case losesMotivation = "motivation"
    case noSystem = "no_system"
    case somethingElse = "other"
    
    var id: String { rawValue }
    
    var title: String {
        switch self {
        case .forgets: return "I forget my plans"
        case .distracted: return "I get distracted"
        case .losesMotivation: return "I lose motivation"
        case .noSystem: return "I don't have a system"
        case .somethingElse: return "Something else"
        }
    }
    
    /// Personalized good news subtitle based on blocker type
    var solutionMessage: String {
        switch self {
        case .forgets:
            return "TunnelVision reminds you at your peak focus hours — so you never miss what matters."
        case .distracted:
            return "TunnelVision blocks what breaks your flow, so you stay locked in."
        case .losesMotivation:
            return "TunnelVision surfaces your vision daily — keeping your why front and center."
        case .noSystem:
            return "TunnelVision is your system. One place for focus, habits, and momentum."
        case .somethingElse:
            return "TunnelVision gives you the structure to stay consistent — whatever your challenge."
        }
    }
}

// MARK: - Momentum Gap Results

struct MomentumGapResults {
    let successfulDaysPerWeek: Double
    let weeklyBrokenCommitments: Double
    let yearlyBrokenCommitmentsRaw: Int
    let displayYearlyBrokenCommitments: Int
    let displayMonthsMissed: Int
    let yearlyReclaimableDays: Int
    let primaryBlocker: BlockerType
    
    /// True if user follows through 6-7 days (no bad news to show)
    var isHighPerformer: Bool {
        daysFollowedSelection == .sixToSeven
    }
    
    private let daysFollowedSelection: DaysFollowedThrough
    
    init(daysFollowed: DaysFollowedThrough, blocker: BlockerType) {
        daysFollowedSelection = daysFollowed
        successfulDaysPerWeek = daysFollowed.estimatedDays
        weeklyBrokenCommitments = max(0, 7 - successfulDaysPerWeek)
        
        let yearlyRaw = Int(round(weeklyBrokenCommitments * 52))
        yearlyBrokenCommitmentsRaw = yearlyRaw
        let roundedToTen = Int(round(Double(yearlyRaw) / 10.0) * 10)
        displayYearlyBrokenCommitments = roundedToTen
        displayMonthsMissed = Int(round(Double(roundedToTen) / 30.0))
        
        yearlyReclaimableDays = displayYearlyBrokenCommitments
        primaryBlocker = blocker
    }
    
    /// Formatted string for the bad news number
    var formattedYearlyLoss: String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.maximumFractionDigits = 0
        return formatter.string(from: NSNumber(value: displayYearlyBrokenCommitments)) ?? "\(displayYearlyBrokenCommitments)"
    }
    
    /// Formatted string for the good news number
    var formattedReclaimable: String {
        formattedYearlyLoss // Same number, different framing
    }
}
