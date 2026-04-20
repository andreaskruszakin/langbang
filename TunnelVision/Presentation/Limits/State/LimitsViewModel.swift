import Foundation
import Observation
import FamilyControls

// MARK: - ViewModel

@MainActor
@Observable
final class LimitsViewModel {

    // MARK: - Requests State

    var incomingRequests: [UnlockRequest] = []
    var outgoingRequests: [UnlockRequest] = []

    // MARK: - Limits State

    var dailyLimits: [DailyLimit] = []
    var focusSchedules: [FocusSchedule] = []
    var alwaysBlockedApps: [BlockedAppInfo] = []

    // MARK: - Loading State

    var isLoading = false
    var error: String?

    private let service: LimitsServiceProtocol?
    private let blockingService: LimitsBlockingService?

    // MARK: - Init

    /// Live init — injected via factory.
    init(service: LimitsServiceProtocol, blockingService: LimitsBlockingService? = nil) {
        self.service = service
        self.blockingService = blockingService
    }

    /// Preview-only init with static data.
    private init() {
        self.service = nil
        self.blockingService = nil
    }

    // MARK: - Data Loading

    func loadData() async {
        guard let service else { return }
        isLoading = true
        error = nil

        do {
            await blockingService?.processApprovedRequests()

            async let limitsResult = service.fetchAllLimits()
            async let requestsResult = service.fetchRequests()

            let (limits, requests) = try await (limitsResult, requestsResult)
            dailyLimits = limits.dailyLimits
            focusSchedules = limits.focusSchedules
            alwaysBlockedApps = limits.alwaysBlocked
            incomingRequests = filterActiveRequests(requests.incoming)
            outgoingRequests = filterActiveRequests(requests.outgoing)
        } catch {
            applyPresentationError(error)
        }

        isLoading = false
    }

    func refresh() {
        Task { await loadData() }
    }

    /// Rebuilds the currently active block set without granting any new time.
    /// This hardens the shield -> request flow so blocked apps stay blocked
    /// until a real approval is processed.
    func reassertBlockingState() async {
        await blockingService?.refreshBlocking()
    }

    func request(id: UUID) -> UnlockRequest? {
        incomingRequests.first(where: { $0.id == id })
            ?? outgoingRequests.first(where: { $0.id == id })
    }

    /// Returns midnight-today expiry if the given daily limit has been exhausted and is currently blocking, else nil.
    func activeDailyLimitExpiry(for id: UUID) -> Date? {
        blockingService?.activeDailyLimitExpiry(for: id)
    }

    // MARK: - Request Actions

    @discardableResult
    func approveRequest(_ request: UnlockRequest, responseMessage: String?) async -> Bool {
        guard let service else { return false }
        optimisticUpdateStatus(request, to: .approved)
        do {
            let outcome = try await service.approveRequest(id: request.id, responseMessage: responseMessage)
            applyRequestOutcome(outcome)
            return true
        } catch {
            await loadData()
            applyPresentationError(error)
            return false
        }
    }

    @discardableResult
    func denyRequest(_ request: UnlockRequest, responseMessage: String?) async -> Bool {
        guard let service else { return false }
        optimisticUpdateStatus(request, to: .denied)
        do {
            let outcome = try await service.denyRequest(id: request.id, responseMessage: responseMessage)
            applyRequestOutcome(outcome)
            return true
        } catch {
            await loadData()
            applyPresentationError(error)
            return false
        }
    }

    @discardableResult
    func cancelRequest(_ request: UnlockRequest) async -> Bool {
        guard let service else { return false }
        outgoingRequests.removeAll { $0.id == request.id }
        do {
            try await service.cancelRequest(id: request.id)
            return true
        } catch {
            await loadData()
            applyPresentationError(error)
            return false
        }
    }

    // MARK: - Limits Actions

    func createDailyLimit(appName: String, minutesPerDay: Int, activeDays: Set<Weekday>, appTokens: [String] = [], categoryTokens: [String] = [], webDomainTokens: [String] = []) {
        guard let service else { return }
        Task {
            do {
                let limit = try await service.createDailyLimit(
                    appName: appName, appBundleId: nil,
                    minutesPerDay: minutesPerDay, activeDays: activeDays,
                    appTokens: appTokens, categoryTokens: categoryTokens, webDomainTokens: webDomainTokens
                )
                dailyLimits.append(limit)
                await blockingService?.refreshBlocking()
            } catch {
                applyPresentationError(error)
            }
        }
    }

