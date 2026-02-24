import Foundation

/// Reusable chip payload used by onboarding recommendation surfaces.
struct OnboardingChipSuggestion: Equatable, Sendable {
    let emoji: String
    let name: String
}

/// Pure recommendation logic for onboarding goals and starter habits.
/// Goal screen uses a 22-item catalog and returns the top-ranked 10-13 chips.
/// Starter habit screen uses a 30-item catalog and returns the top-ranked 10-13 chips.
enum OnboardingRecommendations {
    static func goalChips(
        from profile: OnboardingAnswerProfile,
        limit: Int = 13
    ) -> [OnboardingChipSuggestion] {
        var ranked: [OnboardingChipSuggestion] = []
        var seen: Set<String> = []

        append(goalBoosts(for: profile.focusAreas), to: &ranked, seen: &seen)
        append(goalBoosts(for: profile.blockers), to: &ranked, seen: &seen)
        append(goalBoosts(for: profile.routineSatisfaction), to: &ranked, seen: &seen)
        append(goalBoosts(for: profile.energyWindow), to: &ranked, seen: &seen)
        append(goalBoosts(for: profile.sleepDuration), to: &ranked, seen: &seen)
        append(fallbackGoals, to: &ranked, seen: &seen)

        return Array(ranked.prefix(max(1, limit)))
    }

    static func starterHabitChips(
        for selectedVision: String?,
        answerProfile profile: OnboardingAnswerProfile,
        limit: Int = 13
    ) -> [OnboardingChipSuggestion] {
        var ranked: [OnboardingChipSuggestion] = []
        var seen: Set<String> = []

        append(visionAnchoredHabits(for: selectedVision), to: &ranked, seen: &seen)
        append(habitBoosts(for: profile.focusAreas), to: &ranked, seen: &seen)
        append(habitBoosts(for: profile.blockers), to: &ranked, seen: &seen)
        append(habitBoosts(for: profile.routineSatisfaction), to: &ranked, seen: &seen)
        append(habitBoosts(for: profile.energyWindow), to: &ranked, seen: &seen)
        append(habitBoosts(for: profile.sleepDuration), to: &ranked, seen: &seen)
        append(fallbackHabits, to: &ranked, seen: &seen)

        return Array(ranked.prefix(max(1, limit)))
    }

    // MARK: - Goal Ranking

    private static func goalBoosts(for focusAreas: Set<FocusArea>) -> [OnboardingChipSuggestion] {
        var boosts: [OnboardingChipSuggestion] = []
        for focusArea in FocusArea.allCases where focusAreas.contains(focusArea) {
            switch focusArea {
            case .health:
                boosts += [.peakHealth, .loseWeight, .eatClean, .dailyWellness, .getFit]
            case .exercise:
                boosts += [.getFit, .runMarathon, .peakHealth, .loseWeight]
            case .focus:
                boosts += [.beProductive, .screenDetox, .careerGrowth, .learnSkills]
            case .sleep:
                boosts += [.sleepBetter, .morningPerson, .dailyWellness, .beatStress]
            case .learning:
                boosts += [.learnSkills, .readMore, .careerGrowth, .creativeProjects]
            case .dailyLife:
                boosts += [.stayConsistent, .beBetter, .dailyWellness, .morningPerson]
            }
        }
        return boosts
    }

    private static func goalBoosts(for blockers: Set<BlockerType>) -> [OnboardingChipSuggestion] {
        var boosts: [OnboardingChipSuggestion] = []
        for blocker in BlockerType.allCases where blockers.contains(blocker) {
            switch blocker {
            case .lowEnergy:
                boosts += [.sleepBetter, .dailyWellness, .eatClean, .peakHealth]
            case .forgetting:
                boosts += [.stayConsistent, .beProductive, .morningPerson]
            case .losingMotivation:
                boosts += [.stayConsistent, .beBetter, .beatStress, .mentalHealth]
            case .busyWorkSchedule:
                boosts += [.beProductive, .careerGrowth, .screenDetox]
            case .tooManyThings:
                boosts += [.stayConsistent, .beProductive, .beBetter]
            case .familyTime:
                boosts += [.relationships, .dailyWellness, .beatStress]
            }
        }
        return boosts
    }

