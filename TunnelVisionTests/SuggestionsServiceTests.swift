import XCTest
@testable import TunnelVision

final class SuggestionsServiceTests: XCTestCase {
    private let service = SuggestionsService()

    func testMakeDraftDrinkWaterIsTrackWithCups() {
        let draft = service.makeDraft(for: "💧 Drink water")
        XCTAssertEqual(draft.type, .track)
        XCTAssertTrue(draft.goalEnabled)
        XCTAssertEqual(draft.goalValue, 8)
        XCTAssertEqual(draft.goalUnit, "cups")
    }

    func testMakeDraftSleepEarlyIsSchedule() {
        let draft = service.makeDraft(for: "🛌 Sleep early")
        XCTAssertEqual(draft.type, .schedule)
        XCTAssertEqual(draft.fromTime?.hour, 22)
        XCTAssertEqual(draft.fromTime?.minute, 0)
        XCTAssertEqual(draft.toTime?.hour, 6)
        XCTAssertEqual(draft.toTime?.minute, 0)
    }

    func testMakeDraftReadIsTimer() {
        let draft = service.makeDraft(for: "📚 Read")
        XCTAssertEqual(draft.type, .timer)
        XCTAssertEqual(draft.durationSeconds, 20 * 60)
    }
}
