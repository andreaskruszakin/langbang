import Foundation
import FamilyControls
import ManagedSettings
import SuperwallKit
import Observation

/// Observable state + validation for HabitCreation and editing.
@MainActor
@Observable
final class HabitCreationViewModel {
    var draft: HabitDraft
    var isSaving: Bool = false
    var errorMessage: String? = nil
    private var visionEmojiLocal: String?
    private var visionIdLocal: UUID?
    private(set) var isLoadingVision: Bool = false
    
    // MARK: - App Blocking
    var appSelection = FamilyActivitySelection()
    private(set) var isLoadingBlocks: Bool = false
    private var initialAppSelection = FamilyActivitySelection()

    private let originalDraft: HabitDraft
    private let originalVisionEmoji: String?
    private let originalVisionId: UUID?
    private var didLoadDefaultVision = false

    private let habitMutationService: HabitMutationService
    let visionService: VisionService
    private let sessionProvider: AuthSessionProviding
    private let reminderScheduler: ReminderScheduler
    private let blockConfigService: HabitBlockConfigService

    /// True when editing an existing habit (vs creating new)
    var isEditing: Bool { draft.isEditing }

    @MainActor
    init(
        habitFacade: HabitFacadeProtocol,
        reminderScheduler: ReminderScheduler = LocalReminderScheduler(),
        initial: HabitDraft = HabitDraft()
    ) {
        self.habitMutationService = habitFacade.actions.mutation
        self.visionService = habitFacade.visionService // HabitFacade should have visionService
        self.sessionProvider = habitFacade.account.auth
        self.reminderScheduler = reminderScheduler
        self.blockConfigService = habitFacade.blockConfigService // HabitFacade should have this
        self.draft = initial
        self.visionEmojiLocal = initial.visionEmoji
        self.visionIdLocal = initial.visionId
        self.originalDraft = initial
        self.originalVisionEmoji = initial.visionEmoji
        self.originalVisionId = initial.visionId
    }
    
    // MARK: - Vision Pre-population
    
    /// Loads the last used vision (or default "Better Me") when creating a new habit.
    /// Call this on view appear for new habit creation only.
    func loadDefaultVisionIfNeeded() async {
        // Skip if editing, already has a vision, or already loaded
        guard !isEditing,
              visionIdLocal == nil,
              !didLoadDefaultVision else { return }
        
        didLoadDefaultVision = true
        isLoadingVision = true
        defer { isLoadingVision = false }
        
        do {
            let vision = try await visionService.fetchLastUsedVision()
            // Only update if still no vision (user might have picked one while loading)
            if visionIdLocal == nil {
                visionIdLocal = vision.id
                visionEmojiLocal = vision.emoji
                draft.visionTag = vision.name
                draft.visionId = vision.id
                draft.visionEmoji = vision.emoji
            }
        } catch {
            #if DEBUG
            print("[HabitCreationVM] Failed to load default vision: \(error)")
            #endif
        }
    }
    
    // MARK: - App Blocking
    
    /// Loads existing app blocks when editing a habit.
    func loadExistingBlocks() async {
        guard let habitId = draft.existingHabitId else { return }
        
        isLoadingBlocks = true
        defer { isLoadingBlocks = false }
        
        do {
            let payloads = try await blockConfigService.fetchBlocks(for: habitId)
            
            // Use unified utility for decoding
            let apps = FamilyActivityUtils.decodeAppTokens(from: FamilyActivityUtils.decodeAppTokens(from: payloads).map { try! JSONEncoder().encode($0) })
            // Wait, I can simplify this in the view model since I have base64 strings in identifiers
            
            appSelection.applicationTokens = FamilyActivityUtils.decodeAppTokens(from: payloads.filter { $0.itemType == .app }.flatMap { $0.identifiers })
            appSelection.categoryTokens = FamilyActivityUtils.decodeCategoryTokens(from: payloads.filter { $0.itemType == .category }.flatMap { $0.identifiers })
            
            initialAppSelection = appSelection
        } catch {
        }
    }
    
    /// Returns true if app selection has changed from initial state
    var hasAppBlockingChanges: Bool {
        appSelection.applicationTokens != initialAppSelection.applicationTokens ||
        appSelection.categoryTokens != initialAppSelection.categoryTokens
    }
    
    /// Returns count of selected apps + categories
    var selectedAppCount: Int {
        appSelection.applicationTokens.count + appSelection.categoryTokens.count
    }
    
    /// Returns true if any apps are selected for blocking
    var hasSelectedApps: Bool {
        !appSelection.applicationTokens.isEmpty || !appSelection.categoryTokens.isEmpty
    }

    var visionEmoji: String? {
        get { visionEmojiLocal }
        set { visionEmojiLocal = newValue }
    }

