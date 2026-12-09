import XCTest
@testable import StudyEngine

/// The arithmetic in Bang's line on onboarding's Result screen: one new word a round, thirty days,
/// so the daily pick of 1, 3 or 6 rounds reads 30, 90 or 180 words a month.
final class DailyGoalTests: XCTestCase {
    func testWordsPerMonthFollowTheRounds() {
        XCTAssertEqual(DailyGoal.allCases.map(\.wordsPerMonth), [30, 90, 180])
    }

    func testOneRoundReadsWithoutAPlural() {
        XCTAssertEqual(DailyGoal.one.label, "1 round")
        XCTAssertEqual(DailyGoal.six.label, "6 rounds")
    }
}
