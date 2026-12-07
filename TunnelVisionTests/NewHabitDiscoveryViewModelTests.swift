import XCTest
@testable import TunnelVision

final class NewHabitDiscoveryViewModelTests: XCTestCase {

    @MainActor
    func testMakeDraftStripsDurationFromName() {
        let vm = NewHabitDiscoveryViewModel()
        let suggestion = NewHabitDiscoverySuggestion(
            category: .popular,
            title: "Do 60 minutes of deep work",
            quote: nil,
            author: nil
        )

        let draft = vm.makeDraft(for: suggestion)

        XCTAssertEqual(draft.name, "Deep work")
    }

    @MainActor
    func testScheduleCueInAnyCategoryIsSchedule() {
        let vm = NewHabitDiscoveryViewModel()
        let suggestion = NewHabitDiscoverySuggestion(
            category: .popular,
            title: "No social media before 10am",
            quote: nil,
            author: nil
        )

        let draft = vm.makeDraft(for: suggestion)

        XCTAssertEqual(draft.type, .schedule)
    }

    @MainActor
    func testNoExplicitDurationDefaultsToTrackWithoutGoal() {
        let vm = NewHabitDiscoveryViewModel()
        let suggestion = NewHabitDiscoverySuggestion(
            category: .exerciseMovement,
            title: "Boxing",
            quote: nil,
            author: nil
        )

        let draft = vm.makeDraft(for: suggestion)

        XCTAssertEqual(draft.type, .track)
        XCTAssertFalse(draft.goalEnabled)
        XCTAssertNil(draft.goalValue)
        XCTAssertNil(draft.goalUnit)
        XCTAssertNil(draft.durationSeconds)
    }

    @MainActor
    func testExplicitDurationUsesTimer() {
        let vm = NewHabitDiscoveryViewModel()
        let suggestion = NewHabitDiscoverySuggestion(
            category: .learningAndSkills,
            title: "Read 20 minutes",
            quote: nil,
            author: nil
        )

        let draft = vm.makeDraft(for: suggestion)

        XCTAssertEqual(draft.type, .timer)
        XCTAssertNotNil(draft.durationSeconds)
    }

    @MainActor
    func testAutofillDraftUsesRandomEmojiInsteadOfTemplateEmoji() {
        let vm = NewHabitDiscoveryViewModel()
        vm.searchText = "Boxing"

        guard let option = vm.smartAutofillOptions.first(where: { $0.template == .track }) else {
            XCTFail("Missing track autofill option")
            return
        }

        let draft = vm.makeDraft(for: option)

        XCTAssertFalse(["✅", "⏱️", "🗓️"].contains(draft.emoji ?? ""))
    }

    @MainActor
    func testCustomDraftUsesRandomEmojiInsteadOfTemplateEmoji() {
        let vm = NewHabitDiscoveryViewModel()

        let draft = vm.makeCustomDraft()

        XCTAssertFalse(["✅", "⏱️", "🗓️"].contains(draft.emoji ?? ""))
    }

    @MainActor
    func testDiscoverySuggestionsDoNotExposeScheduleHabits() {
        let vm = NewHabitDiscoveryViewModel()

        var surfacedSuggestions = vm.featuredSuggestions + vm.rowSuggestions

        for category in vm.categories where category != .popular {
            vm.selectedCategory = category
            surfacedSuggestions.append(contentsOf: vm.featuredSuggestions)
            surfacedSuggestions.append(contentsOf: vm.rowSuggestions)
        }

        XCTAssertFalse(surfacedSuggestions.isEmpty)

        for suggestion in surfacedSuggestions {
            let draft = vm.makeDraft(for: suggestion)
            XCTAssertNotEqual(
                draft.type,
                .schedule,
                "Discovery surfaced schedule suggestion: \(suggestion.title)"
            )
        }
    }
}