    func replaceDailyLimit(_ existing: DailyLimit, appName: String, minutesPerDay: Int, activeDays: Set<Weekday>, appTokens: [String] = [], categoryTokens: [String] = [], webDomainTokens: [String] = []) {
        guard let service else { return }
        Task {
            do {
                try await service.deleteDailyLimit(id: existing.id)
                let limit = try await service.createDailyLimit(
                    appName: appName,
                    appBundleId: nil,
                    minutesPerDay: minutesPerDay,
                    activeDays: activeDays,
                    appTokens: appTokens,
                    categoryTokens: categoryTokens,
                    webDomainTokens: webDomainTokens
                )
                dailyLimits.removeAll { $0.id == existing.id }
                dailyLimits.append(limit)
                await blockingService?.refreshBlocking()
            } catch {
                applyPresentationError(error)
                await loadData()
            }
        }
    }

    func deleteDailyLimit(_ limit: DailyLimit) {
        guard let service else { return }
        dailyLimits.removeAll { $0.id == limit.id }
        Task {
            do {
                try await service.deleteDailyLimit(id: limit.id)
                await blockingService?.refreshBlocking()
                await service.notifyFriendsOfLimitChange(action: "removed", appName: limit.appName)
            } catch {
                await loadData()
            }
        }
    }

    /// Temporarily unblocks a daily limit's apps until midnight tonight. Block/threshold resumes automatically.
    /// Uses the existing temporary-access grant pipeline so the shield re-engages when the grant expires.
    /// Web-domain tokens are intentionally skipped — `grantTemporaryAccess` only knows about app/category
    /// tokens. When we delete the limit outright, web-domain blocks drop with it; the pause path only
    /// affects apps/categories, which is consistent with how daily-limit thresholds work today.
    func pauseDailyLimitUntilMidnight(_ limit: DailyLimit) {
        guard let blockingService else { return }
        let calendar = Calendar.current
        let midnight = calendar.startOfDay(for: Date()).addingTimeInterval(24 * 60 * 60)
        let minutes = max(1, Int(ceil(midnight.timeIntervalSinceNow / 60)))

        for token in limit.appTokens {
            blockingService.grantTemporaryAccess(requestId: UUID(), appToken: token, categoryToken: nil, durationMinutes: minutes)
        }
        for token in limit.categoryTokens {
            blockingService.grantTemporaryAccess(requestId: UUID(), appToken: nil, categoryToken: token, durationMinutes: minutes)
        }
        Task {
            await blockingService.refreshBlocking()
            await service?.notifyFriendsOfLimitChange(action: "paused", appName: limit.appName)
        }
    }

    func createFocusSchedule(
        name: String, emoji: String,
        startHour: Int, startMinute: Int, endHour: Int, endMinute: Int,
        activeDays: Set<Weekday>, blockedApps: [(name: String, bundleId: String?, appTokens: [String], categoryTokens: [String], webDomainTokens: [String])]
    ) {
        guard let service else { return }
        Task {
            do {
                let schedule = try await service.createFocusSchedule(
                    name: name, emoji: emoji,
                    startHour: startHour, startMinute: startMinute,
                    endHour: endHour, endMinute: endMinute,
                    activeDays: activeDays, blockedApps: blockedApps
                )
                focusSchedules.append(schedule)
                blockingService?.activateFocusSchedule(schedule)
            } catch {
                applyPresentationError(error)
            }
        }
    }

    func replaceFocusSchedule(
        _ existing: FocusSchedule,
        name: String,
        emoji: String,
        startHour: Int,
        startMinute: Int,
        endHour: Int,
        endMinute: Int,
        activeDays: Set<Weekday>,
        blockedApps: [(name: String, bundleId: String?, appTokens: [String], categoryTokens: [String], webDomainTokens: [String])]
    ) {
        guard let service else { return }
        Task {
            do {
                try await service.deleteFocusSchedule(id: existing.id)
                let schedule = try await service.createFocusSchedule(
                    name: name,
                    emoji: emoji,
                    startHour: startHour,
                    startMinute: startMinute,
                    endHour: endHour,
                    endMinute: endMinute,
                    activeDays: activeDays,
                    blockedApps: blockedApps
                )
                focusSchedules.removeAll { $0.id == existing.id }
                focusSchedules.append(schedule)
                await blockingService?.refreshBlocking()
            } catch {
                applyPresentationError(error)
                await loadData()
            }
        }
    }

    func deleteFocusSchedule(_ schedule: FocusSchedule) {
        guard let service else { return }
        focusSchedules.removeAll { $0.id == schedule.id }
        blockingService?.deactivateFocusSchedule(id: schedule.id)
        Task {
            do {
                try await service.deleteFocusSchedule(id: schedule.id)
                await service.notifyFriendsOfLimitChange(action: "removed", appName: schedule.name)
            } catch {
                await loadData()
            }
        }
    }

