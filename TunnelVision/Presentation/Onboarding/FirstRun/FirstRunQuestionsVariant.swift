// C: Two questions that pay back.
// Answers walk problem 3 (four questions whose answers are never used, then no habit): two
// questions, and the next screen is a plan built from both answers that she can switch off,
// edit and start.
// Deletes: age, routine and screen-time questions, statements, the scare, the account wall.

import SwiftUI

/// When the day is quietest, which is when the plan puts its habits.
enum FirstRunQuietTime: String, CaseIterable, Identifiable {
    case morning
    case midday
    case evening

    var id: String { rawValue }

    var title: String {
        switch self {
        case .morning: "Morning"
        case .midday: "Around midday"
        case .evening: "Evening"
        }
    }

    var symbol: String {
        switch self {
        case .morning: "sunrise"
        case .midday: "sun.max"
        case .evening: "moon.stars"
        }
    }

    var timeOfDay: FirstRunTimeOfDay {
        switch self {
        case .morning: .morning
        case .midday: .afternoon
        case .evening: .evening
        }
    }
}

/// One habit in the plan, switched on unless she turns it off.
struct FirstRunPlanItem: Identifiable {
    var habit: FirstRunHabit
    var isOn = true

    var id: UUID { habit.id }
}

/// Builds variant C's plan from the two answers. Habits tied to a time by their nature (going to
/// bed, the first alarm) keep it; the rest move to the quiet part of the day.
enum FirstRunPlanBuilder {
    static let fixedTime: Set<String> = ["Sleep early", "No snooze", "No phone before bed"]

    static func plan(areas: [FirstRunArea], quiet: FirstRunQuietTime) -> [FirstRunPlanItem] {
        StarterHabits.plan(for: areas).map { starter in
            let time = fixedTime.contains(starter.title) ? starter.time : quiet.timeOfDay
            return FirstRunPlanItem(habit: FirstRunHabit(starter: starter, time: time))
        }
    }
}

struct FirstRunQuestionsVariant: View {
    let services: FirstRunServices

    private enum Step: Int {
        case areas
        case quiet
        case plan
    }

    static let maxAreas = 3

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var step: Step = .areas
    @State private var direction: FirstRunDirection = .forward
    @State private var areas: [FirstRunArea] = []
    @State private var quiet: FirstRunQuietTime?
    @State private var plan: [FirstRunPlanItem] = []
    @State private var wantsAppLimit = false
    @State private var appLimitNote: String?
    @State private var editingId: UUID?
    @State private var isFinishing = false

