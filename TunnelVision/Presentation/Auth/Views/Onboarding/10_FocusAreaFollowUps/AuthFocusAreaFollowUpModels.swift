import Foundation

struct AuthFocusAreaFollowUpSessionState: Equatable, Sendable {
    var currentStepIndex: Int = 0
    var exerciseGoals: Set<ExerciseGoalOption> = []
    var dietGoals: Set<DietNutritionGoalOption> = []
    var sleepChallenges: Set<SleepChallengeOption> = []
    var mindfulnessTechnique: MindfulnessTechniqueOption?
    var focusGoal: FocusScreenGoalOption?
    var addictiveBehaviors: Set<AddictiveBehaviorOption> = []
}

enum ExerciseGoalOption: String, CaseIterable, Identifiable, Sendable {
    case buildMuscle
    case cardioHealth
    case flexibility
    case improvePosture
    case loseFat
    case moveMore

    var id: String { rawValue }

    var title: String {
        switch self {
        case .buildMuscle: return "Build muscle and strength"
        case .cardioHealth: return "Cardiovascular health"
        case .flexibility: return "Flexibility & mobility"
        case .improvePosture: return "Improve posture"
        case .loseFat: return "Lose fat"
        case .moveMore: return "Move more during the day"
        }
    }
}

enum DietNutritionGoalOption: String, CaseIterable, Identifiable, Sendable {
    case fewerCalories
    case lessSugar
    case moreProtein
    case wholeFoods
    case bloodGlucose
    case hydrated

    var id: String { rawValue }

    var title: String {
        switch self {
        case .fewerCalories: return "Eat fewer calories"
        case .lessSugar: return "Eat less sugar"
        case .moreProtein: return "Eat more protein"
        case .wholeFoods: return "Eat more whole foods"
        case .bloodGlucose: return "Manage blood-glucose spikes"
        case .hydrated: return "Stay well-hydrated"
        }
    }
}

enum SleepChallengeOption: String, CaseIterable, Identifiable, Sendable {
    case bedTooLate
    case troubleFallingAsleep
    case wakeAtNight
    case wakeTooEarly
    case stillTired
    case unsure

    var id: String { rawValue }

    var title: String {
        switch self {
        case .bedTooLate: return "Get in bed too late"
        case .troubleFallingAsleep: return "Trouble falling asleep"
        case .wakeAtNight: return "Wake during the night"
        case .wakeTooEarly: return "Wake too early"
        case .stillTired: return "Sleep \"enough\", still tired"
        case .unsure: return "Other or not sure"
        }
    }
}

enum MindfulnessTechniqueOption: String, CaseIterable, Identifiable, Sendable {
    case meditation
    case breathwork
    case journaling
    case yoga
    case other

    var id: String { rawValue }

    var title: String {
        switch self {
        case .meditation: return "Meditation"
        case .breathwork: return "Breathwork"
        case .journaling: return "Journaling"
        case .yoga: return "Yoga"
        case .other: return "Other"
        }
    }
}

enum FocusScreenGoalOption: String, CaseIterable, Identifiable, Sendable {
    case reduceSocialMedia
    case deepWork
    case lessPhoneTethered
    case unsure

    var id: String { rawValue }

    var title: String {
        switch self {
        case .reduceSocialMedia: return "Reduce social media usage"
        case .deepWork: return "Improve deep work capacity"
        case .lessPhoneTethered: return "Feel less tethered to my phone"
        case .unsure: return "Other or not sure"
        }
    }
}

enum AddictiveBehaviorOption: String, CaseIterable, Identifiable, Sendable {
    case socialMedia
    case sugar
    case alcohol
    case nicotine
    case gaming
    case pornography

    var id: String { rawValue }

    var title: String {
        switch self {
        case .socialMedia: return "Social media"
        case .sugar: return "Sugar"
        case .alcohol: return "Alcohol"
        case .nicotine: return "Nicotine"
        case .gaming: return "Gaming"
        case .pornography: return "Pornography"
        }
    }
}
