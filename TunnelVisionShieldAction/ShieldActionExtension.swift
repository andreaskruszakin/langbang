import Foundation
import ManagedSettings
import UserNotifications

class ShieldActionExtension: ShieldActionDelegate {
    private let appGroupId = "group.com.davidpukha.TunnelVision"
    private let pendingDeepLinkKey = "pendingDeepLink"
    private let requestTimeDeepLink = "tunnelvision://limits/request-time"
    private let requestNotificationIdentifier = "shield_request_time"

    override func handle(action: ShieldAction, for application: ApplicationToken, completionHandler: @escaping (ShieldActionResponse) -> Void) {
        handle(
            action: action,
            applicationToken: application,
            categoryToken: nil,
            completionHandler: completionHandler
        )
    }

    override func handle(action: ShieldAction, for category: ActivityCategoryToken, completionHandler: @escaping (ShieldActionResponse) -> Void) {
        handle(
            action: action,
            applicationToken: nil,
            categoryToken: category,
            completionHandler: completionHandler
        )
    }

    override func handle(action: ShieldAction, for webDomain: WebDomainToken, completionHandler: @escaping (ShieldActionResponse) -> Void) {
        handle(
            action: action,
            applicationToken: nil,
            categoryToken: nil,
            completionHandler: completionHandler
        )
    }

    private func handle(
        action: ShieldAction,
        applicationToken: ApplicationToken?,
        categoryToken: ActivityCategoryToken?,
        completionHandler: @escaping (ShieldActionResponse) -> Void
    ) {
        switch action {
        case .primaryButtonPressed:
            completionHandler(.close)
        case .secondaryButtonPressed:
            let deepLink = makeRequestTimeDeepLink(
                applicationToken: applicationToken,
                categoryToken: categoryToken
            )
            persistPendingDeepLink(deepLink)
            scheduleRequestNotification(deepLink)
            completionHandler(.defer)
        case .firstSecondarySubmenuItemPressed,
             .secondSecondarySubmenuItemPressed,
             .thirdSecondarySubmenuItemPressed:
            completionHandler(.close)
        @unknown default:
            completionHandler(.close)
        }
    }

    private func persistPendingDeepLink(_ deepLink: String) {
        let defaults = UserDefaults(suiteName: appGroupId)
        defaults?.set(deepLink, forKey: pendingDeepLinkKey)
        defaults?.synchronize()
    }

    private func scheduleRequestNotification(_ deepLink: String) {
        let content = UNMutableNotificationContent()
        content.title = "Ask a friend for more time"
        content.body = "Tap to open TunnelVision and send a request. If this does not appear, open TunnelVision manually."
        content.sound = .default
        content.userInfo = ["deepLink": deepLink]

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
        let request = UNNotificationRequest(
            identifier: requestNotificationIdentifier,
            content: content,
            trigger: trigger
        )

        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [requestNotificationIdentifier])
        center.add(request)
    }

    private func makeRequestTimeDeepLink(
        applicationToken: ApplicationToken?,
        categoryToken: ActivityCategoryToken?
    ) -> String {
        var components = URLComponents(string: requestTimeDeepLink)
        var queryItems: [URLQueryItem] = []

        if let applicationToken, let encoded = encodeToken(applicationToken) {
            queryItems.append(URLQueryItem(name: "applicationToken", value: encoded))
        }

        if let categoryToken, let encoded = encodeToken(categoryToken) {
            queryItems.append(URLQueryItem(name: "categoryToken", value: encoded))
        }

        components?.queryItems = queryItems.isEmpty ? nil : queryItems
        return components?.string ?? requestTimeDeepLink
    }

    private func encodeToken<T: Encodable>(_ token: T) -> String? {
        guard let data = try? JSONEncoder().encode(token) else { return nil }
        return data.base64EncodedString()
    }
}
