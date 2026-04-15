import Foundation
import FamilyControls
import ManagedSettings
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
    private var visionColorHexLocal: String?
    private(set) var isLoadingVision: Bool = false
    
    // MARK: - App Blocking
    var appSelection = FamilyActivitySelection()
    private(set) var isLoadingBlocks: Bool = false
    private var initialAppSelection = FamilyActivitySelection()

    private let originalDraft: HabitDraft
    private let originalVisionEmoji: String?
    private let originalVisionId: UUID?
    private var didLoadDefaultVision = false

    private let habitMutationService: HabitMutationServiceProtocol
    let visionService: any VisionServiceProtocol
    private let sessionProvider: any AuthSessionProviding
    private let reminderScheduler: ReminderScheduler
    private let blockConfigService: HabitBlockConfigServiceProtocol
    private let analyticsService: AnalyticsServiceProtocol?
    private let healthLinkRepository: HabitHealthLinkRepositoryProtocol
    private let healthDataService: HabitHealthDataServiceProtocol
    private let subscriptionManager: SubscriptionManagerProtocol
    private let keyboardDismisser: KeyboardDismissingProtocol
    private let habitEventsBus: HabitEventsBusType

    /// True when editing an existing habit (vs creating new)
    var isEditing: Bool { draft.isEditing }

    @MainActor
    init(
        habitFacade: HabitFacadeProtocol,
        analyticsService: AnalyticsServiceProtocol? = nil,
        healthLinkRepository: HabitHealthLinkRepositoryProtocol,
        healthDataService: HabitHealthDataServiceProtocol,
        subscriptionManager: SubscriptionManagerProtocol,
        keyboardDismisser: KeyboardDismissingProtocol,
        reminderScheduler: ReminderScheduler = LocalReminderScheduler(),
        habitEventsBus: HabitEventsBusType = HabitEventsBus(),
        initial: HabitDraft = HabitDraft()
    ) {
        self.habitMutationService = habitFacade.actions.mutation
        self.visionService = habitFacade.visionService
        self.sessionProvider = habitFacade.account.auth
        self.analyticsService = analyticsService
        self.reminderScheduler = reminderScheduler
        self.blockConfigService = habitFacade.blockConfigService
        self.healthLinkRepository = healthLinkRepository
        self.healthDataService = healthDataService
        self.subscriptionManager = subscriptionManager
        self.keyboardDismisser = keyboardDismisser
        self.habitEventsBus = habitEventsBus
        self.draft = initial
        self.visionEmojiLocal = initial.visionEmoji
        self.visionIdLocal = initial.visionId
        self.visionColorHexLocal = nil
        self.originalDraft = initial
        self.originalVisionEmoji = initial.visionEmoji
        self.originalVisionId = initial.visionId
    }
    
    // MARK: - Vision Pre-population
    
    /// Pre-fills the habit draft with the user's most recently used vision, *only if*
    /// they already have at least one vision. We no longer auto-create a default
    /// "Best Version" group — users without a vision get a nil visionId and can
    /// opt in later from the habit detail screen.
    func loadDefaultVisionIfNeeded() async {
        guard !isEditing,
              visionIdLocal == nil,
              !didLoadDefaultVision else { return }

        didLoadDefaultVision = true
        isLoadingVision = true
        defer { isLoadingVision = false }

        do {
            let existing = try await visionService.listMine()
            let mostRecent = existing.sorted { $0.createdAt > $1.createdAt }.first
            guard let vision = mostRecent else { return }
            if visionIdLocal == nil {
                visionIdLocal = vision.id
                visionEmojiLocal = vision.emoji
                visionColorHexLocal = vision.colorHex
                draft.visionTag = vision.name
                draft.visionId = vision.id
                draft.visionEmoji = vision.emoji
            }
        } catch {
            #if DEBUG
            print("[HabitCreationVM] Failed to load user visions: \(error)")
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

            let appTokens = FamilyActivityUtils.decodeAppTokens(
                from: payloads.filter { $0.itemType == .app }.flatMap { $0.identifiers }
            )
            let categoryTokens = FamilyActivityUtils.decodeCategoryTokens(
                from: payloads.filter { $0.itemType == .category }.flatMap { $0.identifiers }
            )

            var selection = FamilyActivitySelection()
            selection.applicationTokens = appTokens
            selection.categoryTokens = categoryTokens

            appSelection = selection
            initialAppSelection = selection

            #if DEBUG
            if !payloads.isEmpty && appTokens.isEmpty && categoryTokens.isEmpty {
                print("[HabitCreationVM] Loaded blocks but decoded 0 tokens (habitId=\(habitId))")
            } else {
                print("[HabitCreationVM] Loaded blocks: apps=\(appTokens.count), categories=\(categoryTokens.count)")
            }
            #endif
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

    func shouldPresentScheduleBlockingPaywall(
        allowsScheduleAppBlockingWithoutPremium: Bool
    ) -> Bool {
        guard draft.type == .schedule else { return false }
        guard !allowsScheduleAppBlockingWithoutPremium else { return false }
        return !subscriptionManager.canUseScheduleAppBlocking
    }

    var visionEmoji: String? {
        get { visionEmojiLocal }
        set { visionEmojiLocal = newValue }
    }

    var visionId: UUID? {
        get { visionIdLocal }
        set { visionIdLocal = newValue }
    }

    var visionColorHex: String? {
        get { visionColorHexLocal }
        set { visionColorHexLocal = newValue }
    }

    var currentUserId: UUID? {
        sessionProvider.getCurrentSession()?.userId
    }

    func setHealthSyncEnabled(_ enabled: Bool) async {
        guard var sync = draft.healthSync else { return }

        if enabled {
            do {
                let granted = try await healthDataService.requestReadAuthorization(for: Set([sync.metric]))
                if !granted {
                    errorMessage = "Apple Health is unavailable on this device."
                    sync.isEnabled = false
                    draft.healthSync = sync
                    draft.goalEnabled = false
                    return
                }
                sync.isEnabled = true
                draft.healthSync = sync
                draft.goalEnabled = true
                draft.goalUnit = sync.metric.normalizedGoalUnit(draft.goalUnit)
                if (draft.goalValue ?? 0) <= 0 {
                    draft.goalValue = sync.metric.defaultGoalValue(for: draft.goalUnit)
                }
            } catch {
                errorMessage = "Apple Health permission is required to sync this habit."
                sync.isEnabled = false
                draft.healthSync = sync
                draft.goalEnabled = false
            }
            return
        }

        sync.isEnabled = false
        draft.healthSync = sync
        draft.goalEnabled = false
    }

    func refreshVisionColor() async {
        guard let visionId = visionIdLocal else { return }
        do {
            let groups = try await visionService.listMine()
            let match = groups.first(where: { $0.id == visionId })
            visionColorHexLocal = match?.colorHex
        } catch {
            #if DEBUG
            print("[HabitCreationVM] Failed to load vision color: \(error)")
            #endif
        }
    }

    func dismissKeyboard() {
        keyboardDismisser.dismissKeyboard()
    }

    func selectAllKeyboardText() {
        keyboardDismisser.selectAll()
    }
    
    /// True when current draft differs from the original snapshot (ignores transient id)
    var hasUnsavedChanges: Bool {
        !draft.isSemanticallyEqual(to: originalDraft) ||
        visionEmojiLocal != originalVisionEmoji ||
        visionIdLocal != originalVisionId ||
        hasAppBlockingChanges
    }
    
    /// True when only app blocking selection changed (no other draft or vision changes).
    var hasOnlyAppBlockingChanges: Bool {
        hasAppBlockingChanges &&
        draft.isSemanticallyEqual(to: originalDraft) &&
        visionEmojiLocal == originalVisionEmoji &&
        visionIdLocal == originalVisionId
    }

    func sanitizeTemplateEmojiForNewDraft() {
        guard !isEditing else { return }
        guard let emoji = draft.emoji else { return }

        let templateEmojis: Set<String> = ["✅", "⏱️", "🗓️"]
        guard templateEmojis.contains(emoji) else { return }

        var replacement = HabitDraft.randomEmoji()
        var attempts = 0
        while templateEmojis.contains(replacement) && attempts < 8 {
            replacement = HabitDraft.randomEmoji()
            attempts += 1
        }
        draft.emoji = replacement
    }

    // MARK: Validation
    var isValid: Bool {
        guard !draft.name.trimmed.isEmpty else { return false }
        guard draft.frequencyPerWeekTarget != nil || !draft.selectedDays.isEmpty else { return false }
        switch draft.type {
        case .schedule:
            return isScheduleRangeValid
        case .track:
            if draft.healthSync?.isEnabled == true {
                return (draft.goalValue ?? 0) > 0 && (draft.goalUnit?.isEmpty == false)
            }
            if draft.goalEnabled {
                return (draft.goalValue ?? 0) > 0 && (draft.goalUnit?.isEmpty == false)
            }
            return true
        case .timer:
            return (draft.durationSeconds ?? 0) > 0
        }
    }
    
    /// Allows saving app-block changes for existing habits even if other draft fields are temporarily invalid.
    var isValidForSave: Bool {
        isValid || (isEditing && hasOnlyAppBlockingChanges)
    }

    // MARK: Actions
    func save() async -> Bool {
        if isEditing && hasOnlyAppBlockingChanges {
            guard let habitId = draft.existingHabitId else { return false }
            do {
                if hasSelectedApps || hasAppBlockingChanges {
                    let payloads = FamilyActivityUtils.encodeSelection(appSelection, for: habitId)
                    try await blockConfigService.replaceBlocks(for: habitId, payloads: payloads)
                }
                habitEventsBus.send(.updated(habitId))
                return true
            } catch {
                self.errorMessage = error.localizedDescription
                return false
            }
        }
        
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
                habitEventsBus.send(.updated(habitId))
            } else {
                // CREATE new habit
                let created = try await habitMutationService.createHabit(from: draft)
                habitId = created.id
                habitEventsBus.send(.created)

                let effectiveScheduleDays = draft.frequencyPerWeekTarget != nil ? Set(1...7) : draft.selectedDays
                var properties: [String: Any] = [
                    "habit_id": created.id.uuidString,
                    "habit_type": draft.type.rawValue,
                    "selected_days_count": effectiveScheduleDays.count,
                    "reminder_enabled": draft.reminderOn,
                    "app_blocking_enabled": hasSelectedApps
                ]
                if draft.type == .track {
                    properties["goal_enabled"] = draft.goalEnabled
                }
                if let visionId = draft.visionId {
                    properties["vision_id"] = visionId.uuidString
                }
                analyticsService?.logEvent("habit_created", parameters: properties)
            }

            try await persistHealthLinkIfNeeded(habitId: habitId)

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
                let effectiveScheduleDays = draft.frequencyPerWeekTarget != nil ? Set(1...7) : draft.selectedDays
                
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
                    days: effectiveScheduleDays,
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

    func persistHealthLinkIfNeeded(habitId: UUID) async throws {
        guard draft.type == .track else {
            try await healthLinkRepository.deleteHealthLink(habitId: habitId)
            return
        }

        guard let sync = draft.healthSync else {
            try await healthLinkRepository.deleteHealthLink(habitId: habitId)
            return
        }

        guard sync.isEnabled else {
            try await healthLinkRepository.deleteHealthLink(habitId: habitId)
            return
        }

        guard let userId = currentUserId else {
            throw DomainError.notAuthenticated
        }

        let granted = try await healthDataService.requestReadAuthorization(for: Set([sync.metric]))
        guard granted else {
            try await healthLinkRepository.deleteHealthLink(habitId: habitId)
            return
        }

        let link = HabitHealthLink(
            habitId: habitId,
            userId: userId,
            metric: sync.metric,
            source: "apple_health",
            isActive: true
        )
        _ = try await healthLinkRepository.upsertHealthLink(link)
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