    var body: some View {
        FirstRunScaffold(
            progress: CGFloat(step.rawValue + 1) / 3,
            isFirstStep: step == .areas,
            onBack: goBack
        ) {
            ZStack {
                switch step {
                case .areas:
                    areasStep.firstRunStepTransition(direction, reduceMotion: reduceMotion)
                case .quiet:
                    quietStep.firstRunStepTransition(direction, reduceMotion: reduceMotion)
                case .plan:
                    planStep.firstRunStepTransition(direction, reduceMotion: reduceMotion)
                }
            }
        } actions: {
            switch step {
            case .areas:
                FirstRunPrimaryButton(
                    title: areas.isEmpty ? "Pick at least one" : "Next",
                    isDisabled: areas.isEmpty,
                    identifier: "first-run-c-next"
                ) {
                    go(to: .quiet, .forward)
                }
            case .quiet:
                EmptyView()
            case .plan:
                let count = plan.filter(\.isOn).count
                FirstRunPrimaryButton(
                    title: count == 0 ? "Turn on at least one habit" : "Start this plan",
                    isDisabled: count == 0 || isFinishing,
                    identifier: "first-run-c-start",
                    action: finish
                )
            }
        }
        .sheet(item: editingBinding) { item in
            FirstRunPlanEditor(item: binding(for: item.id))
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
    }

    // MARK: - Steps

    private var areasStep: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                FirstRunHeading(title: "What do you want more of?", subtitle: "Pick up to three.")
                    .firstRunRise(0)
                VStack(spacing: 10) {
                    ForEach(Array(FirstRunArea.allCases.enumerated()), id: \.element.id) { index, area in
                        OnboardingQuestionOptionButton(
                            iconName: area.symbol,
                            title: area.title,
                            isSelected: areas.contains(area),
                            animation: .snappy,
                            action: { toggle(area) }
                        )
                        .disabled(!areas.contains(area) && areas.count >= Self.maxAreas)
                        .opacity(!areas.contains(area) && areas.count >= Self.maxAreas ? 0.5 : 1)
                        .accessibilityIdentifier("first-run-area-\(area.rawValue)")
                        .firstRunRise(index + 1)
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 28)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .sensoryFeedback(.selection, trigger: areas)
    }

    private var quietStep: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                FirstRunHeading(
                    title: "When is your day quietest?",
                    subtitle: "Your habits go there, where they have room."
                )
                .firstRunRise(0)
                VStack(spacing: 10) {
                    ForEach(Array(FirstRunQuietTime.allCases.enumerated()), id: \.element.id) { index, option in
                        OnboardingQuestionOptionButton(
                            iconName: option.symbol,
                            title: option.title,
                            isSelected: quiet == option,
                            animation: .snappy,
                            action: { pickQuiet(option) }
                        )
                        .accessibilityIdentifier("first-run-quiet-\(option.rawValue)")
                        .firstRunRise(index + 1)
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 28)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .sensoryFeedback(.selection, trigger: quiet)
    }

    private var planStep: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                FirstRunHeading(title: "Here is your plan", subtitle: planSubtitle)
                    .firstRunRise(0)

                VStack(spacing: 10) {
                    ForEach($plan) { $item in
                        FirstRunPlanRow(item: $item, onEdit: { editingId = item.id })
                            .firstRunRise((plan.firstIndex { $0.id == item.id } ?? 0) + 1)
                    }
                }

                if areas.contains(.lessPhone) {
                    appLimitCard
                        .firstRunRise(3)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 28)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
    }

    /// Plays both answers back in one line.
    private var planSubtitle: String {
        let wants = ListFormatter.localizedString(byJoining: areas.map { $0.title.lowercased() })
        let when = quiet.map { $0.title.lowercased() } ?? "the morning"
        return "More \(wants), mostly in the \(when == "around midday" ? "middle of the day" : when). Switch off what you don't want, or tap one to change it."
    }

    /// The one optional app limit. Turning it on is the moment Screen Time is asked for, after a
    /// sentence that says what it is for.
    private var appLimitCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Toggle(isOn: Binding(get: { wantsAppLimit }, set: setAppLimit)) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Keep social apps to 30 minutes a day")
                        .font(.system(.body, weight: .semibold))
                        .foregroundStyle(.white)
                    Text("TunnelVision uses Screen Time to count the minutes in the apps you pick. Your phone asks you to allow it first.")
                        .font(.system(.subheadline, weight: .regular))
                        .foregroundStyle(.gray)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .tint(RowTokens.toggleTint)
            .accessibilityIdentifier("first-run-c-app-limit")

            if let appLimitNote {
                Text(appLimitNote)
                    .font(.system(.footnote, weight: .regular))
                    .foregroundStyle(.gray)
                    .fixedSize(horizontal: false, vertical: true)
                    .transition(.opacity)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(cornerRadius: HabitRowTokens.cornerRadius)
    }

    // MARK: - Actions

    private var editingBinding: Binding<FirstRunPlanItem?> {
        Binding(
            get: { plan.first { $0.id == editingId } },
            set: { editingId = $0?.id }
        )
    }

    private func binding(for id: UUID) -> Binding<FirstRunPlanItem> {
        Binding(
            get: { plan.first { $0.id == id } ?? FirstRunPlanItem(habit: FirstRunHabit(starter: StarterHabits.all[0])) },
            set: { updated in
                guard let index = plan.firstIndex(where: { $0.id == id }) else { return }
                plan[index] = updated
            }
        )
    }

    private func toggle(_ area: FirstRunArea) {
        if let index = areas.firstIndex(of: area) {
            areas.remove(at: index)
        } else if areas.count < Self.maxAreas {
            areas.append(area)
        }
    }