    var visionId: UUID? {
        get { visionIdLocal }
        set { visionIdLocal = newValue }
    }

    var currentUserId: UUID? {
        sessionProvider.getCurrentSession()?.userId
    }
    
    /// True when current draft differs from the original snapshot (ignores transient id)
    var hasUnsavedChanges: Bool {
        !draft.isSemanticallyEqual(to: originalDraft) ||
        visionEmojiLocal != originalVisionEmoji ||
        visionIdLocal != originalVisionId ||
        hasAppBlockingChanges
    }

    // MARK: Validation
    var isValid: Bool {
        guard !draft.name.trimmed.isEmpty else { return false }
        guard !draft.selectedDays.isEmpty else { return false }
        switch draft.type {
        case .schedule:
            return isScheduleRangeValid
        case .track:
            if draft.goalEnabled {
                return (draft.goalValue ?? 0) > 0 && (draft.goalUnit?.isEmpty == false)
            }
            return true
        case .timer:
            return (draft.durationSeconds ?? 0) > 0
        }
    }

    // MARK: Actions
    func save() async -> Bool {
        guard isValid else {
            if draft.type == .schedule && !isScheduleRangeValid {
                self.errorMessage = "Start and end times cannot be the same."
            } else {
                self.errorMessage = "Please complete all required fields."
            }
            return false
        }
        draft.ensureDefaultEmoji()
        isSaving = true
        defer { isSaving = false }
        do {
            // Sync local fields into draft before saving
            draft.visionEmoji = visionEmojiLocal
            draft.visionId = visionIdLocal

            let habitId: UUID
            if let existingId = draft.existingHabitId {
                // UPDATE existing habit
                let updated = try await habitMutationService.updateHabit(id: existingId, from: draft)
                habitId = updated.id
                // Post notification so lists refresh
                NotificationCenter.default.post(name: .habitUpdated, object: habitId)
            } else {
                // CREATE new habit
                let created = try await habitMutationService.createHabit(from: draft)
                habitId = created.id
                NotificationCenter.default.post(name: .habitCreated, object: habitId)
            }

            // Save app blocks if any selected or if changed (to clear them)
            if hasSelectedApps || hasAppBlockingChanges {
                let payloads = FamilyActivityUtils.encodeSelection(appSelection, for: habitId)
                try await blockConfigService.replaceBlocks(for: habitId, payloads: payloads)
            }

            // Handle local notification reminders with personalized copy
            if draft.reminderOn {
                // For schedule, default to fromTime; else reminderAt; fallback 9:00
                let defaultTime = DateComponents(hour: 9, minute: 0)
                let time = draft.reminderAt ?? draft.fromTime ?? defaultTime
                
                let streak = 0
                
                // Build goal text for track habits
                var goalText: String?
                if draft.type == .track, draft.goalEnabled,
                   let value = draft.goalValue, let unit = draft.goalUnit {
                    goalText = "\(value) \(unit)"
                }
                
                // Enable pre-reminders (15 min heads up) for schedule habits
                let enablePreReminder = draft.type == .schedule
                
                await reminderScheduler.schedule(
                    id: habitId,
                    name: draft.name,
                        emoji: draft.emoji,
                        days: draft.selectedDays,
                    time: time,
                    habitType: draft.type,
                    currentStreak: streak,
                    goal: goalText,
                    visionTag: draft.visionTag,
                    enablePreReminder: enablePreReminder
                    )
            } else {
                // Remove reminder if turned off (both for new and edited habits)
                await reminderScheduler.cancel(id: habitId)
            }
            return true
        } catch {
            self.errorMessage = error.localizedDescription
            return false
        }
    }
}

// MARK: - Helpers
private extension HabitCreationViewModel {
    var isScheduleRangeValid: Bool {
        guard let startMinutes = minutes(draft.fromTime),
              let endMinutes = minutes(draft.toTime) else { return false }
        // Allow overnight schedules (e.g., 22:00 to 06:00) - end can be "earlier" than start
        // Only invalid if they're exactly the same time
        return startMinutes != endMinutes
    }
    
    func minutes(_ components: DateComponents?) -> Int? {
        guard let hour = components?.hour else { return nil }
        let minute = components?.minute ?? 0
        return hour * 60 + minute
    }

    func isNetworkError(_ error: Error) -> Bool {
        let nsError = error as NSError
        let networkCodes = [
            NSURLErrorNotConnectedToInternet,
            NSURLErrorNetworkConnectionLost,
            NSURLErrorTimedOut,
            NSURLErrorCannotConnectToHost
        ]
        return networkCodes.contains(nsError.code) || nsError.domain == NSURLErrorDomain
    }
}
