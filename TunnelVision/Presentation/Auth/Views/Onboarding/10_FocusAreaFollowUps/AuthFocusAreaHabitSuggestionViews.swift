import SwiftUI

/// Habit suggestion screens for focus-area follow-ups.
/// Uses the same row/metric components as NewHabitDiscoverySheet.
/// The real auth flow routes through these after username.

// MARK: - Exercise

struct ExerciseHabitSuggestionsView: View {
    let factory: PresentationDependencyFactory
    var selectedGoals: Set<ExerciseGoalOption> = []
    var onSelectHabit: (AuthFocusAreaHabitSuggestion) -> Void = { _ in }
    var onSkip: () -> Void = {}

    private var defaults: [AuthFocusAreaHabitSuggestion] {
        [
            .item("50 Pushups", emoji: "💪"),
            .item("Body weight workout", emoji: "🏋️"),
            .item("1 minute plank before coffee", emoji: "🪵")
        ]
    }

    private var catalog: [AuthFocusAreaHabitSuggestion] {
        [
            .item("50 Pushups", emoji: "💪"),
            .item("Body weight workout", emoji: "🏋️"),
            .item("1 minute plank before coffee", emoji: "🪵"),
            .item("Stretch for 5 minutes", emoji: "🤸"),
            .item("Walk 5 000 steps", emoji: "🚶", metrics: [.healthData("Health Data")]),
            .item("Workout 15 minutes", emoji: "🏃"),
            .item("50 Body weight squats", emoji: "🦵"),
            .item("Bike 3 miles", emoji: "🚴", metrics: [.healthData("Health Data")]),
            .item("Burn 500 active calories", emoji: "🔥", metrics: [.healthData("Health Data")]),
            .item("Climb 10 flights of stairs", emoji: "🪜", metrics: [.healthData("Health Data")]),
            .item("Desk stretches", emoji: "🧘"),
            .item("Foam roll for 5 minutes", emoji: "🌀"),
            .item("Mobility routine", emoji: "🤸"),
            .item("Plank for 1 minute", emoji: "🪵"),
            .item("Posture routine", emoji: "🧍"),
            .item("Row 2 000 meters", emoji: "🚣", metrics: [.healthData("Health Data")]),
            .item("Run 1 mile", emoji: "🏃", metrics: [.healthData("Health Data")]),
            .item("Stand every hour", emoji: "🧍", metrics: [.healthData("Health Data")]),
            .item("Sun salutations", emoji: "☀️"),
            .item("Swim", emoji: "🏊", metrics: [.healthData("Health Data")]),
            .item("Walk a lap after each meal", emoji: "🚶"),
            .item("Yoga for 10 minutes", emoji: "🧘"),
            .item("Zone 2 cardio for 15 minutes", emoji: "🫀"),
            .item("Custom habit", emoji: "🖼️", createsCustomDraft: true)
        ]
    }

    private var recommendedFromAnswers: [AuthFocusAreaHabitSuggestion] {
        ExerciseGoalOption.allCases
            .filter { selectedGoals.contains($0) }
            .flatMap { goal in
                switch goal {
                case .buildMuscle:
                    return catalog.suggestions(
                        titled: ["50 Pushups", "Body weight workout", "50 Body weight squats"]
                    )
                case .cardioHealth:
                    return catalog.suggestions(
                        titled: ["Zone 2 cardio for 15 minutes", "Run 1 mile", "Bike 3 miles"]
                    )
                case .flexibility:
                    return catalog.suggestions(
                        titled: ["Stretch for 5 minutes", "Mobility routine", "Yoga for 10 minutes"]
                    )
                case .improvePosture:
                    return catalog.suggestions(
                        titled: ["Posture routine", "Desk stretches", "Stand every hour"]
                    )
                case .loseFat:
                    return catalog.suggestions(
                        titled: ["Burn 500 active calories", "Zone 2 cardio for 15 minutes", "Walk a lap after each meal"]
                    )
                case .moveMore:
                    return catalog.suggestions(
                        titled: ["Walk 5 000 steps", "Stand every hour", "Climb 10 flights of stairs"]
                    )
                }
            }
            .uniqueByID()
    }

