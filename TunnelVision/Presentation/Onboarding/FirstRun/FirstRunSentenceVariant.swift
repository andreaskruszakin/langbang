// B: One habit, written as a sentence.
// Answers walk problems 1 (nothing on the first screens can be touched) and 3 (no habit exists
// after thirteen screens): one screen builds "I will [read for 20 minutes] [after dinner]
// [every day]", one screen offers a reminder and asks for notifications only if she wants one.
// Deletes: the chip wall as decoration, all four questions, the result screens, the account wall.

import SwiftUI

/// The moment in the day a habit hangs on, with the clock time a reminder would use.
struct FirstRunCue: Identifiable, Hashable {
    let emoji: String
    let phrase: String
    let hour: Int
    let minute: Int

    var id: String { phrase }

    static let presets: [FirstRunCue] = [
        FirstRunCue(emoji: "🌅", phrase: "when I wake up", hour: 7, minute: 0),
        FirstRunCue(emoji: "☕️", phrase: "with my morning coffee", hour: 8, minute: 0),
        FirstRunCue(emoji: "🥪", phrase: "at lunch", hour: 12, minute: 30),
        FirstRunCue(emoji: "💼", phrase: "after work", hour: 18, minute: 0),
        FirstRunCue(emoji: "🍽️", phrase: "after dinner", hour: 20, minute: 0),
        FirstRunCue(emoji: "🛏️", phrase: "before bed", hour: 22, minute: 0)
    ]
}

/// How often, as it reads at the end of the sentence.
struct FirstRunDays: Identifiable, Hashable {
    let emoji: String
    let phrase: String
    let days: Set<Int>

    var id: String { phrase }

    static let presets: [FirstRunDays] = [
        FirstRunDays(emoji: "🔁", phrase: "every day", days: Set(1...7)),
        FirstRunDays(emoji: "🗓️", phrase: "on weekdays", days: [1, 2, 3, 4, 5]),
        FirstRunDays(emoji: "🌴", phrase: "on weekends", days: [6, 7]),
        FirstRunDays(emoji: "3️⃣", phrase: "three times a week", days: [1, 3, 5])
    ]
}

struct FirstRunSentenceVariant: View {
    let services: FirstRunServices

    private enum Step {
        case sentence
        case reminder
    }

    private enum Part: String, Identifiable {
        case habit
        case cue
        case days

        var id: String { rawValue }
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var step: Step = .sentence
    @State private var direction: FirstRunDirection = .forward
    @State private var habitPhrase = StarterHabits.all[0].phrase
    @State private var starter: StarterHabit? = StarterHabits.all[0]
    @State private var cue = FirstRunCue.presets[4]
    @State private var days = FirstRunDays.presets[0]
    @State private var editing: Part?
    @State private var reminderTime = Date.now
    @State private var isFinishing = false
    /// True while the phone's notification prompt is up.
    @State private var isAsking = false

