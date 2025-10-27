import XCTest
@testable import TunnelVision

final class LeaderboardViewModelTests: XCTestCase {
    func testSortingByMetric() async throws {
        let vm = LeaderboardViewModel(service: MockLeaderboardService())
        await vm.load()
        XCTAssertEqual(vm.entries.first?.streaks, 33)

        vm.metric = .proofsTaken
        try await Task.sleep(nanoseconds: 250_000_000)
        XCTAssertEqual(vm.entries.first?.proofsTaken, 61)

        vm.metric = .habitsDone
        try await Task.sleep(nanoseconds: 250_000_000)
        XCTAssertEqual(vm.entries.first?.habitsDone, 140)
    }
}