    var body: some View {
        let recommended = recommendedFromAnswers.isEmpty ? defaults : recommendedFromAnswers
        AuthFocusAreaHabitSuggestionScreen(
            factory: factory,
            focusArea: .exercise,
            discoveryCategory: .exerciseMovement,
            categoryTitle: "Exercise and movement",
            categoryColor: Color(red: 0.69, green: 0.91, blue: 0.16),
            recommended: recommended,
            moreOptions: catalog.removing(recommended),
            onSelectHabit: onSelectHabit,
            onSkip: onSkip
        )
    }
}

// MARK: - Diet

struct DietHabitSuggestionsView: View {
    let factory: PresentationDependencyFactory
    var selectedGoals: Set<DietNutritionGoalOption> = []
    var onSelectHabit: (AuthFocusAreaHabitSuggestion) -> Void = { _ in }
    var onSkip: () -> Void = {}

    private var defaults: [AuthFocusAreaHabitSuggestion] {
        [
            .item("Track calories at dinner", emoji: "🧾"),
            .item("Pause 10 minutes before having seconds", emoji: "✋"),
            .item("No food after 6pm", emoji: "🚫")
        ]
    }

    private var catalog: [AuthFocusAreaHabitSuggestion] {
        defaults + [
            .item("Drink 8 glasses of water", emoji: "💧", metrics: [.healthData("Health Data")]),
            .item("Hydrate before coffee", emoji: "💧"),
            .item("Add Greek yogurt snack", emoji: "🥣"),
            .item("Choose water over soda", emoji: "🥤"),
            .item("Cook dinner", emoji: "🍽️"),
            .item("Don't eat naked carbs", emoji: "⬡"),
            .item("Don't overeat", emoji: "✋"),
            .item("Drink one glass of milk", emoji: "🥛"),
            .item("Eat a high protein breakfast", emoji: "🍳"),
            .item("Eat salad for lunch", emoji: "🥕"),
            .item("Have a protein shake", emoji: "🥤"),
            .item("No processed snacks", emoji: "🚫"),
            .item("No sugary drinks", emoji: "🚫"),
            .item("Plan tomorrow's meals", emoji: "🍽️"),
            .item("Read all food labels", emoji: "🧾"),
            .item("Refill water bottle 4x", emoji: "💧"),
            .item("Skip one dessert", emoji: "⏭"),
            .item("Skip one snack", emoji: "⏭"),
            .item("Substitute one treat with fruit", emoji: "🔁"),
            .item("Take a 5 minute walk after lunch", emoji: "🚶"),
            .item("Take vitamins", emoji: "💊"),
            .item("Urge surf one sugar craving", emoji: "🌊"),
            .item("Custom habit", emoji: "🖼️", createsCustomDraft: true)
        ]
    }

    private var recommendedFromAnswers: [AuthFocusAreaHabitSuggestion] {
        DietNutritionGoalOption.allCases
            .filter { selectedGoals.contains($0) }
            .flatMap { goal in
                switch goal {
                case .fewerCalories:
                    return catalog.suggestions(
                        titled: ["Track calories at dinner", "Pause 10 minutes before having seconds", "Take a 5 minute walk after lunch"]
                    )
                case .lessSugar:
                    return catalog.suggestions(
                        titled: ["No sugary drinks", "Skip one dessert", "Urge surf one sugar craving"]
                    )
                case .moreProtein:
                    return catalog.suggestions(
                        titled: ["Eat a high protein breakfast", "Have a protein shake", "Add Greek yogurt snack"]
                    )
                case .wholeFoods:
                    return catalog.suggestions(
                        titled: ["Eat salad for lunch", "Cook dinner", "No processed snacks"]
                    )
                case .bloodGlucose:
                    return catalog.suggestions(
                        titled: ["Don't eat naked carbs", "Choose water over soda", "Take a 5 minute walk after lunch"]
                    )
                case .hydrated:
                    return catalog.suggestions(
                        titled: ["Drink 8 glasses of water", "Hydrate before coffee", "Refill water bottle 4x"]
                    )
                }
            }
            .uniqueByID()
    }