    private static func goalBoosts(for routineSatisfaction: RoutineSatisfaction?) -> [OnboardingChipSuggestion] {
        guard let routineSatisfaction else { return [] }

        switch routineSatisfaction {
        case .chaotic:
            return [.stayConsistent, .dailyWellness, .sleepBetter, .morningPerson, .beBetter]
        case .dontFit:
            return [.morningPerson, .beatStress, .screenDetox, .beProductive, .stayConsistent]
        case .inconsistent:
            return [.stayConsistent, .beBetter, .getFit, .readMore, .eatClean]
        case .solid:
            return [.startBusiness, .peakHealth, .buildWealth, .runMarathon, .careerGrowth]
        }
    }

    private static func goalBoosts(for energyWindow: EnergyWindow?) -> [OnboardingChipSuggestion] {
        guard let energyWindow else { return [] }

        switch energyWindow {
        case .morning:
            return [.morningPerson, .beProductive, .getFit]
        case .midday:
            return [.careerGrowth, .learnSkills, .beProductive]
        case .evening:
            return [.creativeProjects, .beatStress, .readMore]
        case .depends:
            return [.stayConsistent, .dailyWellness]
        }
    }

    private static func goalBoosts(for sleepDuration: SleepDuration?) -> [OnboardingChipSuggestion] {
        guard let sleepDuration else { return [] }

        switch sleepDuration {
        case .underFive:
            return [.sleepBetter, .dailyWellness, .beatStress]
        case .fiveToSeven:
            return [.sleepBetter, .dailyWellness]
        case .sevenToNine:
            return [.peakHealth, .runMarathon]
        case .overNine:
            return [.beProductive, .getFit]
        }
    }

    // MARK: - Habit Ranking

    private static func habitBoosts(for focusAreas: Set<FocusArea>) -> [OnboardingChipSuggestion] {
        var boosts: [OnboardingChipSuggestion] = []
        for focusArea in FocusArea.allCases where focusAreas.contains(focusArea) {
            switch focusArea {
            case .health:
                boosts += [.eatHealthy, .drinkWater, .mealPrep, .noJunkFood, .stretch]
            case .exercise:
                boosts += [.exercise, .strengthTraining, .tenKSteps, .walk, .stretch]
            case .focus:
                boosts += [.deepWork, .planTomorrow, .screenOff, .noSocialMedia, .weeklyReview]
            case .sleep:
                boosts += [.sleepEarlier, .windDown, .screenOff, .breathwork, .morningRoutine]
            case .learning:
                boosts += [.learnDaily, .read, .deepWork, .journal]
            case .dailyLife:
                boosts += [.morningRoutine, .planTomorrow, .weeklyReview, .tidySpace, .gratitude]
            }
        }
        return boosts
    }

    private static func habitBoosts(for blockers: Set<BlockerType>) -> [OnboardingChipSuggestion] {
        var boosts: [OnboardingChipSuggestion] = []
        for blocker in BlockerType.allCases where blockers.contains(blocker) {
            switch blocker {
            case .lowEnergy:
                boosts += [.sleepEarlier, .morningRoutine, .coldShower, .goOutside, .stretch]
            case .forgetting:
                boosts += [.planTomorrow, .morningRoutine, .weeklyReview, .journal]
            case .losingMotivation:
                boosts += [.gratitude, .affirmations, .journal, .tenKSteps]
            case .busyWorkSchedule:
                boosts += [.deepWork, .planTomorrow, .screenOff, .weeklyReview]
            case .tooManyThings:
                boosts += [.planTomorrow, .weeklyReview, .tidySpace, .deepWork]
            case .familyTime:
                boosts += [.callSomeone, .morningRoutine, .windDown, .mealPrep]
            }
        }
        return boosts
    }

    private static func habitBoosts(for routineSatisfaction: RoutineSatisfaction?) -> [OnboardingChipSuggestion] {
        guard let routineSatisfaction else { return [] }

        switch routineSatisfaction {
        case .chaotic:
            return [.planTomorrow, .morningRoutine, .tidySpace, .journal, .gratitude]
        case .dontFit:
            return [.morningRoutine, .weeklyReview, .screenOff, .windDown]
        case .inconsistent:
            return [.planTomorrow, .tenKSteps, .read, .eatHealthy, .gratitude]
        case .solid:
            return [.deepWork, .exercise, .learnDaily, .weeklyReview, .strengthTraining]
        }
    }

    private static func habitBoosts(for energyWindow: EnergyWindow?) -> [OnboardingChipSuggestion] {
        guard let energyWindow else { return [] }

        switch energyWindow {
        case .morning:
            return [.morningRoutine, .coldShower, .exercise, .deepWork]
        case .midday:
            return [.walk, .deepWork, .planTomorrow]
        case .evening:
            return [.windDown, .journal, .meditate, .read]
        case .depends:
            return [.weeklyReview, .planTomorrow, .tidySpace]
        }
    }

