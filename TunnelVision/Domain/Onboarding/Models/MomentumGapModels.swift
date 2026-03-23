import Foundation

// MARK: - Q1: Day Start Energy

enum EnergyWindow: String, CaseIterable, Identifiable {
    case morning
    case midday
    case evening
    case depends

    var id: String { rawValue }

    var title: String {
        switch self {
        case .morning: return "Morning"
        case .midday: return "Midday"
        case .evening: return "Evening"
        case .depends: return "Varies day to day"
        }
    }

    var iconName: String {
        switch self {
        case .morning: return "sun.and.horizon"
        case .midday: return "sun.max"
        case .evening: return "moon.stars"
        case .depends: return "questionmark"
        }
    }
}

// MARK: - Q2: Routine Satisfaction

enum RoutineSatisfaction: Int, CaseIterable, Identifiable {
    case chaotic = 0
    case dontFit = 1
    case inconsistent = 2
    case solid = 3
    
    var id: Int { rawValue }
    
    var title: String {
        switch self {
        case .chaotic: return "My days feel chaotic"
        case .dontFit: return "Routines don't fit my life"
        case .inconsistent: return "I start, but don't stay consistent"
        case .solid: return "I'm mostly consistent"
        }
    }

    var iconName: String {
        switch self {
        case .chaotic: return "bolt.slash"
        case .dontFit: return "puzzlepiece.extension"
        case .inconsistent: return "arrow.trianglehead.2.clockwise.rotate.90"
        case .solid: return "checkmark.seal"
        }
    }
}

// MARK: - Q3: What Gets In The Way

enum BlockerType: String, CaseIterable, Identifiable {
    case lowEnergy = "low_energy"
    case forgetting = "forgetting"
    case losingMotivation = "losing_motivation"
    case busyWorkSchedule = "busy_work_schedule"
    case tooManyThings = "too_many_things"
    case familyTime = "family_time"
    
    var id: String { rawValue }
    
    var title: String {
        switch self {
        case .lowEnergy: return "Low energy"
        case .forgetting: return "I forget to do it"
        case .losingMotivation: return "I lose motivation"
        case .busyWorkSchedule: return "Busy schedule"
        case .tooManyThings: return "Too many priorities"
        case .familyTime: return "Family responsibilities"
        }
    }

    var iconName: String {
        switch self {
        case .lowEnergy: return "battery.25"
        case .forgetting: return "questionmark.circle"
        case .losingMotivation: return "sparkles"
        case .busyWorkSchedule: return "person.3"
        case .tooManyThings: return "square.grid.2x2"
        case .familyTime: return "figure.2.and.child.holdinghands"
        }
    }
}

// MARK: - Q4: Sleep Duration

enum SleepDuration: String, CaseIterable, Identifiable {
    case underFive = "under_five"
    case fiveToSeven = "five_to_seven"
    case sevenToNine = "seven_to_nine"
    case overNine = "over_nine"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .underFive: return "Less than 5 hours"
        case .fiveToSeven: return "5 to 7 hours"
        case .sevenToNine: return "7 to 9 hours"
        case .overNine: return "More than 9 hours"
        }
    }

    var iconName: String {
        switch self {
        case .underFive: return "zzz"
        case .fiveToSeven: return "bed.double"
        case .sevenToNine: return "moon"
        case .overNine: return "sun.max"
        }
    }
}

// MARK: - Q5: Priority Focus Area

enum FocusArea: String, CaseIterable, Identifiable, Sendable {
    case exercise
    case health
    case sleep
    case learning
    case focus
    case dailyLife = "daily_life"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .health: return "Diet and food"
        case .exercise: return "Exercise and movement"
        case .focus: return "Focus and screen time"
        case .sleep: return "Sleep"
        case .learning: return "Mindfulness"
        case .dailyLife: return "Curbing addictive behaviors"
        }
    }

    var iconName: String {
        switch self {
        case .health: return "heart.fill"
        case .exercise: return "dumbbell"
        case .focus: return "brain.head.profile"
        case .sleep: return "bed.double.fill"
        case .learning: return "book.fill"
        case .dailyLife: return "square.on.square"
        }
    }
}