    var body: some View {
        let recommended = recommendedFromAnswers.isEmpty ? defaults : recommendedFromAnswers
        AuthFocusAreaHabitSuggestionScreen(
            factory: factory,
            focusArea: .health,
            discoveryCategory: .diet,
            categoryTitle: "Diet and food",
            categoryColor: Color(red: 1.0, green: 0.8, blue: 0.07),
            recommended: recommended,
            moreOptions: catalog.removing(recommended),
            onSelectHabit: onSelectHabit,
            onSkip: onSkip
        )
    }
}

// MARK: - Sleep

struct SleepHabitSuggestionsView: View {
    let factory: PresentationDependencyFactory
    var selectedChallenges: Set<SleepChallengeOption> = []
    var onSelectHabit: (AuthFocusAreaHabitSuggestion) -> Void = { _ in }
    var onSkip: () -> Void = {}

    private var defaults: [AuthFocusAreaHabitSuggestion] {
        [
            .item("No liquids after 4pm", emoji: "🚰"),
            .item("Get in bed by 5:30pm", emoji: "🛏️"),
            .item("No caffeine after 12pm", emoji: "☕")
        ]
    }

    private var catalog: [AuthFocusAreaHabitSuggestion] {
        defaults + [
            .item("Get 8 hours of sleep", emoji: "😴", metrics: [.healthData("Health Data")]),
            .item("Get sunlight first thing", emoji: "☀️"),
            .item("Sleep with phone out of bedroom", emoji: "📵"),
            .item("Finish last meal 3 hours before bed", emoji: "🍴"),
            .item("No alcohol within 4 hours of bed", emoji: "🍷"),
            .item("No blue light after 8pm", emoji: "📱"),
            .item("Put phone away at 5pm", emoji: "📵"),
            .item("Read fiction before bed", emoji: "📖"),
            .item("Reflect on the day", emoji: "🗒️"),
            .item("Sleep meditation before bed", emoji: "🌱"),
            .item("Wake up by 1:30am", emoji: "🌅"),
            .item("Wear a sleep mask", emoji: "😌"),
            .item("Write tomorrow's top task before bed", emoji: "📋"),
            .item("Custom habit", emoji: "🖼️", createsCustomDraft: true)
        ]
    }

    private var recommendedFromAnswers: [AuthFocusAreaHabitSuggestion] {
        SleepChallengeOption.allCases
            .filter { selectedChallenges.contains($0) }
            .flatMap { challenge in
                switch challenge {
                case .bedTooLate:
                    return catalog.suggestions(
                        titled: ["Get in bed by 5:30pm", "Put phone away at 5pm", "Finish last meal 3 hours before bed"]
                    )
                case .troubleFallingAsleep:
                    return catalog.suggestions(
                        titled: ["No blue light after 8pm", "Sleep meditation before bed", "Read fiction before bed"]
                    )
                case .wakeAtNight:
                    return catalog.suggestions(
                        titled: ["No liquids after 4pm", "No alcohol within 4 hours of bed", "Wear a sleep mask"]
                    )
                case .wakeTooEarly:
                    return catalog.suggestions(
                        titled: ["Wear a sleep mask", "Sleep with phone out of bedroom", "Reflect on the day"]
                    )
                case .stillTired:
                    return catalog.suggestions(
                        titled: ["Get 8 hours of sleep", "Get sunlight first thing", "Sleep with phone out of bedroom"]
                    )
                case .unsure:
                    return catalog.suggestions(
                        titled: ["Sleep with phone out of bedroom", "Reflect on the day", "Write tomorrow's top task before bed"]
                    )
                }
            }
            .uniqueByID()
    }