    private static func habitBoosts(for sleepDuration: SleepDuration?) -> [OnboardingChipSuggestion] {
        guard let sleepDuration else { return [] }

        switch sleepDuration {
        case .underFive:
            return [.sleepEarlier, .windDown, .screenOff, .breathwork]
        case .fiveToSeven:
            return [.sleepEarlier, .windDown, .morningRoutine]
        case .sevenToNine:
            return [.exercise, .deepWork, .learnDaily]
        case .overNine:
            return [.exercise, .goOutside, .deepWork]
        }
    }

    // MARK: - Vision Anchoring

    private static func visionAnchoredHabits(for selectedVision: String?) -> [OnboardingChipSuggestion] {
        guard let selectedVision else { return fallbackHabits }

        let key = normalized(selectedVision)
        if let mapped = visionHabitMap[key] {
            return mapped
        }

        if key.contains("fitness") || key.contains("fit") || key.contains("muscle") {
            return [.exercise, .strengthTraining, .tenKSteps, .stretch, .walk]
        }
        if key.contains("sleep") {
            return [.sleepEarlier, .windDown, .screenOff, .breathwork, .morningRoutine]
        }
        if key.contains("career") || key.contains("business") || key.contains("hustle") {
            return [.deepWork, .planTomorrow, .learnDaily, .weeklyReview, .noSocialMedia]
        }
        if key.contains("money") || key.contains("wealth") || key.contains("save") {
            return [.trackSpending, .planTomorrow, .weeklyReview, .mealPrep, .noJunkFood]
        }

        return fallbackHabits
    }

    private static func normalized(_ value: String) -> String {
        value
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            .lowercased()
    }

    private static func append(
        _ suggestions: [OnboardingChipSuggestion],
        to ranked: inout [OnboardingChipSuggestion],
        seen: inout Set<String>
    ) {
        for suggestion in suggestions {
            let key = normalized(suggestion.name)
            guard !seen.contains(key) else { continue }
            seen.insert(key)
            ranked.append(suggestion)
        }
    }
}

private extension OnboardingChipSuggestion {
    // MARK: - 22 Vision Chips
    static let getFit = OnboardingChipSuggestion(emoji: "💪", name: "Get Fit")
    static let peakHealth = OnboardingChipSuggestion(emoji: "🏆", name: "Peak Health")
    static let careerGrowth = OnboardingChipSuggestion(emoji: "📈", name: "Career Growth")
    static let buildWealth = OnboardingChipSuggestion(emoji: "💰", name: "Build Wealth")
    static let startBusiness = OnboardingChipSuggestion(emoji: "🚀", name: "Start Business")
    static let beBetter = OnboardingChipSuggestion(emoji: "✨", name: "Be Better")
    static let learnSkills = OnboardingChipSuggestion(emoji: "📚", name: "Learn Skills")
    static let mentalHealth = OnboardingChipSuggestion(emoji: "🧠", name: "Mental Health")
    static let relationships = OnboardingChipSuggestion(emoji: "❤️", name: "Relationships")
    static let beProductive = OnboardingChipSuggestion(emoji: "🎯", name: "Be Productive")
    static let creativeProjects = OnboardingChipSuggestion(emoji: "🎨", name: "Creative Projects")
    static let dailyWellness = OnboardingChipSuggestion(emoji: "🌸", name: "Daily Wellness")
    static let runMarathon = OnboardingChipSuggestion(emoji: "🏃", name: "Run Marathon")
    static let sleepBetter = OnboardingChipSuggestion(emoji: "😴", name: "Sleep Better")
    static let loseWeight = OnboardingChipSuggestion(emoji: "⚖️", name: "Lose Weight")
    static let beatStress = OnboardingChipSuggestion(emoji: "🧘", name: "Beat Stress")
    static let morningPerson = OnboardingChipSuggestion(emoji: "🌅", name: "Morning Person")
    static let screenDetox = OnboardingChipSuggestion(emoji: "📵", name: "Screen Detox")
    static let stayConsistent = OnboardingChipSuggestion(emoji: "🔁", name: "Stay Consistent")
    static let saveMore = OnboardingChipSuggestion(emoji: "🏦", name: "Save More")
    static let readMore = OnboardingChipSuggestion(emoji: "📖", name: "Expand Knowledge")
    static let eatClean = OnboardingChipSuggestion(emoji: "🥗", name: "Eat Clean")