    /// Temporarily unblocks a focus schedule's apps until midnight tonight. Block resumes with the next active window.
    /// Uses the existing temporary-access grant pipeline so the shield re-engages when the grant expires.
    func pauseFocusScheduleUntilMidnight(_ schedule: FocusSchedule) {
        guard let blockingService else { return }
        let calendar = Calendar.current
        let midnight = calendar.startOfDay(for: Date()).addingTimeInterval(24 * 60 * 60)
        let minutes = max(1, Int(ceil(midnight.timeIntervalSinceNow / 60)))

        let appTokens = schedule.blockedApps.flatMap(\.appTokens)
        let categoryTokens = schedule.blockedApps.flatMap(\.categoryTokens)

        for token in appTokens {
            blockingService.grantTemporaryAccess(requestId: UUID(), appToken: token, categoryToken: nil, durationMinutes: minutes)
        }
        for token in categoryTokens {
            blockingService.grantTemporaryAccess(requestId: UUID(), appToken: nil, categoryToken: token, durationMinutes: minutes)
        }
        Task {
            await blockingService.refreshBlocking()
            await service?.notifyFriendsOfLimitChange(action: "paused", appName: schedule.name)
        }
    }

    func addAlwaysBlockedApp(appName: String, activeDays: Set<Weekday> = Set(Weekday.allCases), appTokens: [String] = [], categoryTokens: [String] = [], webDomainTokens: [String] = []) {
        guard let service else { return }
        Task {
            do {
                let app = try await service.addAlwaysBlockedApp(
                    appName: appName,
                    appBundleId: nil,
                    activeDays: activeDays,
                    appTokens: appTokens,
                    categoryTokens: categoryTokens,
                    webDomainTokens: webDomainTokens
                )
                alwaysBlockedApps.append(app)
                blockingService?.activateAlwaysBlocked(app)
            } catch {
                applyPresentationError(error)
            }
        }
    }

    func addAlwaysBlocked(selection: FamilyActivitySelection, activeDays: Set<Weekday> = Set(Weekday.allCases)) {
        let encoder = JSONEncoder()

        for token in selection.applicationTokens {
            guard let encoded = try? encoder.encode(token).base64EncodedString() else { continue }
            addAlwaysBlockedApp(
                appName: "Blocked App",
                activeDays: activeDays,
                appTokens: [encoded],
                categoryTokens: []
            )
        }

        for token in selection.categoryTokens {
            guard let encoded = try? encoder.encode(token).base64EncodedString() else { continue }
            addAlwaysBlockedApp(
                appName: "Blocked Category",
                activeDays: activeDays,
                appTokens: [],
                categoryTokens: [encoded]
            )
        }

        for token in selection.webDomainTokens {
            guard let encoded = try? encoder.encode(token).base64EncodedString() else { continue }
            addAlwaysBlockedApp(
                appName: "Blocked Website",
                activeDays: activeDays,
                appTokens: [],
                categoryTokens: [],
                webDomainTokens: [encoded]
            )
        }
    }

    func replaceAlwaysBlockedApp(_ existing: BlockedAppInfo, with selection: FamilyActivitySelection, activeDays: Set<Weekday>) {
        guard let service else { return }
        Task {
            do {
                try await service.removeAlwaysBlockedApp(id: existing.id)
                alwaysBlockedApps.removeAll { $0.id == existing.id }

                let encoder = JSONEncoder()

                for token in selection.applicationTokens {
                    guard let encoded = try? encoder.encode(token).base64EncodedString() else { continue }
                    let app = try await service.addAlwaysBlockedApp(
                        appName: "Blocked App",
                        appBundleId: nil,
                        activeDays: activeDays,
                        appTokens: [encoded],
                        categoryTokens: [],
                        webDomainTokens: []
                    )
                    alwaysBlockedApps.append(app)
                }

                for token in selection.categoryTokens {
                    guard let encoded = try? encoder.encode(token).base64EncodedString() else { continue }
                    let app = try await service.addAlwaysBlockedApp(
                        appName: "Blocked Category",
                        appBundleId: nil,
                        activeDays: activeDays,
                        appTokens: [],
                        categoryTokens: [encoded],
                        webDomainTokens: []
                    )
                    alwaysBlockedApps.append(app)
                }

                for token in selection.webDomainTokens {
                    guard let encoded = try? encoder.encode(token).base64EncodedString() else { continue }
                    let app = try await service.addAlwaysBlockedApp(
                        appName: "Blocked Website",
                        appBundleId: nil,
                        activeDays: activeDays,
                        appTokens: [],
                        categoryTokens: [],
                        webDomainTokens: [encoded]
                    )
                    alwaysBlockedApps.append(app)
                }

                await blockingService?.refreshBlocking()
            } catch {
                applyPresentationError(error)
                await loadData()
            }
        }
    }

