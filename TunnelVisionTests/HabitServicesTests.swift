import XCTest
@testable import TunnelVision

// The feed mapping, etag, offline queue and habit cache services these tests once covered were
// removed with the move to the local repository, so only the pure helpers stay tested here.

// MARK: - Recurrence label tests

final class RecurrenceLabelTests: XCTestCase {

    func testRecurrenceLabelEmptyReturnsPlaceholder() {
        // Empty days returns empty string (placeholder) by default to suppress "Custom" flicker
        XCTAssertEqual(RecurrenceLabelFormatter.label(for: []), "")
        XCTAssertEqual(RecurrenceLabelFormatter.label(for: [], placeholder: "Loading..."), "Loading...")
        XCTAssertEqual(RecurrenceLabelFormatter.label(for: [], placeholder: "Custom"), "Custom")
    }

    func testRecurrenceLabelDaily() {
        XCTAssertEqual(RecurrenceLabelFormatter.label(for: Set(1...7)), "Daily")
    }

    func testRecurrenceLabelWeekdays() {
        XCTAssertEqual(RecurrenceLabelFormatter.label(for: Set([1, 2, 3, 4, 5])), "Weekdays")
    }

    func testRecurrenceLabelWeekends() {
        XCTAssertEqual(RecurrenceLabelFormatter.label(for: Set([6, 7])), "Weekends")
    }

    func testRecurrenceLabelSingleDay() {
        XCTAssertEqual(RecurrenceLabelFormatter.label(for: Set([2])), "Every Tue")
    }

    func testRecurrenceLabelMultipleDays() {
        XCTAssertEqual(RecurrenceLabelFormatter.label(for: Set([1, 3, 5])), "Every Mon, Wed, Fri")
    }

    func testRecurrenceLabelNTimesPerWeek() {
        XCTAssertEqual(RecurrenceLabelFormatter.label(for: Set([1, 2, 3, 4])), "4x/week")
    }
}

// MARK: - DayKeyUtils Tests

final class DayKeyUtilsTests: XCTestCase {

    func testValidDayKey() {
        XCTAssertTrue(DayKeyUtils.isValid("2025-12-06"))
        XCTAssertTrue(DayKeyUtils.isValid("2000-01-01"))
    }

    func testInvalidDayKey() {
        XCTAssertFalse(DayKeyUtils.isValid(""))
        XCTAssertFalse(DayKeyUtils.isValid("2025-1-1"))
        XCTAssertFalse(DayKeyUtils.isValid("not-a-date"))
        XCTAssertFalse(DayKeyUtils.isValid("2025/12/06"))
    }

    func testNormalizeDayKeys() {
        let keys = ["2025-12-06", "2025-12-06", "  2025-12-07  ", "invalid"]
        let normalized = DayKeyUtils.normalize(keys)
        XCTAssertEqual(normalized, ["2025-12-06", "2025-12-07"])
    }

    func testSanitizeDayKey() {
        let sanitized = DayKeyUtils.sanitize("  2025-12-06  ")
        XCTAssertEqual(sanitized, "2025-12-06")
    }
}

// MARK: - DST Tests

final class DSTTests: XCTestCase {

    func testDayKeyWithDifferentTimezones() {
        // Test that dayKey is computed correctly for different timezones
        let date = Date() // current date
        
        let utcKey = DayKeyUtils.dayKey(date, timeZone: TimeZone(identifier: "UTC")!)
        let laKey = DayKeyUtils.dayKey(date, timeZone: TimeZone(identifier: "America/Los_Angeles")!)
        
        // Keys might differ depending on current time; just verify format
        XCTAssertEqual(utcKey.count, 10)
        XCTAssertEqual(laKey.count, 10)
        XCTAssertTrue(DayKeyUtils.isValid(utcKey))
        XCTAssertTrue(DayKeyUtils.isValid(laKey))
    }

    func testDayKeyAroundMidnight() {
        // Create a date that's 23:30 UTC on Dec 6
        var components = DateComponents()
        components.year = 2025
        components.month = 12
        components.day = 6
        components.hour = 23
        components.minute = 30
        components.timeZone = TimeZone(identifier: "UTC")
        
        let cal = Calendar(identifier: .gregorian)
        guard let date = cal.date(from: components) else {
            XCTFail("Could not create date")
            return
        }
        
        let utcKey = DayKeyUtils.dayKey(date, timeZone: TimeZone(identifier: "UTC")!)
        XCTAssertEqual(utcKey, "2025-12-06")
        
        // In Tokyo (UTC+9), this would be Dec 7 08:30
        let tokyoKey = DayKeyUtils.dayKey(date, timeZone: TimeZone(identifier: "Asia/Tokyo")!)
        XCTAssertEqual(tokyoKey, "2025-12-07")
    }
}
