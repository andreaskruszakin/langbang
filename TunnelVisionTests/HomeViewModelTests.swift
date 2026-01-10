// import XCTest
// @testable import TunnelVision

// final class HomeViewModelTests: XCTestCase {
//     private struct MockFeedService: VisionFeedServiceProtocol {
//         let pages: [[VisionFeedEntry]]
//         func fetchFriendsVisionFeed(limit: Int, offset: Int) async throws -> [VisionFeedEntry] {
//             let page = offset / max(1, limit)
//             return page < pages.count ? pages[page] : []
//         }
//         func viewerHasActiveVisions() async -> Bool { true }
//     }

//     @MainActor func testRefreshLoadsFirstPage() async {
//         let entry = VisionFeedEntry(
//             id: "u-v-d",
//             user: .init(id: UUID(), username: "u", displayName: "u", avatarURL: nil),
//             vision: .init(id: UUID(), name: "v", emoji: nil),
//             visionGroupId: UUID(),
//             dateKey: "2025-10-15",
//             captureId: UUID(),
//             panels: [],
//             hasIncomplete: false,
//             boostCount: 0,
//             hasBoosted: false,
//             lastEventAt: Date(),
//             isLiked: false,
//             likeCount: 0,
//             latestPostId: nil
//         )
//         let vm = HomeViewModel(
//             feedService: MockFeedService(pages: [[entry]]),
//             postsService: SupabaseManager.shared.postsService,
//             boostsService: BoostsService(client: SupabaseManager.shared.client) { SupabaseManager.shared.currentUser?.id }
//         )
//         await vm.refresh()
//         XCTAssertEqual(vm.entries.count, 1)
//     }

//     @MainActor func testLoadMoreAppends() async {
//         let e1 = VisionFeedEntry(
//             id: "1",
//             user: .init(id: UUID(), username: "u", displayName: "u", avatarURL: nil),
//             vision: .init(id: UUID(), name: "v", emoji: nil),
//             visionGroupId: UUID(),
//             dateKey: "d",
//             captureId: UUID(),
//             panels: [],
//             hasIncomplete: false,
//             boostCount: 0,
//             hasBoosted: false,
//             lastEventAt: Date(),
//             isLiked: false,
//             likeCount: 0,
//             latestPostId: nil
//         )
//         let e2 = VisionFeedEntry(
//             id: "2",
//             user: .init(id: UUID(), username: "u", displayName: "u", avatarURL: nil),
//             vision: .init(id: UUID(), name: "v", emoji: nil),
//             visionGroupId: UUID(),
//             dateKey: "d",
//             captureId: UUID(),
//             panels: [],
//             hasIncomplete: false,
//             boostCount: 0,
//             hasBoosted: false,
//             lastEventAt: Date(),
//             isLiked: false,
//             likeCount: 0,
//             latestPostId: nil
//         )
//         let feed = MockFeedService(pages: [[e1], [e2]])
//         let vm = HomeViewModel(
//             feedService: feed,
//             postsService: SupabaseManager.shared.postsService,
//             boostsService: BoostsService(client: SupabaseManager.shared.client) { SupabaseManager.shared.currentUser?.id }
//         )
//         await vm.refresh()
//         XCTAssertEqual(vm.entries.map { $0.id }, ["1"])
//         await vm.loadMoreIfNeeded(currentId: "1")
//         XCTAssertEqual(vm.entries.map { $0.id }, ["1", "2"])
//     }
// }


