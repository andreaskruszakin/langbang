import Foundation

/// The part of the day a first-run habit belongs to. Kept on the habit as a reminder time that
/// starts switched off, so the answer survives and Today lists habits in the order of the day.
enum FirstRunTimeOfDay: String, CaseIterable, Identifiable, Sendable {
    case morning
    case afternoon
    case evening

    var id: String { rawValue }

    var hour: Int {
        switch self {
        case .morning: 8
        case .afternoon: 13
        case .evening: 19
        }
    }

    /// The part of the day an hour falls in, for a reminder picked on a clock.
    init(hour: Int) {
        switch hour {
        case ..<12: self = .morning
        case 12..<17: self = .afternoon
        default: self = .evening
        }
    }
}

/// One habit a person can start with. The goal, timer or schedule comes from the presets the
/// habit creation sheet already uses (`HabitSuggestionsLogic`), so a habit made here is the same
/// habit a person would get by picking that suggestion later.
struct StarterHabit: Identifiable, Hashable, Sendable {
    let emoji: String
    let title: String
    /// How the habit reads after "I will" in the sentence.
    let phrase: String
    let time: FirstRunTimeOfDay

    var id: String { title }

    var draft: HabitDraft {
        var draft = HabitSuggestionsLogic.makeDraft(for: "\(emoji) \(title)")
        draft.emoji = emoji
        return draft
    }
}

/// The habits the first run offers.
enum StarterHabits {
    static let all: [StarterHabit] = [
        StarterHabit(emoji: "📚", title: "Read", phrase: "read for 20 minutes", time: .evening),
        StarterHabit(emoji: "🧘", title: "Meditate", phrase: "meditate for 10 minutes", time: .morning),
        StarterHabit(emoji: "🏃", title: "Run", phrase: "go for a run", time: .morning),
        StarterHabit(emoji: "🚶", title: "Walk", phrase: "walk 10,000 steps", time: .afternoon),
        StarterHabit(emoji: "💧", title: "Drink water", phrase: "drink 8 cups of water", time: .afternoon),
        StarterHabit(emoji: "🤸", title: "Stretch", phrase: "stretch", time: .morning),
        StarterHabit(emoji: "🛌", title: "Sleep early", phrase: "be in bed by 10 PM", time: .evening),
        StarterHabit(emoji: "⏰", title: "No snooze", phrase: "get up at the first alarm", time: .morning),
        StarterHabit(emoji: "🎯", title: "Deep work", phrase: "do 90 minutes of deep work", time: .morning),
        StarterHabit(emoji: "📝", title: "Plan day", phrase: "plan my day", time: .morning),
        StarterHabit(emoji: "🧠", title: "Learn", phrase: "learn something for 30 minutes", time: .afternoon),
        StarterHabit(emoji: "📓", title: "Journal", phrase: "write in my journal", time: .evening),
        StarterHabit(emoji: "🙏", title: "Gratitude", phrase: "write down 3 good things", time: .evening),
        StarterHabit(emoji: "📞", title: "Call someone", phrase: "call someone I care about", time: .afternoon),
        StarterHabit(emoji: "😴", title: "No phone before bed", phrase: "put my phone away an hour before bed", time: .evening),
        StarterHabit(emoji: "📵", title: "No social media", phrase: "stay off social media while I work", time: .afternoon)
    ]

    static func named(_ title: String) -> StarterHabit? {
        all.first { $0.title == title }
    }
}

/// A habit the person has finished choosing: what it is, its preset, and when it happens.
struct FirstRunHabit: Identifiable, Sendable {
    let id: UUID
    var draft: HabitDraft
    var time: FirstRunTimeOfDay
    /// A reminder the person asked for, which is switched on. Nil leaves the time of day as a
    /// reminder that is switched off.
    var reminder: DateComponents?

    init(id: UUID = UUID(), draft: HabitDraft, time: FirstRunTimeOfDay, reminder: DateComponents? = nil) {
        self.id = id
        self.draft = draft
        self.time = time
        self.reminder = reminder
    }

    init(starter: StarterHabit, time: FirstRunTimeOfDay? = nil) {
        self.init(draft: starter.draft, time: time ?? starter.time)
    }

    var title: String { draft.name }
    var emoji: String { draft.emoji ?? HabitDraft.defaultEmoji }
}

/// What the first run hands back when the person finishes.
struct FirstRunResult: Sendable {
    let habits: [FirstRunHabit]
}

/// Turns first-run choices into the `Habit` values the demo backend stores. Pure, so the mapping
/// from a preset to a stored habit is tested without a running app.
enum FirstRunHabitFactory {
    static func habits(from result: FirstRunResult, userId: UUID, now: Date = .now) -> [Habit] {
        let ordered = result.habits.enumerated().sorted { lhs, rhs in
            let left = FirstRunTimeOfDay.allCases.firstIndex(of: lhs.element.time) ?? 0
            let right = FirstRunTimeOfDay.allCases.firstIndex(of: rhs.element.time) ?? 0
            return left == right ? lhs.offset < rhs.offset : left < right
        }
        return ordered.enumerated().map { position, entry in
            // Today keeps the order habits were created in, so creation follows the day.
            habit(from: entry.element, userId: userId, createdAt: now.addingTimeInterval(TimeInterval(position)))
        }
    }

    static func habit(from choice: FirstRunHabit, userId: UUID, createdAt: Date) -> Habit {
        let draft = choice.draft
        let schedule: Habit.ScheduleData? = {
            guard draft.type == .schedule, let from = draft.fromTime, let to = draft.toTime else { return nil }
            return Habit.ScheduleData(
                fromTime: .init(hour: from.hour ?? 0, minute: from.minute ?? 0),
                toTime: .init(hour: to.hour ?? 0, minute: to.minute ?? 0)
            )
        }()
        let timer = draft.type == .timer ? Habit.TimerData(durationSeconds: draft.durationSeconds ?? 0) : nil
        let goal: Habit.TrackGoalData? = {
            guard draft.type == .track else { return nil }
            return draft.goalEnabled
                ? Habit.TrackGoalData(goalValue: draft.goalValue ?? 1, goalUnit: draft.goalUnit ?? HabitUnit.times.rawValue)
                : Habit.TrackGoalData(goalValue: 1, goalUnit: HabitUnit.times.rawValue)
        }()

        let reminder: Habit.ReminderData = {
            if let asked = choice.reminder {
                return Habit.ReminderData(
                    id: UUID(),
                    atTime: .init(hour: asked.hour ?? choice.time.hour, minute: asked.minute ?? 0),
                    enabled: true
                )
            }
            return Habit.ReminderData(id: UUID(), atTime: .init(hour: choice.time.hour, minute: 0), enabled: false)
        }()

        return Habit(
            id: choice.id,
            userId: userId,
            title: draft.name,
            emoji: choice.emoji,
            habitType: draft.type,
            timezone: TimeZone.current.identifier,
            visibility: .private,
            visionGroupId: nil,
            createdAt: createdAt,
            updatedAt: createdAt,
            schedule: schedule,
            timer: timer,
            trackGoal: goal,
            recurrence: recurrence(days: draft.selectedDays),
            reminders: [reminder]
        )
    }

    static func recurrence(days: Set<Int>) -> Habit.RecurrenceData {
        let frequency: FrequencyType
        switch days {
        case []: frequency = .none
        case Set(1...7): frequency = .daily
        case [1, 2, 3, 4, 5]: frequency = .weekdays
        case [6, 7]: frequency = .weekends
        default: frequency = .custom
        }
        return Habit.RecurrenceData(frequency: frequency, days: days)
    }
}
