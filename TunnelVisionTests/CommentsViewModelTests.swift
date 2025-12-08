import XCTest
@testable import TunnelVision

final class CommentsViewModelTests: XCTestCase {
    func makeEntry(latestPostId: UUID? = UUID()) -> VisionFeedEntry {
        let user = VisionFeedEntry.User(id: UUID(), username: "tester", displayName: "Tester", avatarURL: nil)
        let vision = VisionFeedEntry.Vision(id: UUID(), name: "Content Creation", emoji: "🧑‍💻")
        let panel = HabitPanel(id: UUID().uuidString, habitId: vision.id, habitName: vision.name, backURL: "https://picsum.photos/400/600", frontURL: nil, createdAt: Date())
        return VisionFeedEntry(
            id: "entry",
            user: user,
            vision: vision,
            visionGroupId: UUID(),
            dateKey: "2025-01-01",
            captureId: UUID(),
            panels: [panel],
            hasIncomplete: false,
            boostCount: 0,
            hasBoosted: false,
            lastEventAt: Date(),
            isLiked: false,
            likeCount: 0,
            latestPostId: latestPostId
        )
    }

    @MainActor func testInitWithFeedEntrySetsHeader() throws {
        let vm = CommentsViewModel(source: .feedEntry(makeEntry()))
        XCTAssertNotNil(vm.postHeader)
    }

    @MainActor func testProfanityFilter() throws {
        let vm = CommentsViewModel(source: .feedEntry(makeEntry()))
        XCTAssertEqual(vm._test_profanityFiltered("shit happens"), "••• happens")
        XCTAssertEqual(vm._test_profanityFiltered("This is Fuck"), "This is •••")
    }

    @MainActor func testLoadMoreWithoutPostIdDoesNotCrash() throws {
        let vm = CommentsViewModel(source: .feedEntry(makeEntry(latestPostId: nil)))
        vm.loadMore() // should be a no-op without crashing
        XCTAssertTrue(true)
    }
}


