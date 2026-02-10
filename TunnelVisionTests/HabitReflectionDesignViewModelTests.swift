import XCTest
@testable import TunnelVision

final class HabitReflectionDesignViewModelTests: XCTestCase {
    @MainActor
    func testSaveReflectionPersistsAndSetsTimestamp() async {
        let habitId = UUID(uuidString: "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa")!
        let userId = UUID(uuidString: "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb")!
        let savedId = UUID(uuidString: "cccccccc-cccc-cccc-cccc-cccccccccccc")!

        let repository = MockHabitReflectionRepository(
            createResult: HabitReflectionSummary(
                id: savedId,
                habitId: habitId,
                userId: userId,
                question: "How did the goal go?",
                headline: "How did the goal go?",
                note: "I finished the hard part.",
                createdAt: Date(),
                updatedAt: Date(),
                messageCount: 0
            )
        )

        let vm = HabitReflectionDesignViewModel(
            layout: .compose,
            habitId: habitId,
            question: "How did the goal go?",
            headline: "How did the goal go?",
            draftText: "I finished the hard part.",
            availabilityProvider: TestAIAvailabilityProvider(availability: .available),
            aiGenerator: TestReflectionGenerator(reply: "Follow-up"),
            fallbackGenerator: TestReflectionGenerator(reply: "Fallback"),
            reflectionRepository: repository,
            sessionProvider: TestSessionProvider(userId: userId)
        )

        let didSave = await vm.saveReflection()

        XCTAssertTrue(didSave)
        XCTAssertEqual(vm.layout, .conversation)
        XCTAssertNotNil(vm.timestampText)
        XCTAssertEqual(vm.lastSavedReflectionID, savedId)

        let request = await repository.latestCreateRequest
        XCTAssertEqual(request?.habitId, habitId)
        XCTAssertEqual(request?.userId, userId)
        XCTAssertEqual(request?.note, "I finished the hard part.")
    }

    @MainActor
    func testGoDeeperAddsUserAndCoachMessages() async {
        let vm = HabitReflectionDesignViewModel(
            layout: .compose,
            question: "How did the goal go?",
            headline: "How did the goal go?",
            draftText: "I had trouble getting started.",
            availabilityProvider: TestAIAvailabilityProvider(availability: .available),
            aiGenerator: TestReflectionGenerator(reply: "What tiny trigger could make starting easier tomorrow?"),
            fallbackGenerator: TestReflectionGenerator(reply: "Fallback")
        )

        vm.goDeeper(using: .blocker)

        try? await Task.sleep(nanoseconds: 1_000_000_000)

        XCTAssertEqual(vm.layout, .conversation)
        XCTAssertTrue(vm.draftText.isEmpty)
        XCTAssertFalse(vm.isThinking)
        XCTAssertEqual(vm.messages.count, 2)
        XCTAssertEqual(vm.messages.first?.role, .user)
        XCTAssertEqual(vm.messages.last?.role, .coach)
        XCTAssertFalse(vm.messages.last?.text.isEmpty ?? true)
    }
}

private struct TestAIAvailabilityProvider: AIModelAvailabilityProviding {
    let availability: AIModelAvailability

    func currentAvailability() -> AIModelAvailability {
        availability
    }
}

private struct TestReflectionGenerator: HabitReflectionGenerating {
    let reply: String

    func followUp(for userText: String) async throws -> String {
        reply
    }
}

private struct TestSessionProvider: AuthSessionProviding {
    let userId: UUID

    func getCurrentSession() -> UserSession? {
        UserSession(userId: userId, email: "test@tunnelvision.app")
    }
}

private actor MockHabitReflectionRepository: HabitReflectionRepositoryProtocol {
    let createResult: HabitReflectionSummary
    private(set) var latestCreateRequest: HabitReflectionCreateRequest?

    init(createResult: HabitReflectionSummary) {
        self.createResult = createResult
    }

    func fetchReflections(userId: UUID, habitId: UUID, limit: Int) async throws -> [HabitReflectionSummary] {
        []
    }

    func fetchReflectionDetail(userId: UUID, reflectionId: UUID) async throws -> HabitReflectionDetail {
        HabitReflectionDetail(
            id: reflectionId,
            habitId: UUID(),
            userId: userId,
            question: "How did the goal go?",
            headline: "How did the goal go?",
            note: "",
            createdAt: Date(),
            updatedAt: Date(),
            messages: []
        )
    }

    func createReflection(_ request: HabitReflectionCreateRequest) async throws -> HabitReflectionSummary {
        latestCreateRequest = request
        return createResult
    }

    func deleteReflection(userId: UUID, reflectionId: UUID) async throws { }
}
