import Foundation
import DeviceActivity
import FamilyControls
import ManagedSettings
import UserNotifications
import Observation

/// Manages system-driven schedule blocking via DeviceActivityCenter.
/// Syncs scheduled habit windows to the DeviceActivityMonitor extension.
/// Also schedules daily start-time reminders for scheduled habits.
@MainActor
@Observable
final class ScheduleBlockingManager {
    private(set) var registeredSchedules: Int = 0
    
    // Dependencies
    private let coreService: ScheduleBlockingService
    private let store: ScheduleBlockingStore
    private let notificationCenter: UNUserNotificationCenter
    
    init(
        coreService: ScheduleBlockingService,
        store: ScheduleBlockingStore = .shared,
        notificationCenter: UNUserNotificationCenter = .current()
    ) {
        self.coreService = coreService
        self.store = store
        self.notificationCenter = notificationCenter
    }
    
    // MARK: - Public API
    
    /// Syncs all scheduled habits to DeviceActivityCenter and schedules notifications.
    func syncSchedules() async {
        await coreService.refreshSchedules()
        
        let isAuthorized = AuthorizationCenter.shared.authorizationStatus == .approved
        registeredSchedules = isAuthorized ? store.getSchedules().count : 0
    }
    
    /// Clears all registered schedules
    func clearAllSchedules() {
        if let impl = coreService as? ScheduleBlockingServiceImpl {
            impl.clearAllSchedules()
        }
        registeredSchedules = 0
    }
    
    /// Removes schedule for a specific habit
    func removeSchedule(habitId: UUID) {
        if let impl = coreService as? ScheduleBlockingServiceImpl {
            impl.removeSchedule(habitId: habitId)
        }
        registeredSchedules = store.getSchedules().count
    }
    
    /// Checks if any schedules are currently active and applies shields if app was launched mid-window
    func reconcileOnLaunch() async {
        // refreshSchedules handles reconciliation internally by applying shields immediately if active
        await coreService.refreshSchedules()
    }
    
    func cancelNotifications(habitId: UUID) {
        Task {
            let requests = await notificationCenter.pendingNotificationRequests()
            let habitIds = requests
                .filter { $0.identifier.hasPrefix("schedule_\(habitId.uuidString)") }
                .map { $0.identifier }
            
            if !habitIds.isEmpty {
                notificationCenter.removePendingNotificationRequests(withIdentifiers: habitIds)
            }
        }
    }
    
}