    var body: some View {
        let recommended = recommendedFromAnswers.isEmpty ? defaults : recommendedFromAnswers
        AuthFocusAreaHabitSuggestionScreen(
            factory: factory,
            focusArea: .sleep,
            discoveryCategory: .sleep,
            categoryTitle: "Sleep",
            categoryColor: Color(red: 0.74, green: 0.44, blue: 1.0),
            recommended: recommended,
            moreOptions: catalog.removing(recommended),
            onSelectHabit: onSelectHabit,
            onSkip: onSkip
        )
    }
}

// MARK: - Mindfulness

struct MindfulnessHabitSuggestionsView: View {
    let factory: PresentationDependencyFactory
    var selectedTechnique: MindfulnessTechniqueOption? = nil
    var onSelectHabit: (AuthFocusAreaHabitSuggestion) -> Void = { _ in }
    var onSkip: () -> Void = {}

    private var defaults: [AuthFocusAreaHabitSuggestion] {
        [
            .item("Write 3 things you're grateful for", emoji: "💗"),
            .item("Morning pages", emoji: "📝"),
            .item("Reflect on the day", emoji: "📔")
        ]
    }

    private var catalog: [AuthFocusAreaHabitSuggestion] {
        defaults + [
            .item("Box Breathing", emoji: "🫁"),
            .item("Journal for 5 minutes", emoji: "✍️"),
            .item("Meditate for 5 minutes", emoji: "🧘"),
            .item("4-7-8 breathing", emoji: "🌬"),
            .item("Bedtime Yoga", emoji: "🌙"),
            .item("Breathwork for 5 minutes", emoji: "🫁"),
            .item("NSDR meditation for 10 minutes", emoji: "🧠"),
            .item("Gentle yoga for relaxation", emoji: "🧘‍♀️"),
            .item("Gratitude meditation", emoji: "💗"),
            .item("Stress relief meditation", emoji: "〰️"),
            .item("Wim Hof breathing", emoji: "💨"),
            .item("Custom habit", emoji: "🖼️", createsCustomDraft: true)
        ]
    }

    private var recommendedFromAnswer: [AuthFocusAreaHabitSuggestion] {
        guard let selectedTechnique else { return [] }
        switch selectedTechnique {
        case .meditation:
            return catalog.suggestions(
                titled: ["Meditate for 5 minutes", "Gratitude meditation", "NSDR meditation for 10 minutes"]
            )
        case .breathwork:
            return catalog.suggestions(
                titled: ["Box Breathing", "4-7-8 breathing", "Breathwork for 5 minutes"]
            )
        case .journaling:
            return catalog.suggestions(
                titled: ["Journal for 5 minutes", "Morning pages", "Reflect on the day"]
            )
        case .yoga:
            return catalog.suggestions(
                titled: ["Gentle yoga for relaxation", "Bedtime Yoga", "Meditate for 5 minutes"]
            )
        case .other:
            return catalog.suggestions(
                titled: ["Write 3 things you're grateful for", "Reflect on the day", "Stress relief meditation"]
            )
        }
    }

    var body: some View {
        let recommended = recommendedFromAnswer.isEmpty ? defaults : recommendedFromAnswer
        AuthFocusAreaHabitSuggestionScreen(
            factory: factory,
            focusArea: .learning,
            discoveryCategory: .mindfulness,
            categoryTitle: "Mindfulness",
            categoryColor: Color(red: 0.94, green: 0.37, blue: 1.0),
            recommended: recommended,
            moreOptions: catalog.removing(recommended),
            onSelectHabit: onSelectHabit,
            onSkip: onSkip
        )
    }
}

// MARK: - Focus

struct FocusScreenTimeHabitSuggestionsView: View {
    let factory: PresentationDependencyFactory
    var selectedGoal: FocusScreenGoalOption? = nil
    var onSelectHabit: (AuthFocusAreaHabitSuggestion) -> Void = { _ in }
    var onSkip: () -> Void = {}

