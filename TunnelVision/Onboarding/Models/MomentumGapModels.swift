import Foundation

// MARK: - Q1: Routine Satisfaction

enum RoutineSatisfaction: Int, CaseIterable, Identifiable {
    case chaotic = 0
    case dontFit = 1
    case inconsistent = 2
    case solid = 3
    
    var id: Int { rawValue }
    
    var title: String {
        switch self {
        case .chaotic: return "It feels chaotic"
        case .dontFit: return "Routines don't fit me"
        case .inconsistent: return "Okay, but inconsistent"
        case .solid: return "I feel pretty solid"
        }
    }
}

// MARK: - Q2: What Gets In The Way

enum BlockerType: String, CaseIterable, Identifiable {
    case scrolling = "scrolling"
    case motivation = "motivation"
    case othersFirst = "others_first"
    case paralysis = "paralysis"
    
    var id: String { rawValue }
    
    var title: String {
        switch self {
        case .scrolling: return "Scrolling"
        case .motivation: return "I lose motivation"
        case .othersFirst: return "I put others first"
        case .paralysis: return "Paralysis by analysis"
        }
    }
}
