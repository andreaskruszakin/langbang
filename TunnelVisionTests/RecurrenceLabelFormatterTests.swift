import XCTest
@testable import TunnelVision

final class RecurrenceLabelFormatterTests: XCTestCase {
    func testLabelDaily() {
        let label = RecurrenceLabelFormatter.label(for: Set(1...7))
        XCTAssertEqual(label, "Daily")
    }

    func testLabelWeekdays() {
        let label = RecurrenceLabelFormatter.label(for: Set([1, 2, 3, 4, 5]))
        XCTAssertEqual(label, "Weekdays")
    }

    func testLabelSingleDay() {
        let label = RecurrenceLabelFormatter.label(for: [2])
        XCTAssertEqual(label, "Every Tue")
    }

    func testLabelMultipleDays() {
        let label = RecurrenceLabelFormatter.label(for: Set([2, 4, 6]))
        XCTAssertEqual(label, "Every Tue, Thu, Sat")
    }
}