    private var defaults: [AuthFocusAreaHabitSuggestion] {
        [
            .item(
                "No social media before 10am",
                emoji: "📱",
                metrics: [.timeRange("6:00 am - 10:00 am"), .screenTimeBlock("Screen Time Block")]
            ),
            .item("Keep phone in another room during meals", emoji: "📵"),
            .item("Sleep with phone outside bedroom", emoji: "🛏️")
        ]
    }

    private var catalog: [AuthFocusAreaHabitSuggestion] {
        defaults + [
            .item("Do 60 minutes of deep work", emoji: "🎯"),
            .item("Batch-check email 2x only", emoji: "📧"),
            .item(
                "Calm sleep",
                emoji: "😴",
                metrics: [.timeRange("10:00 pm - 11:59 pm"), .screenTimeBlock("Screen Time Block")]
            ),
            .item(
                "Digital sabbath",
                emoji: "📱",
                metrics: [.timeRange("6:00 am - 6:00 pm"), .screenTimeBlock("Screen Time Block")]
            ),
            .item("Do most important work first", emoji: "⭐"),
            .item(
                "Family time",
                emoji: "👥",
                metrics: [.timeRange("6:00 pm - 8:00 pm"), .screenTimeBlock("Screen Time Block")]
            ),
            .item(
                "No social media after 7pm",
                emoji: "📱",
                metrics: [.timeRange("7:00 pm - 11:59 pm"), .screenTimeBlock("Screen Time Block")]
            ),
            .item("Screen Time Block", emoji: "📱", metrics: [.screenTimeBlock("Screen Time Block")]),
            .item("Work with phone outside room", emoji: "✳️"),
            .item("Write down today's top priority", emoji: "📋"),
            .item("Custom habit", emoji: "🖼️", createsCustomDraft: true)
        ]
    }

    private var recommendedFromAnswer: [AuthFocusAreaHabitSuggestion] {
        guard let selectedGoal else { return [] }
        switch selectedGoal {
        case .reduceSocialMedia:
            return catalog.suggestions(
                titled: ["No social media before 10am", "No social media after 7pm", "Digital sabbath"]
            )
        case .deepWork:
            return catalog.suggestions(
                titled: ["Do 60 minutes of deep work", "Do most important work first", "Write down today's top priority"]
            )
        case .lessPhoneTethered:
            return catalog.suggestions(
                titled: ["Keep phone in another room during meals", "Sleep with phone outside bedroom", "Work with phone outside room"]
            )
        case .unsure:
            return catalog.suggestions(
                titled: ["Family time", "Calm sleep", "Screen Time Block"]
            )
        }
    }

    var body: some View {
        let recommended = recommendedFromAnswer.isEmpty ? defaults : recommendedFromAnswer
        AuthFocusAreaHabitSuggestionScreen(
            factory: factory,
            focusArea: .focus,
            discoveryCategory: .focusAndScreentime,
            categoryTitle: "Focus and screen time",
            categoryColor: Color(red: 0.03, green: 0.95, blue: 0.91),
            recommended: recommended,
            moreOptions: catalog.removing(recommended),
            onSelectHabit: onSelectHabit,
            onSkip: onSkip
        )
    }
}

// MARK: - Addictive Behaviors

struct AddictiveBehaviorsHabitSuggestionsView: View {
    let factory: PresentationDependencyFactory
    var selectedBehaviors: Set<AddictiveBehaviorOption> = []
    var onSelectHabit: (AuthFocusAreaHabitSuggestion) -> Void = { _ in }
    var onSkip: () -> Void = {}

    private var defaults: [AuthFocusAreaHabitSuggestion] {
        [
            .item(
                "No social media before 10am",
                emoji: "📱",
                metrics: [.timeRange("6:00 am - 10:00 am"), .screenTimeBlock("Screen Time Block")]
            ),
            .item(
                "No social media after 7pm",
                emoji: "📱",
                metrics: [.timeRange("7:00 pm - 11:59 pm"), .screenTimeBlock("Screen Time Block")]
            ),
            .item("Keep phone in another room during meals", emoji: "📵")
        ]
    }

