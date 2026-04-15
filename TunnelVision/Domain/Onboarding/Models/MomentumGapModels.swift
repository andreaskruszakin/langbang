import Foundation

// MARK: - Q0: Age Range

enum AgeRange: String, CaseIterable, Identifiable, Sendable {
    case under18 = "under_18"
    case eighteenToTwentyFour = "18_24"
    case twentyFiveToThirtyFour = "25_34"
    case thirtyFiveToFortyFour = "35_44"
    case fortyFiveToFiftyFour = "45_54"
    case fiftyFivePlus = "55_plus"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .under18: return "Under 18"
        case .eighteenToTwentyFour: return "18–24"
        case .twentyFiveToThirtyFour: return "25–34"
        case .thirtyFiveToFortyFour: return "35–44"
        case .fortyFiveToFiftyFour: return "45–54"
        case .fiftyFivePlus: return "55+"
        }
    }

    var iconName: String? { nil }
}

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

// MARK: - Q3: Daily Screen Time

enum ScreenTimeRange: String, CaseIterable, Identifiable, Sendable {
    case underOneHour = "under_one_hour"
    case oneToThreeHours = "one_to_three_hours"
    case threeToFourHours = "three_to_four_hours"
    case fourToFiveHours = "four_to_five_hours"
    case fiveToSevenHours = "five_to_seven_hours"
    case moreThanSevenHours = "more_than_seven_hours"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .underOneHour: return "Under 1 hour"
        case .oneToThreeHours: return "1–3 hours"
        case .threeToFourHours: return "3–4 hours"
        case .fourToFiveHours: return "4–5 hours"
        case .fiveToSevenHours: return "5–7 hours"
        case .moreThanSevenHours: return "More than 7 hours"
        }
    }

    var iconName: String? { nil }

    var personalizationTitle: String {
        switch self {
        case .underOneHour: return "low screen time"
        case .oneToThreeHours: return "light screen time"
        case .threeToFourHours: return "moderate screen time"
        case .fourToFiveHours: return "higher screen time"
        case .fiveToSevenHours: return "heavy screen time"
        case .moreThanSevenHours: return "very heavy screen time"
        }
    }
}

// MARK: - Q4: Habit To Change

enum HabitChangeOption: String, CaseIterable, Identifiable, Sendable, Hashable {
    case usingPhoneDuringMeals = "using_phone_during_meals"
    case notStickingToGoals = "not_sticking_to_goals"
    case feelingAnxiousOrStressed = "feeling_anxious_or_stressed"
    case usingPhoneWhileDriving = "using_phone_while_driving"
    case mindlessScrolling = "mindless_scrolling"
    case constantlyCheckingPhone = "constantly_checking_phone"
    case scrollingFirstThingInMorning = "scrolling_first_thing_in_morning"
    case usingPhoneInBed = "using_phone_in_bed"
    case interruptingMyWork = "interrupting_my_work"
    case ignoringPeopleAroundYou = "ignoring_people_around_you"
    case feelingBadAfterUsingPhone = "feeling_bad_after_using_phone"
    case other = "other"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .usingPhoneDuringMeals: return "Using phone during meals"
        case .notStickingToGoals: return "Not sticking to my goals"
        case .feelingAnxiousOrStressed: return "Feeling anxious or stressed"
        case .usingPhoneWhileDriving: return "Using the phone while driving"
        case .mindlessScrolling: return "Mindless scrolling"
        case .constantlyCheckingPhone: return "Constantly checking on my phone"
        case .scrollingFirstThingInMorning: return "Scrolling first thing in morning"
        case .usingPhoneInBed: return "Using my phone in bed"
        case .interruptingMyWork: return "Interrupting my work"
        case .ignoringPeopleAroundYou: return "Ignoring people around you"
        case .feelingBadAfterUsingPhone: return "Feeling bad after using my phone"
        case .other: return "Other..."
        }
    }

    var iconName: String {
        switch self {
        case .usingPhoneDuringMeals: return "fork.knife"
        case .notStickingToGoals: return "flag.circle"
        case .feelingAnxiousOrStressed: return "figure.mind.and.body"
        case .usingPhoneWhileDriving: return "steeringwheel"
        case .mindlessScrolling: return "arrow.up.and.down.circle"
        case .constantlyCheckingPhone: return "iphone.radiowaves.left.and.right"
        case .scrollingFirstThingInMorning: return "sunrise"
        case .usingPhoneInBed: return "bed.double"
        case .interruptingMyWork: return "desktopcomputer"
        case .ignoringPeopleAroundYou: return "person.2"
        case .feelingBadAfterUsingPhone: return "exclamationmark.bubble"
        case .other: return "ellipsis.circle"
        }
    }

    var mappedFocusAreas: Set<FocusArea> {
        switch self {
        case .usingPhoneDuringMeals:
            return [.health, .dailyLife]
        case .notStickingToGoals:
            return [.dailyLife]
        case .feelingAnxiousOrStressed:
            return [.learning, .sleep]
        case .usingPhoneWhileDriving:
            return [.dailyLife]
        case .mindlessScrolling:
            return [.focus]
        case .constantlyCheckingPhone:
            return [.focus]
        case .scrollingFirstThingInMorning:
            return [.focus, .dailyLife]
        case .usingPhoneInBed:
            return [.sleep]
        case .interruptingMyWork:
            return [.focus]
        case .ignoringPeopleAroundYou:
            return [.dailyLife]
        case .feelingBadAfterUsingPhone:
            return [.learning, .dailyLife]
        case .other:
            return [.focus]
        }
    }

    static func derivedFocusAreas(from selections: Set<HabitChangeOption>) -> Set<FocusArea> {
        let mapped = selections.reduce(into: Set<FocusArea>()) { partialResult, option in
            partialResult.formUnion(option.mappedFocusAreas)
        }
        return mapped.isEmpty ? [.focus] : mapped
    }
}

// MARK: - Legacy Q3: What Gets In The Way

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