    var body: some View {
        FirstRunScaffold(
            progress: step == .sentence ? 0.5 : 1,
            isFirstStep: step == .sentence,
            onBack: { go(to: .sentence, .back) }
        ) {
            ZStack {
                switch step {
                case .sentence:
                    sentenceStep
                        .firstRunStepTransition(direction, reduceMotion: reduceMotion)
                case .reminder:
                    reminderStep
                        .firstRunStepTransition(direction, reduceMotion: reduceMotion)
                }
            }
        } actions: {
            switch step {
            case .sentence:
                FirstRunPrimaryButton(
                    title: "Make this my habit",
                    isDisabled: habitPhrase.trimmed.isEmpty,
                    identifier: "first-run-b-make"
                ) {
                    reminderTime = Self.time(hour: cue.hour, minute: cue.minute)
                    go(to: .reminder, .forward)
                }
            case .reminder:
                FirstRunPrimaryButton(
                    title: "Remind me at \(reminderTime.formatted(date: .omitted, time: .shortened))",
                    isDisabled: isFinishing || isAsking,
                    identifier: "first-run-b-remind"
                ) {
                    guard !isAsking else { return }
                    isAsking = true
                    Task {
                        let granted = await services.requestNotifications()
                        finish(withReminder: granted)
                    }
                }
                ActionButton(title: "No reminder", style: .tertiary, isDisabled: isFinishing) {
                    finish(withReminder: false)
                }
                .accessibilityIdentifier("first-run-b-skip-reminder")
            }
        }
        .sheet(item: $editing) { part in
            partPicker(part)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
    }

    // MARK: - Steps

    private var sentenceStep: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                FirstRunHeading(
                    title: "Start with one habit",
                    subtitle: "One you keep beats five you drop. Change any part of the sentence."
                )
                .firstRunRise(0)

                FirstRunChipFlow(spacing: 8, lineSpacing: 12) {
                    sentenceWord("I will")
                    sentencePart(habitPhrase, emoji: starter?.emoji ?? HabitDraft.defaultEmoji, part: .habit)
                    sentencePart(cue.phrase, emoji: cue.emoji, part: .cue)
                    sentencePart(days.phrase, emoji: days.emoji, part: .days)
                }
                .firstRunRise(1)
                .accessibilityElement(children: .contain)
            }
            .padding(.horizontal, 20)
            .padding(.top, 28)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
    }

    private var reminderStep: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                FirstRunHeading(
                    title: "Want a reminder \(cue.phrase)?",
                    subtitle: "TunnelVision sends one notification a day at this time, so you remember to \(habitPhrase). Your phone asks you to allow it first."
                )
                .firstRunRise(0)

                DatePicker("Reminder time", selection: $reminderTime, displayedComponents: .hourAndMinute)
                    .datePickerStyle(.wheel)
                    .labelsHidden()
                    .frame(maxWidth: .infinity)
                    .firstRunRise(1)
                    .accessibilityIdentifier("first-run-b-time")
            }
            .padding(.horizontal, 20)
            .padding(.top, 28)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
    }

    private func sentenceWord(_ text: String) -> some View {
        Text(text)
            .font(.system(.title2, weight: .semibold))
            .foregroundStyle(.white)
            .padding(.vertical, 8)
    }

    /// A tappable part of the sentence, led by its emoji so each part reads at a glance.
    private func sentencePart(_ text: String, emoji: String, part: Part) -> some View {
        Button {
            editing = part
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(emoji)
                    .accessibilityHidden(true)
                Text(text)
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .font(.system(.title2, weight: .semibold))
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color.white.opacity(0.14))
                )
                .contentTransition(.opacity)
        }
        .buttonStyle(PressEffectButtonStyle(scale: 0.97))
        .accessibilityLabel(text)
        .accessibilityHint("Change this part")
        .accessibilityIdentifier("first-run-b-part-\(part.rawValue)")
    }

    // MARK: - Part pickers

    @ViewBuilder
    private func partPicker(_ part: Part) -> some View {
        switch part {
        case .habit:
            FirstRunPartPicker(
                title: "I will",
                options: StarterHabits.all.map { .init(emoji: $0.emoji, text: $0.phrase) },
                selected: habitPhrase,
                customPlaceholder: "Or write your own",
                identifier: "first-run-b-habit"
            ) { phrase in
                withAnimation(.snappy) {
                    habitPhrase = phrase
                    starter = StarterHabits.all.first { $0.phrase == phrase }
                }
            }
        case .cue:
            FirstRunPartPicker(
                title: "When",
                options: FirstRunCue.presets.map { .init(emoji: $0.emoji, text: $0.phrase) },
                selected: cue.phrase,
                customPlaceholder: nil,
                identifier: "first-run-b-cue"
            ) { phrase in
                if let match = FirstRunCue.presets.first(where: { $0.phrase == phrase }) {
                    withAnimation(.snappy) { cue = match }
                }
            }
        case .days:
            FirstRunPartPicker(
                title: "How often",
                options: FirstRunDays.presets.map { .init(emoji: $0.emoji, text: $0.phrase) },
                selected: days.phrase,
                customPlaceholder: nil,
                identifier: "first-run-b-days"
            ) { phrase in
                if let match = FirstRunDays.presets.first(where: { $0.phrase == phrase }) {
                    withAnimation(.snappy) { days = match }
                }
            }
        }
    }

    // MARK: - Actions

    private func go(to next: Step, _ travel: FirstRunDirection) {
        direction = travel
        withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .smooth) { step = next }
    }

    private func finish(withReminder: Bool) {
        guard !isFinishing else { return }
        isFinishing = true
        let components = Calendar.current.dateComponents([.hour, .minute], from: reminderTime)
        let habit = FirstRunHabit(
            draft: draft(),
            time: FirstRunTimeOfDay(hour: cue.hour),
            reminder: withReminder ? components : nil
        )
        Task { await services.finish(FirstRunResult(habits: [habit])) }
    }

    /// A preset keeps its goal or timer. Words she wrote herself become a habit she ticks once.
    private func draft() -> HabitDraft {
        var draft = starter?.draft ?? HabitSuggestionsLogic.makeDraft(for: Self.title(from: habitPhrase))
        if starter == nil { draft.emoji = HabitDraft.defaultEmoji }
        draft.selectedDays = days.days
        return draft
    }

    /// "learn to juggle" becomes "Learn to juggle", the way a habit title reads on Today.
    static func title(from phrase: String) -> String {
        let trimmed = phrase.trimmed
        return trimmed.prefix(1).uppercased() + trimmed.dropFirst()
    }

    private static func time(hour: Int, minute: Int) -> Date {
        Calendar.current.date(bySettingHour: hour, minute: minute, second: 0, of: .now) ?? .now
    }
}