    func removeAlwaysBlockedApp(_ app: BlockedAppInfo) {
        guard let service else { return }
        alwaysBlockedApps.removeAll { $0.id == app.id }
        blockingService?.deactivateAlwaysBlocked(id: app.id)
        Task {
            do {
                try await service.removeAlwaysBlockedApp(id: app.id)
                await service.notifyFriendsOfLimitChange(action: "removed", appName: app.appName)
            } catch {
                await loadData()
            }
        }
    }

    /// Temporarily unblocks an always-blocked app until midnight tonight. Block resumes automatically.
    /// Uses the existing temporary-access grant pipeline so the shield re-engages when the grant expires.
    func pauseAlwaysBlockedAppUntilMidnight(_ app: BlockedAppInfo) {
        guard let blockingService else { return }
        let calendar = Calendar.current
        let midnight = calendar.startOfDay(for: Date()).addingTimeInterval(24 * 60 * 60)
        let minutes = max(1, Int(ceil(midnight.timeIntervalSinceNow / 60)))

        for token in app.appTokens {
            blockingService.grantTemporaryAccess(requestId: UUID(), appToken: token, categoryToken: nil, durationMinutes: minutes)
        }
        for token in app.categoryTokens {
            blockingService.grantTemporaryAccess(requestId: UUID(), appToken: nil, categoryToken: token, durationMinutes: minutes)
        }
        Task {
            await blockingService.refreshBlocking()
            await service?.notifyFriendsOfLimitChange(action: "paused", appName: app.appName)
        }
    }

    // MARK: - Send Request

    @discardableResult
    func sendUnlockRequest(
        to approverId: UUID,
        requestedApplicationToken: String? = nil,
        requestedCategoryToken: String? = nil,
        timeMinutes: Int,
        plea: String
    ) async -> Bool {
        guard let service else { return false }
        do {
            let outcome = try await service.sendUnlockRequest(
                to: approverId,
                requestedApplicationToken: requestedApplicationToken,
                requestedCategoryToken: requestedCategoryToken,
                timeMinutes: timeMinutes,
                plea: plea
            )
            await loadData()
            applyRequestOutcome(outcome)
            return true
        } catch {
            applyPresentationError(error)
            return false
        }
    }

    // MARK: - Private

    /// Detects newly approved outgoing requests and grants temporary access for each.
    /// Filters out resolved requests whose access window has expired.
    /// Pending requests are always shown. Approved/denied requests stay visible
    /// while their access window is active (from approval time), then disappear.
    private func filterActiveRequests(_ requests: [UnlockRequest]) -> [UnlockRequest] {
        let now = Date.now
        return requests.filter { request in
            guard request.status != .pending else { return true }
            guard let approvedAt = request.approvedAt else { return true }
            let accessExpiry = approvedAt.addingTimeInterval(TimeInterval(request.timeRequested * 60))
            return accessExpiry > now
        }
    }

    private func optimisticUpdateStatus(_ request: UnlockRequest, to status: UnlockRequest.Status) {
        if let index = incomingRequests.firstIndex(where: { $0.id == request.id }) {
            incomingRequests[index].status = status
        }
        if let index = outgoingRequests.firstIndex(where: { $0.id == request.id }) {
            outgoingRequests[index].status = status
        }
    }

    private func applyRequestOutcome(_ outcome: RequestActionOutcome) {
        switch outcome {
        case .success:
            return
        case .successWithWarning(let message):
            error = message
        }
    }

    private func applyPresentationError(_ error: Error) {
        let domainError = error.asDomainError
        switch domainError {
        case .canceled:
            return
        case .unknown:
            self.error = "Couldn't load requests right now. Please try again."
        default:
            self.error = domainError.localizedDescription
        }
    }
}

// MARK: - Preview Data