    private var catalog: [AuthFocusAreaHabitSuggestion] {
        defaults + [
            .item("Alcohol-free day", emoji: "🚫"),
            .item("Delay first nicotine use 1 hour", emoji: "🕘"),
            .item("Limit 1 drink per evening", emoji: "🥃"),
            .item("Limit gaming to 1 hour", emoji: "🎮"),
            .item("Nicotine-free day", emoji: "🚭"),
            .item("No gaming before noon", emoji: "🕛"),
            .item("No nicotine after 5pm", emoji: "🕔"),
            .item("Track drinks consumed", emoji: "📋"),
            .item("Track gameplay time", emoji: "📋"),
            .item("Urge surf one alcohol craving", emoji: "🌊"),
            .item("Urge surf one nicotine craving", emoji: "🌊"),
            .item("Urge surf one sugar craving", emoji: "🌊"),
            .item("Urge surf one porn craving", emoji: "🌊"),
            .item("Porn-free day", emoji: "🚫"),
            .item("Read 10 minutes before gaming", emoji: "📖"),
            .item("Custom habit", emoji: "🖼️", createsCustomDraft: true)
        ]
    }

    private var recommendedFromAnswers: [AuthFocusAreaHabitSuggestion] {
        AddictiveBehaviorOption.allCases
            .filter { selectedBehaviors.contains($0) }
            .flatMap { behavior in
                switch behavior {
                case .socialMedia:
                    return catalog.suggestions(
                        titled: ["No social media before 10am", "No social media after 7pm", "Keep phone in another room during meals"]
                    )
                case .sugar:
                    return catalog.suggestions(
                        titled: ["Urge surf one sugar craving"]
                    )
                case .alcohol:
                    return catalog.suggestions(
                        titled: ["Alcohol-free day", "Limit 1 drink per evening", "Urge surf one alcohol craving"]
                    )
                case .nicotine:
                    return catalog.suggestions(
                        titled: ["Nicotine-free day", "No nicotine after 5pm", "Urge surf one nicotine craving"]
                    )
                case .gaming:
                    return catalog.suggestions(
                        titled: ["Limit gaming to 1 hour", "No gaming before noon", "Track gameplay time"]
                    )
                case .pornography:
                    return catalog.suggestions(
                        titled: ["Porn-free day", "Urge surf one porn craving"]
                    )
                }
            }
            .uniqueByID()
    }

    var body: some View {
        let recommended = recommendedFromAnswers.isEmpty ? defaults : recommendedFromAnswers
        AuthFocusAreaHabitSuggestionScreen(
            factory: factory,
            focusArea: .dailyLife,
            discoveryCategory: .addictiveBehaviors,
            categoryTitle: "Curbing addictive behaviors",
            categoryColor: Color(red: 1.0, green: 0.26, blue: 0.53),
            recommended: recommended,
            moreOptions: catalog.removing(recommended),
            onSelectHabit: onSelectHabit,
            onSkip: onSkip
        )
    }
}

// MARK: - Screen

private struct AuthFocusAreaHabitSuggestionScreen: View {
    @Environment(AuthFlowManager.self) private var authManager

    let factory: PresentationDependencyFactory
    let focusArea: FocusArea
    let discoveryCategory: NewHabitDiscoveryCategory
    let categoryTitle: String
    let categoryColor: Color
    let recommended: [AuthFocusAreaHabitSuggestion]
    let moreOptions: [AuthFocusAreaHabitSuggestion]
    var onSelectHabit: (AuthFocusAreaHabitSuggestion) -> Void
    var onSkip: () -> Void

