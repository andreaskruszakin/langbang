import XCTest
@testable import TunnelVision

/// The logic behind the first run: the starter list and how a choice becomes the habit Today
/// shows.
final class FirstRunTests: XCTestCase {
    private let userId = UUID()
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    func testStarterListHasSixteenDistinctHabits() {
        XCTAssertEqual(StarterHabits.all.count, 16)
        XCTAssertEqual(Set(StarterHabits.all.map(\.title)).count, 16)
        XCTAssertEqual(Set(StarterHabits.all.map(\.phrase)).count, 16, "The sentence finds a habit by its phrase")
    }

    func testPresetKeepsItsGoalAndTimer() throws {
        let water = try XCTUnwrap(StarterHabits.named("Drink water"))
        let read = try XCTUnwrap(StarterHabits.named("Read"))
        let habits = FirstRunHabitFactory.habits(
            from: FirstRunResult(habits: [FirstRunHabit(starter: water), FirstRunHabit(starter: read)]),
            userId: userId,
            now: now
        )
        let byTitle = Dictionary(uniqueKeysWithValues: habits.map { ($0.title, $0) })

        XCTAssertEqual(byTitle["Drink water"]?.habitType, .track)
        XCTAssertEqual(byTitle["Drink water"]?.trackGoal?.goalValue, 8)
        XCTAssertEqual(byTitle["Drink water"]?.emoji, "💧")
        XCTAssertEqual(byTitle["Read"]?.habitType, .timer)
        XCTAssertEqual(byTitle["Read"]?.timer?.durationSeconds, 20 * 60)
        XCTAssertEqual(byTitle["Read"]?.recurrence.frequency, .daily)
        XCTAssertTrue(habits.allSatisfy { $0.userId == userId })
    }

    func testHabitsAreCreatedInTheOrderOfTheDay() throws {
        let read = try XCTUnwrap(StarterHabits.named("Read"))
        let run = try XCTUnwrap(StarterHabits.named("Run"))
        let walk = try XCTUnwrap(StarterHabits.named("Walk"))
        let habits = FirstRunHabitFactory.habits(
            from: FirstRunResult(habits: [
                FirstRunHabit(starter: read, time: .evening),
                FirstRunHabit(starter: run, time: .morning),
                FirstRunHabit(starter: walk, time: .afternoon)
            ]),
            userId: userId,
            now: now
        )
        XCTAssertEqual(habits.sorted { $0.createdAt < $1.createdAt }.map(\.title), ["Run", "Walk", "Read"])
    }

    func testTimeOfDayIsKeptAsAReminderThatStartsOff() throws {
        let run = try XCTUnwrap(StarterHabits.named("Run"))
        let habit = FirstRunHabitFactory.habit(from: FirstRunHabit(starter: run, time: .evening), userId: userId, createdAt: now)
        XCTAssertEqual(habit.reminders.count, 1)
        XCTAssertEqual(habit.reminders.first?.atTime.hour, 19)
        XCTAssertEqual(habit.reminders.first?.enabled, false)
    }

    func testAskedForReminderIsSwitchedOn() throws {
        var choice = FirstRunHabit(starter: try XCTUnwrap(StarterHabits.named("Read")))
        choice.reminder = DateComponents(hour: 21, minute: 45)
        let habit = FirstRunHabitFactory.habit(from: choice, userId: userId, createdAt: now)
        XCTAssertEqual(habit.reminders.first?.atTime.hour, 21)
        XCTAssertEqual(habit.reminders.first?.atTime.minute, 45)
        XCTAssertEqual(habit.reminders.first?.enabled, true)
    }

    func testDaysBecomeTheMatchingRecurrence() {
        XCTAssertEqual(FirstRunHabitFactory.recurrence(days: [1, 2, 3, 4, 5]).frequency, .weekdays)
        XCTAssertEqual(FirstRunHabitFactory.recurrence(days: [6, 7]).frequency, .weekends)
        XCTAssertEqual(FirstRunHabitFactory.recurrence(days: [1, 3, 5]).frequency, .custom)
    }

    func testOwnWordsBecomeATitle() {
        XCTAssertEqual(FirstRunView.title(from: "  learn to juggle "), "Learn to juggle")
    }

    func testHourMapsToPartOfTheDay() {
        XCTAssertEqual(FirstRunTimeOfDay(hour: 7), .morning)
        XCTAssertEqual(FirstRunTimeOfDay(hour: 12), .afternoon)
        XCTAssertEqual(FirstRunTimeOfDay(hour: 20), .evening)
    }

    func testBackendHoldsOnlyTheNewHabits() async throws {
        let backend = DemoHabitBackend(habits: DemoSeed.habits, occurrences: DemoSeed.occurrences())
        let run = try XCTUnwrap(StarterHabits.named("Run"))
        let made = FirstRunHabitFactory.habits(from: FirstRunResult(habits: [FirstRunHabit(starter: run)]), userId: DemoMode.userId, now: now)
        await backend.replaceHabits(made)
        let stored = try await backend.fetchHabits(userId: DemoMode.userId)
        XCTAssertEqual(stored.map(\.title), ["Run"])
    }

    func testMonogramIsTheFirstLetter() {
        XCTAssertEqual(AvatarView.initial(of: " noor"), "N")
        XCTAssertNil(AvatarView.initial(of: "  "))
        XCTAssertNil(AvatarView.initial(of: nil))
    }
}
