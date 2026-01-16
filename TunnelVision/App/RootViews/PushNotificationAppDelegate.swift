import Foundation
import SwiftUI
import UserNotifications
import UIKit

/// Bridges SwiftUI `App` lifecycle with UIKit push notification APIs.
final class PushNotificationAppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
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
            guard let deps = AppDependencyContainer.shared.get() else { return }
            deps.authManager.registerPushDeviceToken(token)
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

    // MARK: - UNUserNotificationCenterDelegate

    /// Show notifications even when app is in foreground
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        // Show banner, sound, and badge even when app is open
        completionHandler([.banner, .sound, .badge])
    }

    /// Handle notification tap
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let identifier = response.notification.request.identifier

        // Local habit reminders have format: "habitId-dayNumber"
        // Extract habit ID if this is a habit reminder
        if let habitIdString = identifier.split(separator: "-").first,
           let habitId = UUID(uuidString: String(habitIdString)) {
            // Post notification to navigate to the habit
            DispatchQueue.main.async {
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
}

// MARK: - Notification Names

extension Notification.Name {
    /// Posted when user taps a habit reminder notification. Object is the habit UUID.
    static let openHabitFromNotification = Notification.Name("openHabitFromNotification")
}

