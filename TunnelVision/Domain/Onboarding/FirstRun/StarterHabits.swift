import Foundation

/// The part of the day a first-run habit belongs to. Kept on the habit as a reminder time that
/// starts switched off, so the answer survives and Today lists habits in the order of the day.
enum FirstRunTimeOfDay: String, CaseIterable, Identifiable, Sendable {
    case morning
    case afternoon
    case evening

    var id: String { rawValue }

    var title: String {
        switch self {
        case .morning: "Morning"
        case .afternoon: "Afternoon"
        case .evening: "Evening"
        }
    }

    /// How the time reads inside a sentence: "Every day, in the morning".
    var phrase: String {
        switch self {
        case .morning: "in the morning"
        case .afternoon: "in the afternoon"
        case .evening: "in the evening"
        }
    }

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

/// What a person can want more of in variant C. Each starter habit belongs to one.
enum FirstRunArea: String, CaseIterable, Identifiable, Sendable {
    case reading
    case movement
    case sleep
    case focus
    case calm
    case lessPhone

    var id: String { rawValue }

    var title: String {
        switch self {
        case .reading: "Reading"
        case .movement: "Movement"
        case .sleep: "Sleep"
        case .focus: "Focus"
        case .calm: "Calm"
        case .lessPhone: "Less phone"
        }
    }

    var symbol: String {
        switch self {
        case .reading: "book"
        case .movement: "figure.walk"
        case .sleep: "moon"
        case .focus: "scope"
        case .calm: "leaf"
        case .lessPhone: "iphone.slash"
        }
    }
}

/// One habit a person can start with. The goal, timer or schedule comes from the presets the
/// habit creation sheet already uses (`HabitSuggestionsLogic`), so a habit made here is the same
/// habit a person would get by picking that suggestion later.
struct StarterHabit: Identifiable, Hashable, Sendable {
    let emoji: String
    let title: String
    /// How the habit reads after "I will" in variant B's sentence.
    let phrase: String
    let area: FirstRunArea
    let time: FirstRunTimeOfDay

    var id: String { title }

    var draft: HabitDraft {
        var draft = HabitSuggestionsLogic.makeDraft(for: "\(emoji) \(title)")
        draft.emoji = emoji
        return draft
    }
}

/// The one list every first-run variant chooses from.
enum StarterHabits {
    static let all: [StarterHabit] = [
        StarterHabit(emoji: "📚", title: "Read", phrase: "read for 20 minutes", area: .reading, time: .evening),
        StarterHabit(emoji: "🧘", title: "Meditate", phrase: "meditate for 10 minutes", area: .calm, time: .morning),
        StarterHabit(emoji: "🏃", title: "Run", phrase: "go for a run", area: .movement, time: .morning),
        StarterHabit(emoji: "🚶", title: "Walk", phrase: "walk 10,000 steps", area: .movement, time: .afternoon),
        StarterHabit(emoji: "💧", title: "Drink water", phrase: "drink 8 cups of water", area: .movement, time: .afternoon),
        StarterHabit(emoji: "🤸", title: "Stretch", phrase: "stretch", area: .movement, time: .morning),
        StarterHabit(emoji: "🛌", title: "Sleep early", phrase: "be in bed by 10 PM", area: .sleep, time: .evening),
        StarterHabit(emoji: "⏰", title: "No snooze", phrase: "get up at the first alarm", area: .sleep, time: .morning),
        StarterHabit(emoji: "🎯", title: "Deep work", phrase: "do 90 minutes of deep work", area: .focus, time: .morning),
        StarterHabit(emoji: "📝", title: "Plan day", phrase: "plan my day", area: .focus, time: .morning),
        StarterHabit(emoji: "🧠", title: "Learn", phrase: "learn something for 30 minutes", area: .reading, time: .afternoon),
        StarterHabit(emoji: "📓", title: "Journal", phrase: "write in my journal", area: .calm, time: .evening),
        StarterHabit(emoji: "🙏", title: "Gratitude", phrase: "write down 3 good things", area: .calm, time: .evening),
        StarterHabit(emoji: "📞", title: "Call someone", phrase: "call someone I care about", area: .calm, time: .afternoon),
        StarterHabit(emoji: "😴", title: "No phone before bed", phrase: "put my phone away an hour before bed", area: .lessPhone, time: .evening),
        StarterHabit(emoji: "📵", title: "No social media", phrase: "stay off social media while I work", area: .lessPhone, time: .afternoon)
    ]

    static func named(_ title: String) -> StarterHabit? {
        all.first { $0.title == title }
    }

    /// Variant C's plan: up to three habits, one from each picked area in turn, so three areas
    /// give one each and one area gives its first three.
    static func plan(for areas: [FirstRunArea], limit: Int = 3) -> [StarterHabit] {
        let pools = areas.map { area in all.filter { $0.area == area } }
        var picked: [StarterHabit] = []
        var round = 0
        while picked.count < limit, pools.contains(where: { $0.count > round }) {
            for pool in pools where pool.count > round && picked.count < limit {
                picked.append(pool[round])
            }
            round += 1
        }
        return picked
    }
}

/// A habit a variant has finished choosing: what it is, its preset, and when it happens.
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

/// What every variant hands back when the person finishes.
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
