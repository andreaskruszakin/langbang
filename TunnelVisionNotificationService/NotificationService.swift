//
//  NotificationService.swift
//  TunnelVisionNotificationService
//
//  Runs in its own process whenever a push with "mutable-content": 1 arrives — even when
//  the main app is terminated. For "Request approved" pushes we use this window to:
//    1. Persist a TemporaryAccessGrant into app-group UserDefaults
//    2. Recompose ManagedSettings shields so the requested app is unlocked immediately
//
//  The user only has ~30s and ~150MB of memory here. Keep this extension lean.
//

import UserNotifications
import ManagedSettings
import FamilyControls
import Foundation
import os.log

final class NotificationService: UNNotificationServiceExtension {

    private var contentHandler: ((UNNotificationContent) -> Void)?
    private var bestAttemptContent: UNMutableNotificationContent?
    private let logger = Logger(subsystem: "com.davidpukha.TunnelVision.NotificationService", category: "NSE")

    override func didReceive(
        _ request: UNNotificationRequest,
        withContentHandler contentHandler: @escaping (UNNotificationContent) -> Void
    ) {
        self.contentHandler = contentHandler
        let mutable = request.content.mutableCopy() as? UNMutableNotificationContent
        self.bestAttemptContent = mutable

        writeDebugLog("RECEIVE keys=\(request.content.userInfo.keys.map { "\($0)" }.sorted().joined(separator: ","))")

        defer {
            // ALWAYS deliver the notification, even if unlock processing fails.
            contentHandler(mutable ?? request.content)
        }

        guard let approval = ApprovalPayload(userInfo: request.content.userInfo) else {
            writeDebugLog("SKIP no approval payload")
            return
        }

        do {
            try ShieldUnlockApplier.shared.apply(approval: approval)
        } catch {
            writeDebugLog("ERROR apply failed: \(error)")
        }
    }

    private func writeDebugLog(_ message: String) {
        guard let containerURL = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: "group.com.davidpukha.TunnelVision") else { return }
        let logURL = containerURL.appendingPathComponent("monitor_debug.log")
        let timestamp = ISO8601DateFormatter().string(from: Date())
        let entry = "[\(timestamp)] [NSE] \(message)\n"
        logger.info("\(message, privacy: .public)")
        if let handle = try? FileHandle(forWritingTo: logURL) {
            handle.seekToEndOfFile()
            handle.write(Data(entry.utf8))
            try? handle.close()
        } else {
            try? entry.write(to: logURL, atomically: true, encoding: .utf8)
        }
    }

    override func serviceExtensionTimeWillExpire() {
        // iOS is about to kill the extension — deliver whatever notification we have.
        if let contentHandler, let bestAttemptContent {
            contentHandler(bestAttemptContent)
        }
    }
}