    // MARK: - 30 Habit Chips
    static let drinkWater = OnboardingChipSuggestion(emoji: "💧", name: "Drink Water")
    static let journal = OnboardingChipSuggestion(emoji: "📝", name: "Journal")
    static let exercise = OnboardingChipSuggestion(emoji: "🏃", name: "Exercise")
    static let read = OnboardingChipSuggestion(emoji: "📚", name: "Read")
    static let meditate = OnboardingChipSuggestion(emoji: "🧘", name: "Meditate")
    static let walk = OnboardingChipSuggestion(emoji: "🚶", name: "Walk")
    static let sleepEarlier = OnboardingChipSuggestion(emoji: "🛏️", name: "Sleep Earlier")
    static let eatHealthy = OnboardingChipSuggestion(emoji: "🍎", name: "Eat Healthy")
    static let noSocialMedia = OnboardingChipSuggestion(emoji: "📵", name: "No Social Media")
    static let deepWork = OnboardingChipSuggestion(emoji: "🧠", name: "Deep Work")
    static let planTomorrow = OnboardingChipSuggestion(emoji: "📅", name: "Plan Tomorrow")
    static let strengthTraining = OnboardingChipSuggestion(emoji: "🏋️", name: "Strength Training")
    static let gratitude = OnboardingChipSuggestion(emoji: "🙏", name: "Gratitude")
    static let morningRoutine = OnboardingChipSuggestion(emoji: "🌅", name: "Morning Routine")
    static let stretch = OnboardingChipSuggestion(emoji: "🤸", name: "Stretch")
    static let breathwork = OnboardingChipSuggestion(emoji: "🌬️", name: "Breathwork")
    static let coldShower = OnboardingChipSuggestion(emoji: "🚿", name: "Cold Shower")
    static let windDown = OnboardingChipSuggestion(emoji: "🌙", name: "Wind Down")
    static let screenOff = OnboardingChipSuggestion(emoji: "📴", name: "Screen Off")
    static let goOutside = OnboardingChipSuggestion(emoji: "🌿", name: "Go Outside")
    static let trackSpending = OnboardingChipSuggestion(emoji: "💸", name: "Track Spending")
    static let mealPrep = OnboardingChipSuggestion(emoji: "🥗", name: "Meal Prep")
    static let noJunkFood = OnboardingChipSuggestion(emoji: "🚫", name: "No Junk Food")
    static let weeklyReview = OnboardingChipSuggestion(emoji: "📋", name: "Weekly Review")
    static let tenKSteps = OnboardingChipSuggestion(emoji: "👟", name: "10K Steps")
    static let learnDaily = OnboardingChipSuggestion(emoji: "🎓", name: "Learn Daily")
    static let callSomeone = OnboardingChipSuggestion(emoji: "📞", name: "Call Someone")
    static let tidySpace = OnboardingChipSuggestion(emoji: "🧹", name: "Tidy Space")
    static let noAlcohol = OnboardingChipSuggestion(emoji: "🚱", name: "No Alcohol")
    static let affirmations = OnboardingChipSuggestion(emoji: "💬", name: "Affirmations")
}

private extension OnboardingRecommendations {
    // MARK: - 22 Vision Fallback Catalog
    static let fallbackGoals: [OnboardingChipSuggestion] = [
        .getFit,
        .peakHealth,
        .careerGrowth,
        .buildWealth,
        .startBusiness,
        .beBetter,
        .learnSkills,
        .mentalHealth,
        .relationships,
        .beProductive,
        .creativeProjects,
        .dailyWellness,
        .runMarathon,
        .sleepBetter,
        .loseWeight,
        .beatStress,
        .morningPerson,
        .screenDetox,
        .stayConsistent,
        .saveMore,
        .readMore,
        .eatClean
    ]

    // MARK: - 30 Habit Fallback Catalog
    static let fallbackHabits: [OnboardingChipSuggestion] = [
        .drinkWater,
        .journal,
        .exercise,
        .read,
        .meditate,
        .walk,
        .sleepEarlier,
        .eatHealthy,
        .noSocialMedia,
        .deepWork,
        .planTomorrow,
        .strengthTraining,
        .gratitude,
        .morningRoutine,
        .stretch,
        .breathwork,
        .coldShower,
        .windDown,
        .screenOff,
        .goOutside,
        .trackSpending,
        .mealPrep,
        .noJunkFood,
        .weeklyReview,
        .tenKSteps,
        .learnDaily,
        .callSomeone,
        .tidySpace,
        .noAlcohol,
        .affirmations
    ]