    /// One answer is all this screen needs, so picking it moves on.
    private func pickQuiet(_ option: FirstRunQuietTime) {
        quiet = option
        plan = FirstRunPlanBuilder.plan(areas: areas, quiet: option)
        wantsAppLimit = false
        appLimitNote = nil
        go(to: .plan, .forward)
    }

    private func setAppLimit(_ isOn: Bool) {
        guard isOn else {
            withAnimation(.snappy) { wantsAppLimit = false }
            return
        }
        withAnimation(.snappy) { wantsAppLimit = true }
        Task {
            let granted = await services.requestScreenTime()
            withAnimation(.smooth) {
                wantsAppLimit = granted
                appLimitNote = granted
                    ? "You pick the apps in Limits, after this."
                    : "Screen Time was not turned on, so there is no limit yet. You can add one later in Limits."
            }
        }
    }

    private func goBack() {
        switch step {
        case .areas: break
        case .quiet: go(to: .areas, .back)
        case .plan: go(to: .quiet, .back)
        }
    }

    private func go(to next: Step, _ travel: FirstRunDirection) {
        direction = travel
        withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .smooth) { step = next }
    }

    private func finish() {
        guard !isFinishing else { return }
        isFinishing = true
        let habits = plan.filter(\.isOn).map { item in
            var habit = item.habit
            if habit.draft.name.trimmed.isEmpty, let original = StarterHabits.all.first(where: { $0.emoji == habit.emoji }) {
                habit.draft.name = original.title
            }
            return habit
        }
        Task { await services.finish(FirstRunResult(habits: habits)) }
    }
}

/// A habit in the plan: what it is, when, and a switch. Tapping the text opens the editor.
struct FirstRunPlanRow: View {
    @Binding var item: FirstRunPlanItem
    let onEdit: () -> Void

    @State private var trigger = 0

    var body: some View {
        HStack(spacing: 12) {
            Button(action: onEdit) {
                HStack(spacing: 12) {
                    Text(item.habit.emoji)
                        .font(.title3)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.habit.title)
                            .font(.system(.body, weight: .semibold))
                            .foregroundStyle(item.isOn ? .white : .gray)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(Self.when(item.habit))
                            .font(.system(.subheadline, weight: .regular))
                            .foregroundStyle(.gray)
                            .fixedSize(horizontal: false, vertical: true)
                            .contentTransition(.opacity)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(PressEffectButtonStyle(scale: 0.97))
            .accessibilityHint("Change this habit")
            .accessibilityIdentifier("first-run-plan-\(item.habit.title)")

            Toggle("Include \(item.habit.title)", isOn: Binding(
                get: { item.isOn },
                set: { isOn in
                    trigger += 1
                    withAnimation(.snappy) { item.isOn = isOn }
                }
            ))
            .labelsHidden()
            .tint(RowTokens.toggleTint)
            .accessibilityIdentifier("first-run-plan-toggle-\(item.habit.title)")
        }
        .padding(16)
        .glassCard(cornerRadius: HabitRowTokens.cornerRadius)
        .sensoryFeedback(.selection, trigger: trigger)
    }

    static func when(_ habit: FirstRunHabit) -> String {
        let days = FirstRunDays.presets.first { $0.days == habit.draft.selectedDays }?.phrase ?? "on some days"
        return "\(days.prefix(1).uppercased() + days.dropFirst()), \(habit.time.phrase)"
    }
}

/// Changes a plan habit's name and the part of the day it happens in.
struct FirstRunPlanEditor: View {
    @Binding var item: FirstRunPlanItem

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Change this habit")
                    .font(.system(.title3, weight: .semibold))
                    .foregroundStyle(.white)

                StyledTextField(
                    placeholder: "Name",
                    text: Binding(get: { item.habit.draft.name }, set: { item.habit.draft.name = $0 }),
                    autocapitalization: .sentences
                )
                .accessibilityIdentifier("first-run-edit-name")

                FirstRunSegments(
                    options: FirstRunTimeOfDay.allCases,
                    selection: Binding(get: { item.habit.time }, set: { item.habit.time = $0 }),
                    title: \.title,
                    identifier: "first-run-edit-time"
                )
            }
            .padding(20)
        }
        .scrollIndicators(.hidden)
        .background(AppBackground())
        .preferredColorScheme(.dark)
    }
}
