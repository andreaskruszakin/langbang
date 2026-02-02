import Foundation

struct MockProfileStatusProvider: ProfileStatusProviding {
    func profileStatus(for id: UUID) async throws -> ProfileStatus { .complete }
}

@MainActor
struct MockVisionProvider: OnboardingVisionProviding {
    func setOnboardingVision(name: String?, emoji: String?) { }
}
