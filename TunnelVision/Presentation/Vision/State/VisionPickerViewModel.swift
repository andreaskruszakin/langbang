import SwiftUI
import Observation
import Foundation

/// Sheet view model responsible for creating or editing a vision.
@MainActor
@Observable
final class VisionPickerViewModel {
    enum Mode: Equatable {
        case create
        case edit(id: UUID)
    }

    var name: String
    var emoji: String
    var visionColor: Color
    var selectedVision: VisionGroup? {
        didSet {
            guard selectedVision?.id != oldValue?.id else { return }
            guard let selectedVision else { return }
            name = selectedVision.name
            if let emoji = selectedVision.emoji, !emoji.isEmpty {
                self.emoji = emoji
            }
            if let colorHex = selectedVision.colorHex, let color = ColorHex.fromHex(colorHex) {
                visionColor = color
            } else {
                visionColor = .clear
            }
            originalName = name
            originalEmoji = emoji
            originalColorHex = currentColorHex
            mode = .edit(id: selectedVision.id)
        }
    }

    var isSaving = false
    var isDeleting = false
    var errorMessage: String?
    var showDeleteConfirmation = false

    private(set) var mode: Mode
    let userId: UUID?

    private let service: any VisionServiceProtocol
    private let subscriptionManager: SubscriptionManagerProtocol
    private let keyboardDismisser: KeyboardDismissingProtocol
    private let habitEventsBus: HabitEventsBusType
    private let defaultEmoji: String
    private var originalName: String
    private var originalEmoji: String
    private var originalColorHex: String?

    var currentVisionId: UUID? {
        switch mode {
        case .create:
            return nil
        case .edit(let id):
            return id
        }
    }
    
    /// True when name, emoji, or color has changed from initial values
    var hasUnsavedChanges: Bool {
        name != originalName || emoji != originalEmoji || currentColorHex != originalColorHex
    }

    init(
        mode: Mode,
        initialName: String,
        initialEmoji: String,
        initialColorHex: String?,
        userId: UUID?,
        service: any VisionServiceProtocol,
        subscriptionManager: SubscriptionManagerProtocol,
        keyboardDismisser: KeyboardDismissingProtocol,
        habitEventsBus: HabitEventsBusType = HabitEventsBus()
    ) {
        self.mode = mode
        self.name = initialName
        self.emoji = initialEmoji
        self.originalName = initialName
        self.originalEmoji = initialEmoji
        let resolvedColor = initialColorHex.flatMap(ColorHex.fromHex) ?? (mode == .create ? .green : .clear)
        self.visionColor = resolvedColor
        self.originalColorHex = ColorHex.toHex(resolvedColor)
        switch mode {
        case .create:
            self.selectedVision = nil
        case .edit(let id):
            self.selectedVision = VisionGroup(id: id, name: initialName, emoji: initialEmoji, colorHex: initialColorHex)
        }
        self.userId = userId
        self.service = service
        self.subscriptionManager = subscriptionManager
        self.keyboardDismisser = keyboardDismisser
        self.habitEventsBus = habitEventsBus
        self.defaultEmoji = initialEmoji
    }

    func beginCreateNewVision() {
        selectedVision = nil
        name = ""
        emoji = defaultEmoji
        visionColor = .green
        mode = .create
    }

    func canCreateVision(currentCount: Int) -> Bool {
        subscriptionManager.canCreateVision(currentCount: currentCount)
    }

    func dismissKeyboard() {
        keyboardDismisser.dismissKeyboard()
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
            habitEventsBus.send(.updated(nil))
            habitEventsBus.send(.visionUpdated(id))
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // MARK: - Save

    func saveVision() async {
        let trimmedName = name.trimmed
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
                visionId = try await service.upsertVision(
                    userId: userId,
                    visionId: nil,
                    name: trimmedName,
                    emoji: emoji,
                    colorHex: currentColorHex
                )
                mode = .edit(id: visionId)
                selectedVision = VisionGroup(id: visionId, name: trimmedName, emoji: emoji, colorHex: currentColorHex)
            case .edit(let id):
                visionId = try await service.upsertVision(
                    userId: userId,
                    visionId: id,
                    name: trimmedName,
                    emoji: emoji,
                    colorHex: currentColorHex
                )
                selectedVision = VisionGroup(id: visionId, name: trimmedName, emoji: emoji, colorHex: currentColorHex)
            }
            habitEventsBus.send(.visionUpdated(visionId))
            // Screen Time integration removed – in the future we may attach
            // app-blocking rules here again.
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private var currentColorHex: String? {
        ColorHex.toHex(visionColor)
    }
}