extension LimitsViewModel {
    static func preview() -> LimitsViewModel {
        let vm = LimitsViewModel()

        vm.incomingRequests = [
            UnlockRequest(
                id: UUID(),
                senderId: UUID().uuidString,
                senderName: "David",
                senderUsername: "@pukhadavid",
                senderAvatarURL: nil,
                requestedApplicationToken: nil,
                requestedCategoryToken: nil,
                timeRequested: 60,
                plea: "pls just let me check my dms fr 🙏",
                date: .now,
                direction: .incoming,
                status: .pending,
                senderHabits: [
                    SenderHabit(id: UUID(), emoji: "\u{1F4DA}", name: "Read a book", subtitle: "Daily", isCompleted: false),
                    SenderHabit(id: UUID(), emoji: "\u{1F373}", name: "Eat high-protein breakfast", subtitle: "Daily", isCompleted: true),
                    SenderHabit(id: UUID(), emoji: "\u{1F3CB}\u{FE0F}", name: "Workout", subtitle: "Daily", isCompleted: true),
                    SenderHabit(id: UUID(), emoji: "\u{1F6BF}", name: "Cold shower", subtitle: "Daily", isCompleted: false),
                ]
            ),
            UnlockRequest(
                id: UUID(),
                senderId: UUID().uuidString,
                senderName: "Sarah",
                senderUsername: "@sarahfit",
                senderAvatarURL: nil,
                requestedApplicationToken: nil,
                requestedCategoryToken: nil,
                timeRequested: 15,
                plea: "I need to check one thing!",
                date: .now.addingTimeInterval(-300),
                direction: .incoming,
                status: .pending,
                senderHabits: [
                    SenderHabit(id: UUID(), emoji: "\u{1F3C3}\u{200D}\u{2640}\u{FE0F}", name: "Morning run", subtitle: "5k", isCompleted: true),
                    SenderHabit(id: UUID(), emoji: "\u{1F957}", name: "Healthy meal", subtitle: "3x per day", isCompleted: false),
                    SenderHabit(id: UUID(), emoji: "\u{1F4D3}", name: "Journal", subtitle: "Evening", isCompleted: false),
                ]
            ),
        ]

        vm.outgoingRequests = [
            UnlockRequest(
                id: UUID(),
                senderId: UUID().uuidString,
                senderName: "Marco",
                senderUsername: "@marco",
                senderAvatarURL: nil,
                requestedApplicationToken: nil,
                requestedCategoryToken: nil,
                timeRequested: 10,
                plea: "Yo",
                date: .now,
                direction: .outgoing,
                status: .pending,
                senderHabits: []
            )
        ]

        vm.dailyLimits = [
            DailyLimit(id: UUID(), appName: "Instagram", appIconName: nil, minutesPerDay: 30, activeDays: Set(Weekday.allCases)),
            DailyLimit(id: UUID(), appName: "TikTok", appIconName: nil, minutesPerDay: 15, activeDays: Set(Weekday.allCases)),
            DailyLimit(id: UUID(), appName: "YouTube", appIconName: nil, minutesPerDay: 45, activeDays: [.monday, .tuesday, .wednesday, .thursday, .friday]),
        ]

        vm.focusSchedules = [
            FocusSchedule(
                id: UUID(), name: "Deep Work", emoji: "\u{1F4BB}",
                blockedApps: [
                    BlockedAppInfo(id: UUID(), appName: "Instagram", appIconName: nil),
                    BlockedAppInfo(id: UUID(), appName: "TikTok", appIconName: nil),
                    BlockedAppInfo(id: UUID(), appName: "Twitter", appIconName: nil),
                ],
                startTime: DateComponents(hour: 9, minute: 0),
                endTime: DateComponents(hour: 17, minute: 0),
                activeDays: [.monday, .tuesday, .wednesday, .thursday, .friday],
                isActive: true
            ),
            FocusSchedule(
                id: UUID(), name: "Wind Down", emoji: "\u{1F319}",
                blockedApps: [
                    BlockedAppInfo(id: UUID(), appName: "Instagram", appIconName: nil),
                    BlockedAppInfo(id: UUID(), appName: "YouTube", appIconName: nil),
                ],
                startTime: DateComponents(hour: 22, minute: 0),
                endTime: DateComponents(hour: 6, minute: 0),
                activeDays: Set(Weekday.allCases),
                isActive: false
            ),
        ]

        vm.alwaysBlockedApps = [
            BlockedAppInfo(id: UUID(), appName: "Twitter", appIconName: nil),
            BlockedAppInfo(id: UUID(), appName: "Reddit", appIconName: nil),
            BlockedAppInfo(id: UUID(), appName: "Snapchat", appIconName: nil),
        ]

        return vm
    }

    static func emptyPreview() -> LimitsViewModel {
        let vm = LimitsViewModel()
        vm.outgoingRequests = []
        vm.incomingRequests = []
        vm.dailyLimits = []
        vm.focusSchedules = []
        vm.alwaysBlockedApps = []
        return vm
    }
}
