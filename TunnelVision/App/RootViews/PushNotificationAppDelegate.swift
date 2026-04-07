import Foundation
import SwiftUI
import UserNotifications
import UIKit

/// Bridges SwiftUI `App` lifecycle with UIKit push notification APIs.
final class PushNotificationAppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    private enum UserInfoKeys {
        static let deepLink = "deepLink"
        static let type = "type"
        static let status = "unlock_request_status"
        static let requestId = "unlock_request_id"
    }

    private static let unlockRequestNotificationType = "unlock_request"

    @MainActor
    weak var dependencies: AppContainerProtocol?

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey : Any]? = nil
    ) -> Bool {
        let center = UNUserNotificationCenter.current()
        center.delegate = self

        // ✅ Only register for remote notifications if user has ALREADY granted permission
        // Don't request authorization here - that happens in NotificationPermissionView during onboarding
        Task {
            let settings = await center.notificationSettings()
            if settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional {
                await MainActor.run {
                    UIApplication.shared.registerForRemoteNotifications()
                }
            }
        }

        return true
    }

    func application(
        _ application: UIApplication,
        didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
    ) {
        let token = deviceToken.map { String(format: "%02x", $0) }.joined()
        Task { @MainActor in
            dependencies?.authCoordinator.registerPushToken(token)
        }
    }

    func application(
        _ application: UIApplication,
        didFailToRegisterForRemoteNotificationsWithError error: Error
    ) {
        #if DEBUG
        print("❌ Failed to register for remote notifications: \(error.localizedDescription)")
        #endif
    }

    func application(
        _ application: UIApplication,
        didReceiveRemoteNotification userInfo: [AnyHashable : Any],
        fetchCompletionHandler completionHandler: @escaping (UIBackgroundFetchResult) -> Void
    ) {
        guard isUnlockRequestNotification(userInfo) else {
            completionHandler(.noData)
            return
        }

        guard shouldProcessApprovedRequest(from: userInfo) else {
            completionHandler(.noData)
            return
        }

        Task { @MainActor in
            await dependencies?.limitsBlockingService.refreshBlocking()
            await dependencies?.limitsBlockingService.processApprovedRequests()
            NotificationCenter.default.post(name: .limitsDataDidChange, object: nil)
            completionHandler(.newData)
        }
    }

    // MARK: - UNUserNotificationCenterDelegate

    /// Show notifications even when app is in foreground
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        // Show banner, sound, and badge even when app is open
        completionHandler([.banner, .sound, .badge])

        let userInfo = notification.request.content.userInfo

        guard isUnlockRequestNotification(userInfo) else {
            return
        }

        guard shouldProcessApprovedRequest(from: userInfo) else {
            return
        }

        Task { @MainActor in
            await dependencies?.limitsBlockingService.refreshBlocking()
            await dependencies?.limitsBlockingService.processApprovedRequests()
            NotificationCenter.default.post(name: .limitsDataDidChange, object: nil)
        }
    }

    /// Handle notification tap
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let request = response.notification.request
        let identifier = request.identifier
        let userInfo = request.content.userInfo

        if shouldProcessApprovedRequest(from: userInfo) {
            Task { @MainActor in
                await dependencies?.limitsBlockingService.refreshBlocking()
                await dependencies?.limitsBlockingService.processApprovedRequests()
                NotificationCenter.default.post(name: .limitsDataDidChange, object: nil)
            }
        }

        if let deepLink = userInfo[UserInfoKeys.deepLink] as? String,
           let url = URL(string: deepLink) {
            Task { @MainActor in
                let handled = dependencies?.deepLinkManager.handleURL(url) ?? false
                if handled == false {
                    let defaults = UserDefaults(suiteName: "group.com.davidpukha.TunnelVision")
                    defaults?.set(deepLink, forKey: "pendingDeepLink")
                    defaults?.synchronize()
                }
            }
            completionHandler()
            return
        }

        if let requestIdValue = userInfo[UserInfoKeys.requestId] as? String,
           let requestId = UUID(uuidString: requestIdValue) {
            Task { @MainActor in
                let deepLink = "tunnelvision://limits/request?id=\(requestId.uuidString.lowercased())"
                if let url = URL(string: deepLink) {
                    _ = dependencies?.deepLinkManager.handleURL(url)
                }
            }
            completionHandler()
            return
        }

        // Local habit reminders have format: "habitId-dayNumber"
        // Extract habit ID if this is a habit reminder
        if let habitIdString = identifier.split(separator: "-").first,
           let habitId = UUID(uuidString: String(habitIdString)) {
            // Post notification to navigate to the habit
            Task { @MainActor in
                NotificationCenter.default.post(
                    name: .openHabitFromNotification,
                    object: habitId
                )
            }
            #if DEBUG
            print("📲 Tapped habit reminder notification for habit: \(habitId)")
            #endif
        }

        completionHandler()
    }

    private func isUnlockRequestNotification(_ userInfo: [AnyHashable: Any]) -> Bool {
        userInfo[UserInfoKeys.type] as? String == Self.unlockRequestNotificationType
    }

    private func shouldProcessApprovedRequest(from userInfo: [AnyHashable: Any]) -> Bool {
        isUnlockRequestNotification(userInfo)
            && userInfo[UserInfoKeys.status] as? String == "approved"
    }
}

// MARK: - Notification Names

extension Notification.Name {
    /// Posted when user taps a habit reminder notification. Object is the habit UUID.
    static let openHabitFromNotification = Notification.Name("openHabitFromNotification")
    /// Posted when limits-related data may have changed (e.g. push notification arrived).
    static let limitsDataDidChange = Notification.Name("limitsDataDidChange")
}
