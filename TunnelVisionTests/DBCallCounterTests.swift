import XCTest
@testable import TunnelVision

final class DBCallCounterTests: XCTestCase {
    func testCountsIncrementsInScope() async throws {
        let (value, count) = try await DBCallCounter.withCount(label: "test") {
            DBCallCounter.increment()
            DBCallCounter.increment()
            return 42
        }
        XCTAssertEqual(value, 42)
        #if DEBUG
        XCTAssertEqual(count, 2)
        #else
        XCTAssertEqual(count, 0)
        #endif
    }
}
