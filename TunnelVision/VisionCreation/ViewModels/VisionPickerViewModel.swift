import SwiftUI

/// Abstraction for persistence & deletion that `VisionPickerViewModel` coordinates with.
protocol VisionManaging {
    func deleteVision(id: UUID) async throws
    func upsertVision(userId: UUID, visionId: UUID?, name: String, emoji: String) async throws -> UUID
    func replaceBlocks(for visionId: UUID, payloads: [VisionBlockPayload]) async throws
    func fetchBlocks(for visionId: UUID) async throws -> [VisionBlockPayload]
}

/// Sheet view model responsible for creating or editing a vision.
@MainActor
final class VisionPickerViewModel: ObservableObject {
    enum Mode: Equatable {
        case create
        case edit(id: UUID)
    }

    @Published var name: String
    @Published var emoji: String
    @Published var selectedVision: VisionGroup? {
        didSet {
            guard selectedVision?.id != oldValue?.id else { return }
            guard let selectedVision else { return }
            name = selectedVision.name
            if let emoji = selectedVision.emoji, !emoji.isEmpty {
                self.emoji = emoji
            }
            mode = .edit(id: selectedVision.id)
        }
    }

    @Published var isSaving = false
    @Published var isDeleting = false
    @Published var errorMessage: String?
    @Published var showDeleteConfirmation = false

    @Published private(set) var mode: Mode
    let userId: UUID?

    private let service: VisionManaging
    private let defaultEmoji: String
    private let originalName: String
    private let originalEmoji: String

    var currentVisionId: UUID? {
        switch mode {
        case .create:
            return nil
        case .edit(let id):
            return id
        }
    }
    
    /// True when name or emoji has changed from initial values
    var hasUnsavedChanges: Bool {
        name != originalName || emoji != originalEmoji
    }

    init(
        mode: Mode,
        initialName: String,
        initialEmoji: String,
        userId: UUID?,
        service: VisionManaging
    ) {
        self.mode = mode
        self.name = initialName
        self.emoji = initialEmoji
        self.originalName = initialName
        self.originalEmoji = initialEmoji
        switch mode {
        case .create:
            self.selectedVision = nil
        case .edit(let id):
            self.selectedVision = VisionGroup(id: id, name: initialName, emoji: initialEmoji)
        }
        self.userId = userId
        self.service = service
        self.defaultEmoji = initialEmoji
    }

    func beginCreateNewVision() {
        selectedVision = nil
        name = ""
        emoji = defaultEmoji
        mode = .create
    }

    // MARK: - Delete

    func confirmDelete() {
        showDeleteConfirmation = true
    }

    func deleteVision() async {
        guard case let .edit(id) = mode else { return }
        isDeleting = true
        defer { isDeleting = false }
        do {
            try await service.deleteVision(id: id)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // MARK: - Save

    func saveVision() async {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else {
            errorMessage = "Please provide a name for this vision."
            return
        }
        guard let userId else {
            errorMessage = "You need to be signed in to save."
            return
        }

        isSaving = true
        defer { isSaving = false }

        do {
            let visionId: UUID
            switch mode {
            case .create:
                visionId = try await service.upsertVision(userId: userId, visionId: nil, name: trimmedName, emoji: emoji)
                mode = .edit(id: visionId)
                selectedVision = VisionGroup(id: visionId, name: trimmedName, emoji: emoji)
            case .edit(let id):
                visionId = try await service.upsertVision(userId: userId, visionId: id, name: trimmedName, emoji: emoji)
                selectedVision = VisionGroup(id: visionId, name: trimmedName, emoji: emoji)
            }
            // Screen Time integration removed – in the future we may attach
            // app-blocking rules here again.
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