/// A short list of presets for one part of a sentence, with an optional line for her own words.
struct FirstRunPartPicker: View {
    struct Option: Hashable {
        let emoji: String
        let text: String
    }

    let title: String
    let options: [Option]
    let selected: String
    let customPlaceholder: String?
    let identifier: String
    let onPick: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var custom = ""
    @State private var trigger = 0

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                Text(title)
                    .font(.system(.title3, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.bottom, 8)

                if let customPlaceholder {
                    StyledTextField(placeholder: customPlaceholder, text: $custom, submitLabel: .done) {
                        pick(custom)
                    }
                    .accessibilityIdentifier("\(identifier)-custom")
                    .padding(.bottom, 8)
                }

                ForEach(options, id: \.self) { option in
                    let isSelected = option.text == selected
                    Button {
                        pick(option.text)
                    } label: {
                        HStack(spacing: 12) {
                            Text(option.emoji)
                                .accessibilityHidden(true)
                            Text(option.text)
                                .font(.system(.body, weight: .medium))
                                .foregroundStyle(.white)
                                .multilineTextAlignment(.leading)
                            Spacer(minLength: 8)
                            if isSelected {
                                Image(systemName: "checkmark")
                                    .font(.system(.body, weight: .semibold))
                                    .foregroundStyle(.white)
                                    .accessibilityHidden(true)
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 14)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(Color.white.opacity(isSelected ? 0.14 : 0.06))
                        )
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(PressEffectButtonStyle(scale: 0.97))
                    .accessibilityLabel(option.text)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                    .accessibilityIdentifier("\(identifier)-\(option.text)")
                }
            }
            .padding(20)
        }
        .scrollIndicators(.hidden)
        .background(AppBackground())
        .preferredColorScheme(.dark)
        .sensoryFeedback(.selection, trigger: trigger)
    }

    private func pick(_ value: String) {
        let trimmed = value.trimmed
        guard !trimmed.isEmpty else { return }
        trigger += 1
        onPick(trimmed)
        dismiss()
    }
}