    @State private var presentedDraft: HabitDraft?
    @State private var pendingSelectedSuggestion: AuthFocusAreaHabitSuggestion?
    private let draftFactory = AuthFocusAreaHabitSuggestionDraftFactory()
    private let topInset: CGFloat = 108

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 18) {
                header

                if !recommended.isEmpty {
                    sectionHeader("Recommended for you", systemImage: "sparkles")
                    VStack(alignment: .leading, spacing: 14) {
                        ForEach(recommended) { suggestion in
                            suggestionRow(suggestion)
                        }
                    }
                }

                if !moreOptions.isEmpty {
                    sectionHeader("More options", systemImage: "list.bullet")
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(moreOptions) { suggestion in
                            suggestionRow(suggestion)
                        }
                    }
                }

                skipButton
                    .padding(.top, 12)
            }
            .padding(.top, topInset)
            .padding(.horizontal, 20)
            .padding(.bottom, 28)
        }
        .scrollIndicators(.hidden)
        .sheet(item: $presentedDraft, onDismiss: {
            pendingSelectedSuggestion = nil
        }) { draft in
            NavigationStack {
                HabitCreationView(
                    factory: factory,
                    draft: draft,
                    autoFocusName: draft.name.isEmpty,
                    allowsScheduleAppBlockingWithoutPremium: true,
                    onSaved: { savedDraft in
                        if let selectedSuggestion = pendingSelectedSuggestion {
                            let savedTitle = savedDraft.name.trimmingCharacters(in: .whitespacesAndNewlines)
                            let resolvedTitle = savedTitle.isEmpty ? selectedSuggestion.title : savedTitle
                            let resolvedEmoji = (savedDraft.emoji?.isEmpty == false ? savedDraft.emoji : nil) ?? selectedSuggestion.emoji
                            authManager.registerSelectedStarterHabit(
                                title: resolvedTitle,
                                emoji: resolvedEmoji,
                                focusArea: focusArea
                            )
                            onSelectHabit(selectedSuggestion)
                        }
                        pendingSelectedSuggestion = nil
                        presentedDraft = nil
                    }
                )
            }
            .presentationDetents([.fraction(1.0)])
            .presentationDragIndicator(.visible)
            .ignoresSafeArea(.container, edges: .top)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(categoryTitle)
                .font(.headline.weight(.semibold))
                .foregroundStyle(categoryColor)

            Text("Pick one habit to start.")
                .font(.largeTitle.weight(.bold))
                .foregroundStyle(.white)
                .multilineTextAlignment(.leading)
                .lineLimit(nil)
                .fixedSize(horizontal: false, vertical: true)

            Text("Start small and easy. Consistency matters more than intensity.")
                .font(.title3.weight(.medium))
                .foregroundStyle(.white.opacity(0.52))
                .multilineTextAlignment(.leading)
                .lineLimit(nil)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, 4)
    }

    private func suggestionRow(_ suggestion: AuthFocusAreaHabitSuggestion) -> some View {
        HabitDiscoverySuggestionRow(
            title: suggestion.title,
            quote: nil,
            emoji: suggestion.emoji,
            metrics: suggestion.metrics,
            accentColor: categoryColor,
            onAdd: {
                pendingSelectedSuggestion = suggestion
                presentedDraft = draft(for: suggestion)
            }
        )
    }

    private func draft(for suggestion: AuthFocusAreaHabitSuggestion) -> HabitDraft {
        draftFactory.makeDraft(
            suggestion: suggestion,
            discoveryCategory: discoveryCategory
        )
    }

    private func sectionHeader(_ title: String, systemImage: String) -> some View {
        Label(title, systemImage: systemImage)
            .font(.title3.weight(.medium))
            .foregroundStyle(.white.opacity(0.78))
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 4)
    }

    @ViewBuilder
    private var skipButton: some View {
        if #available(iOS 26.0, *) {
            Button(action: onSkip) {
                Text("Skip")
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.9))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
            }
            .buttonStyle(.glass)
            .accessibilityLabel("Skip habit suggestions")
        } else {
            Button(action: onSkip) {
                Text("Skip")
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.82))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(
                        Capsule(style: .continuous)
                            .fill(Color.white.opacity(0.12))
                    )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Skip habit suggestions")
        }
    }
}

