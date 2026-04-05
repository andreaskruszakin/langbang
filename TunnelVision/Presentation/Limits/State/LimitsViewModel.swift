import Foundation
import Observation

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
            async let limitsResult = service.fetchAllLimits()
            async let requestsResult = service.fetchRequests()

            let (limits, requests) = try await (limitsResult, requestsResult)
            dailyLimits = limits.dailyLimits
            focusSchedules = limits.focusSchedules
            alwaysBlockedApps = limits.alwaysBlocked
            incomingRequests = requests.incoming
            outgoingRequests = requests.outgoing
        } catch {
            self.error = error.localizedDescription
        }

        isLoading = false
    }

    func refresh() {
        Task { await loadData() }
    }

    // MARK: - Request Actions

    func approveRequest(_ request: UnlockRequest, responseMessage: String?) {
        guard let service else { return }
        optimisticUpdateStatus(request, to: .approved)
        Task {
            do {
                try await service.approveRequest(id: request.id, responseMessage: responseMessage)
            } catch {
                await loadData()
            }
        }
    }

    func denyRequest(_ request: UnlockRequest, responseMessage: String?) {
        guard let service else { return }
        optimisticUpdateStatus(request, to: .denied)
        Task {
            do {
                try await service.denyRequest(id: request.id, responseMessage: responseMessage)
            } catch {
                await loadData()
            }
        }
    }

    // MARK: - Limits Actions

    func createDailyLimit(appName: String, minutesPerDay: Int, activeDays: Set<Weekday>, appTokens: [String] = [], categoryTokens: [String] = []) {
        guard let service else { return }
        Task {
            do {
                let limit = try await service.createDailyLimit(
                    appName: appName, appBundleId: nil,
                    minutesPerDay: minutesPerDay, activeDays: activeDays,
                    appTokens: appTokens, categoryTokens: categoryTokens
                )
                dailyLimits.append(limit)
                await blockingService?.refreshBlocking()
            } catch {
                self.error = error.localizedDescription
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
            } catch {
                await loadData()
            }
        }
    }

    func createFocusSchedule(
        name: String, emoji: String,
        startHour: Int, startMinute: Int, endHour: Int, endMinute: Int,
        activeDays: Set<Weekday>, blockedApps: [(name: String, bundleId: String?, appTokens: [String], categoryTokens: [String])]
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
                self.error = error.localizedDescription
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
            } catch {
                await loadData()
            }
        }
    }

    func addAlwaysBlockedApp(appName: String, appTokens: [String] = [], categoryTokens: [String] = []) {
        guard let service else { return }
        Task {
            do {
                let app = try await service.addAlwaysBlockedApp(appName: appName, appBundleId: nil, appTokens: appTokens, categoryTokens: categoryTokens)
                alwaysBlockedApps.append(app)
                blockingService?.activateAlwaysBlocked(app)
            } catch {
                self.error = error.localizedDescription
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
            } catch {
                await loadData()
            }
        }
    }

    // MARK: - Send Request

    func sendUnlockRequest(to approverId: UUID, timeMinutes: Int, plea: String) {
        guard let service else { return }
        Task {
            do {
                try await service.sendUnlockRequest(to: approverId, timeMinutes: timeMinutes, plea: plea)
                await loadData()
            } catch {
                self.error = error.localizedDescription
            }
        }
    }

    // MARK: - Private

    private func optimisticUpdateStatus(_ request: UnlockRequest, to status: UnlockRequest.Status) {
        if let index = incomingRequests.firstIndex(where: { $0.id == request.id }) {
            incomingRequests[index].status = status
        }
        if let index = outgoingRequests.firstIndex(where: { $0.id == request.id }) {
            outgoingRequests[index].status = status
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
                senderName: "David",
                senderUsername: "@pukhadavid",
                senderAvatarURL: nil,
                timeRequested: 5,
                plea: "Plssss allow me",
                date: .now,
                direction: .incoming,
                status: .pending,
                senderHabits: [
                    SenderHabit(id: UUID(), emoji: "\u{1F4DA}", name: "Read 30 min", subtitle: "Daily", isCompleted: true),
                    SenderHabit(id: UUID(), emoji: "\u{1F3CB}\u{FE0F}", name: "Workout", subtitle: "Daily", isCompleted: true),
                    SenderHabit(id: UUID(), emoji: "\u{1F9D8}", name: "Meditate", subtitle: "10 min", isCompleted: false),
                    SenderHabit(id: UUID(), emoji: "\u{1F4DE}", name: "Call grandpa", subtitle: "Daily", isCompleted: false),
                    SenderHabit(id: UUID(), emoji: "\u{1F4A7}", name: "Drink water", subtitle: "8 cups", isCompleted: true),
                ]
            ),
            UnlockRequest(
                id: UUID(),
                senderName: "Sarah",
                senderUsername: "@sarahfit",
                senderAvatarURL: nil,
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

        vm.outgoingRequests = []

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
}