    // MARK: - Vision -> Habit Anchors
    static let visionHabitMap: [String: [OnboardingChipSuggestion]] = [
        "get fit": [.exercise, .strengthTraining, .tenKSteps, .stretch, .walk, .coldShower],
        "peak health": [.exercise, .eatHealthy, .drinkWater, .sleepEarlier, .stretch, .breathwork, .noJunkFood],
        "career growth": [.deepWork, .learnDaily, .weeklyReview, .planTomorrow, .read, .noSocialMedia],
        "build wealth": [.trackSpending, .planTomorrow, .deepWork, .learnDaily, .weeklyReview, .noJunkFood],
        "financial freedom": [.trackSpending, .planTomorrow, .deepWork, .learnDaily, .weeklyReview, .noJunkFood],
        "start business": [.deepWork, .planTomorrow, .learnDaily, .weeklyReview, .trackSpending, .noSocialMedia],
        "side hustle": [.deepWork, .planTomorrow, .learnDaily, .weeklyReview, .trackSpending, .noSocialMedia],
        "be better": [.gratitude, .journal, .affirmations, .meditate, .learnDaily, .tidySpace],
        "better me": [.gratitude, .journal, .affirmations, .meditate, .learnDaily, .tidySpace],
        "learn skills": [.learnDaily, .read, .deepWork, .planTomorrow, .journal, .weeklyReview],
        "daily learning": [.learnDaily, .read, .deepWork, .planTomorrow, .journal, .weeklyReview],
        "mental health": [.journal, .meditate, .gratitude, .breathwork, .affirmations, .goOutside, .callSomeone],
        "relationships": [.callSomeone, .gratitude, .journal, .goOutside, .affirmations, .tidySpace],
        "strong relationships": [.callSomeone, .gratitude, .journal, .goOutside, .affirmations, .tidySpace],
        "social life": [.callSomeone, .gratitude, .journal, .goOutside, .affirmations, .tidySpace],
        "be productive": [.deepWork, .planTomorrow, .noSocialMedia, .screenOff, .morningRoutine, .weeklyReview],
        "productive days": [.deepWork, .planTomorrow, .noSocialMedia, .screenOff, .morningRoutine, .weeklyReview],
        "creative projects": [.deepWork, .journal, .morningRoutine, .noSocialMedia, .breathwork, .screenOff],
        "daily wellness": [.morningRoutine, .drinkWater, .stretch, .meditate, .goOutside, .windDown],
        "balanced life": [.morningRoutine, .drinkWater, .stretch, .meditate, .goOutside, .windDown],
        "run marathon": [.exercise, .tenKSteps, .stretch, .sleepEarlier, .mealPrep, .coldShower],
        "sleep better": [.sleepEarlier, .windDown, .screenOff, .breathwork, .morningRoutine, .noSocialMedia],
        "lose weight": [.tenKSteps, .eatHealthy, .noJunkFood, .mealPrep, .walk, .exercise, .drinkWater],
        "beat stress": [.meditate, .breathwork, .journal, .goOutside, .walk, .gratitude, .windDown],
        "stress-free": [.meditate, .breathwork, .journal, .goOutside, .walk, .gratitude, .windDown],
        "morning person": [.morningRoutine, .sleepEarlier, .windDown, .stretch, .breathwork, .coldShower],
        "morning routine": [.morningRoutine, .sleepEarlier, .windDown, .stretch, .breathwork, .coldShower],
        "screen detox": [.screenOff, .noSocialMedia, .goOutside, .read, .deepWork, .windDown],
        "stay consistent": [.planTomorrow, .morningRoutine, .weeklyReview, .journal, .tidySpace, .gratitude],
        "be organized": [.planTomorrow, .morningRoutine, .weeklyReview, .journal, .tidySpace, .gratitude],
        "save more": [.trackSpending, .planTomorrow, .noJunkFood, .mealPrep, .weeklyReview, .learnDaily],
        "expand knowledge": [.read, .screenOff, .windDown, .planTomorrow, .learnDaily, .noSocialMedia],
        "read more": [.read, .screenOff, .windDown, .planTomorrow, .learnDaily, .noSocialMedia],
        "eat clean": [.mealPrep, .eatHealthy, .noJunkFood, .drinkWater, .learnDaily, .goOutside]
    ]
}