// MARK: - Models

struct AuthFocusAreaHabitSuggestion: Identifiable, Hashable {
    let title: String
    let emoji: String
    let metrics: [NewHabitDiscoveryMetric]
    let createsCustomDraft: Bool

    var id: String {
        let metricID = metrics.map(\.id).joined(separator: "|")
        return "\(title)-\(emoji)-\(metricID)-\(createsCustomDraft)"
    }

    var allowsFreeScheduleAppBlockingDuringOnboarding: Bool {
        metrics.contains { $0.kind == .screenTimeBlock }
    }

    static func item(
        _ title: String,
        emoji: String,
        metrics: [NewHabitDiscoveryMetric] = [],
        createsCustomDraft: Bool = false
    ) -> AuthFocusAreaHabitSuggestion {
        AuthFocusAreaHabitSuggestion(
            title: title,
            emoji: emoji,
            metrics: metrics,
            createsCustomDraft: createsCustomDraft
        )
    }
}

// MARK: - Helpers

private extension Array where Element == AuthFocusAreaHabitSuggestion {
    func suggestions(titled titles: [String]) -> [AuthFocusAreaHabitSuggestion] {
        let byTitle = Dictionary(uniqueKeysWithValues: map { ($0.title, $0) })
        return titles.compactMap { byTitle[$0] }
    }

    func removing(_ items: [AuthFocusAreaHabitSuggestion]) -> [AuthFocusAreaHabitSuggestion] {
        let excluded = Set(items.map(\.id))
        return filter { !excluded.contains($0.id) }
    }

    func uniqueByID() -> [AuthFocusAreaHabitSuggestion] {
        var seen = Set<String>()
        return filter { suggestion in
            seen.insert(suggestion.id).inserted
        }
    }
}

private extension NewHabitDiscoveryMetric {
    static func timeRange(_ text: String) -> NewHabitDiscoveryMetric {
        .init(kind: .timeRange, text: text)
    }

    static func screenTimeBlock(_ text: String) -> NewHabitDiscoveryMetric {
        .init(kind: .screenTimeBlock, text: text)
    }

    static func healthData(_ text: String) -> NewHabitDiscoveryMetric {
        .init(kind: .healthData, text: text)
    }
}

// MARK: - Previews

@ViewBuilder
private func authHabitSuggestionPreviewContainer<Content: View>(
    @ViewBuilder _ content: () -> Content
) -> some View {
    ZStack {
        FluidAuroraBackground()

        content()
    }
    .preferredColorScheme(.dark)
}

#Preview("Exercise Habit Suggestions") {
    let deps = MockAppContainer()
    authHabitSuggestionPreviewContainer {
        ExerciseHabitSuggestionsView(factory: deps)
    }
    .withAppContainer(deps)
}

#Preview("Diet Habit Suggestions") {
    let deps = MockAppContainer()
    authHabitSuggestionPreviewContainer {
        DietHabitSuggestionsView(factory: deps)
    }
    .withAppContainer(deps)
}

#Preview("Sleep Habit Suggestions") {
    let deps = MockAppContainer()
    authHabitSuggestionPreviewContainer {
        SleepHabitSuggestionsView(factory: deps)
    }
    .withAppContainer(deps)
}

#Preview("Mindfulness Habit Suggestions") {
    let deps = MockAppContainer()
    authHabitSuggestionPreviewContainer {
        MindfulnessHabitSuggestionsView(factory: deps)
    }
    .withAppContainer(deps)
}

#Preview("Focus Habit Suggestions") {
    let deps = MockAppContainer()
    authHabitSuggestionPreviewContainer {
        FocusScreenTimeHabitSuggestionsView(factory: deps)
    }
    .withAppContainer(deps)
}

#Preview("Addictive Habit Suggestions") {
    let deps = MockAppContainer()
    authHabitSuggestionPreviewContainer {
        AddictiveBehaviorsHabitSuggestionsView(factory: deps)
    }
    .withAppContainer(deps)
}
