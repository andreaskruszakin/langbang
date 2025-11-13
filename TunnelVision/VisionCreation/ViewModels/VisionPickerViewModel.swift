import SwiftUI
import FamilyControls
import ManagedSettings

/// Abstraction for persistence & deletion that `VisionPickerViewModel` coordinates with.
protocol VisionManaging {
    func deleteVision(id: UUID) async throws
    func upsertVision(userId: UUID, visionId: UUID?, name: String, emoji: String) async throws -> UUID
    func replaceBlocks(for visionId: UUID, payloads: [VisionBlockPayload]) async throws
    func fetchBlocks(for visionId: UUID) async throws -> [VisionBlockPayload]
}

/// Handles Screen Time backing stores (to be implemented alongside the service layer).
protocol VisionScreenTimeManaging {
    func refreshShielding(for selection: FamilyActivitySelection) async throws
    func blocks(for visionId: UUID, selection: FamilyActivitySelection) -> [VisionBlockPayload]
    func selection(from blocks: [VisionBlockPayload]) -> FamilyActivitySelection
}

/// Sheet view model responsible for creating or editing a vision.
@MainActor
final class VisionPickerViewModel: ObservableObject {
    enum Mode {
        case create
        case edit(id: UUID)
    }

    @Published var name: String
    @Published var emoji: String
    @Published var selection: FamilyActivitySelection
    @Published var selectedVision: VisionGroup? {
        didSet {
            guard selectedVision?.id != oldValue?.id else { return }
            guard let selectedVision else { return }
            name = selectedVision.name
            if let emoji = selectedVision.emoji, !emoji.isEmpty {
                self.emoji = emoji
            }
            mode = .edit(id: selectedVision.id)
            Task { await loadSelection(for: selectedVision.id) }
        }
    }

    @Published var isFamilyPickerPresented = false
    @Published private(set) var authorizationStatus: AuthorizationStatus = .notDetermined
    @Published var isSaving = false
    @Published var isDeleting = false
    @Published var errorMessage: String?
    @Published var showDeleteConfirmation = false

    @Published private(set) var mode: Mode
    let userId: UUID?

    private let service: VisionManaging
    private let screenTimeManager: VisionScreenTimeManaging
    private let defaultEmoji: String

    var currentVisionId: UUID? {
        switch mode {
        case .create:
            return nil
        case .edit(let id):
            return id
        }
    }

    init(
        mode: Mode,
        initialName: String,
        initialEmoji: String,
        initialSelection: FamilyActivitySelection,
        userId: UUID?,
        service: VisionManaging,
        screenTimeManager: VisionScreenTimeManaging
    ) {
        self.mode = mode
        self.name = initialName
        self.emoji = initialEmoji
        self.selection = initialSelection
        switch mode {
        case .create:
            self.selectedVision = nil
        case .edit(let id):
            self.selectedVision = VisionGroup(id: id, name: initialName, emoji: initialEmoji)
        }
        self.userId = userId
        self.service = service
        self.screenTimeManager = screenTimeManager
        self.defaultEmoji = initialEmoji

        Task { await refreshAuthorizationStatus() }
        if case .edit(let id) = mode {
            Task { await loadSelection(for: id) }
        }
    }

    // MARK: - Family Controls

    func refreshAuthorizationStatus() async {
        authorizationStatus = AuthorizationCenter.shared.authorizationStatus
    }

    func beginSelectingApps() {
        switch authorizationStatus {
        case .approved:
            isFamilyPickerPresented = true
        case .notDetermined, .denied:
            Task { await requestFamilyControls() }
        @unknown default:
            break
        }
    }

    func requestFamilyControls() async {
        do {
            try await AuthorizationCenter.shared.requestAuthorization(for: .individual)
            await refreshAuthorizationStatus()
            if authorizationStatus == .approved {
                isFamilyPickerPresented = true
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func updateSelection(_ newSelection: FamilyActivitySelection) {
        selection = newSelection
    }
    
    func beginCreateNewVision() {
        selectedVision = nil
        name = ""
        emoji = defaultEmoji
        mode = .create
        selection = FamilyActivitySelection()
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
            selection = FamilyActivitySelection()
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
            let blocks = screenTimeManager.blocks(for: visionId, selection: selection)
            try await service.replaceBlocks(for: visionId, payloads: blocks)
            try await screenTimeManager.refreshShielding(for: selection)
            await loadSelection(for: visionId) // Refresh counts/debug after save
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func loadSelection(for visionId: UUID) async {
        do {
            let blocks = try await service.fetchBlocks(for: visionId)
            let decoded = screenTimeManager.selection(from: blocks)
            #if DEBUG
            print("[VisionPickerViewModel] Loaded \(blocks.count) block rows for vision \(visionId)")
            blocks.forEach { block in
                print("  • type=\(block.itemType.rawValue) identifiers=\(block.identifiers)")
            }
            print("[VisionPickerViewModel] Decoded selection apps=\(decoded.applicationTokens.count) categories=\(decoded.categoryTokens.count) domains=\(decoded.webDomainTokens.count)")
            #endif
            selection = decoded
        } catch {
            #if DEBUG
            print("❌ [VisionPickerViewModel] Failed to load selection for \(visionId): \(error)")
            #endif
        }
    }
}

