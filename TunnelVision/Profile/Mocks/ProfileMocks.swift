import Foundation

@MainActor
enum ProfileMocks {
    static func viewModel() -> ProfileViewModel {
        let vm = ProfileViewModel()
        vm.setPreviewData()
        return vm
    }
}

// MARK: - Preview-only helpers
@MainActor extension ProfileViewModel {
    func setPreviewData() {
        self.displayName = "Pukha"
        self.username = "pukhadavid"
        self.avatarURL = nil
        self.streakDays = 7
        self.habitsDone = 50
        self.visions = [
            .init(id: UUID(), title: "Founder mode", emoji: "👨🏼‍🚀", completed: 4, total: 5),
            .init(id: UUID(), title: "Peak physique", emoji: "🥷🏻", completed: 5, total: 5)
        ]
        self.posts = (0..<9).map { _ in
            .init(
                id: UUID(),
                backURL: "https://picsum.photos/800/1200",
                frontURL: "https://picsum.photos/200/300",
                likeCount: 0,
                createdAt: Date(),
                captureId: UUID(),
                visionId: UUID()
            )
        }
    }
}


