//
//  DeviceActivityMonitorExtension.swift
//  TunnelVisionMonitor
//
//  Created by David Pukha on 10.12.2025.
//

import DeviceActivity
import ManagedSettings
import Foundation
import os.log

/// DeviceActivityMonitor extension that applies/clears shields when scheduled habit windows start/end.
/// This runs even when the main app is terminated.
class DeviceActivityMonitorExtension: DeviceActivityMonitor {
    
    private static let appGroupId = "group.com.davidpukha.TunnelVision"
    private static let schedulesKey = "scheduledHabitBlocks"
    private static let activeHabitNameKey = "activeHabitName"
    private static let activeHabitEmojiKey = "activeHabitEmoji"
    
    private let store = ManagedSettingsStore()
    private let logger = Logger(subsystem: "com.davidpukha.TunnelVision.Monitor", category: "DeviceActivity")
    
    private var defaults: UserDefaults? {
        UserDefaults(suiteName: Self.appGroupId)
    }
    
    /// Debug: Write a file to verify the extension is running
    private func writeDebugLog(_ message: String) {
        guard let containerURL = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: Self.appGroupId) else { return }
        let logURL = containerURL.appendingPathComponent("monitor_debug.log")
        
        let timestamp = ISO8601DateFormatter().string(from: Date())
        let entry = "[\(timestamp)] \(message)\n"
        
        if let handle = try? FileHandle(forWritingTo: logURL) {
            handle.seekToEndOfFile()
            handle.write(entry.data(using: .utf8)!)
            handle.closeFile()
        } else {
            try? entry.write(to: logURL, atomically: true, encoding: .utf8)
        }
    }
    
    // MARK: - DeviceActivityMonitor Callbacks
    
    override func intervalDidStart(for activity: DeviceActivityName) {
        super.intervalDidStart(for: activity)
        logger.info("🟢 intervalDidStart: \(activity.rawValue)")
        writeDebugLog("intervalDidStart: \(activity.rawValue)")
        
        // Activity name format: "habit_<UUID>"
        guard let habitId = extractHabitId(from: activity) else {
            logger.error("❌ Failed to extract habitId from: \(activity.rawValue)")
            writeDebugLog("ERROR: Failed to extract habitId")
            return
        }
        
        guard let schedule = getSchedule(habitId: habitId) else {
            logger.error("❌ No schedule found for habitId: \(habitId.uuidString)")
            writeDebugLog("ERROR: No schedule found for \(habitId)")
            return
        }
        
        // Check if today is a recurrence day
        let weekday = Calendar.current.component(.weekday, from: Date())
        guard schedule.recurrenceDays.contains(weekday) else {
            logger.info("⏭️ Skipping - not a recurrence day (today: \(weekday), allowed: \(schedule.recurrenceDays))")
            writeDebugLog("SKIP: Not recurrence day (today=\(weekday))")
            return
        }
        
        logger.info("📅 Applying shields for: \(schedule.habitName)")
        writeDebugLog("Applying shields for: \(schedule.habitName)")
        
        // Apply shields
        applyShields(from: schedule)
        
        // Set context for shield extension (name + emoji)
        defaults?.set(schedule.habitName, forKey: Self.activeHabitNameKey)
        defaults?.set(schedule.habitEmoji, forKey: Self.activeHabitEmojiKey)
        defaults?.synchronize()
        
        writeDebugLog("SUCCESS: Shields applied for \(schedule.habitEmoji) \(schedule.habitName)")
    }
    
    override func intervalDidEnd(for activity: DeviceActivityName) {
        super.intervalDidEnd(for: activity)
        logger.info("🔴 intervalDidEnd: \(activity.rawValue)")
        writeDebugLog("intervalDidEnd: \(activity.rawValue)")
        
        // Clear shields
        store.shield.applications = nil
        store.shield.applicationCategories = nil
        
        // Clear context
        defaults?.removeObject(forKey: Self.activeHabitNameKey)
        defaults?.removeObject(forKey: Self.activeHabitEmojiKey)
        defaults?.synchronize()
        
        writeDebugLog("SUCCESS: Shields cleared")
    }
    
    override func eventDidReachThreshold(_ event: DeviceActivityEvent.Name, activity: DeviceActivityName) {
        super.eventDidReachThreshold(event, activity: activity)
        logger.info("⚡ eventDidReachThreshold: \(event.rawValue) for \(activity.rawValue)")
        writeDebugLog("eventDidReachThreshold: \(event.rawValue) for \(activity.rawValue)")
        
        // This fires when a blocked app is opened during the schedule window
        guard let habitId = extractHabitId(from: activity) else {
            logger.error("❌ Failed to extract habitId for event")
            writeDebugLog("ERROR: Failed to extract habitId for event")
            return
        }
        
        guard let schedule = getSchedule(habitId: habitId) else {
            logger.error("❌ No schedule found for event")
            writeDebugLog("ERROR: No schedule found for event \(habitId)")
            return
        }
        
        logger.info("📅 Applying shields via threshold event for: \(schedule.habitName)")
        writeDebugLog("Applying shields via threshold for: \(schedule.habitName)")
        
        // Apply shields
        applyShields(from: schedule)
        
        // Set context for shield extension (name + emoji)
        defaults?.set(schedule.habitName, forKey: Self.activeHabitNameKey)
        defaults?.set(schedule.habitEmoji, forKey: Self.activeHabitEmojiKey)
        defaults?.synchronize()
        
        writeDebugLog("SUCCESS: Shields applied via threshold for \(schedule.habitEmoji) \(schedule.habitName)")
    }
    
    override func intervalWillStartWarning(for activity: DeviceActivityName) {
        super.intervalWillStartWarning(for: activity)
        logger.info("⏰ intervalWillStartWarning: \(activity.rawValue)")
    }
    
    override func intervalWillEndWarning(for activity: DeviceActivityName) {
        super.intervalWillEndWarning(for: activity)
        logger.info("⏰ intervalWillEndWarning: \(activity.rawValue)")
    }
    
    override func eventWillReachThresholdWarning(_ event: DeviceActivityEvent.Name, activity: DeviceActivityName) {
        super.eventWillReachThresholdWarning(event, activity: activity)
        logger.info("⏰ eventWillReachThresholdWarning: \(event.rawValue)")
    }
    
    // MARK: - Private Helpers
    
    private func extractHabitId(from activity: DeviceActivityName) -> UUID? {
        let rawValue = activity.rawValue
        guard rawValue.hasPrefix("habit_") else { return nil }
        let uuidString = String(rawValue.dropFirst("habit_".count))
        return UUID(uuidString: uuidString)
    }
    
    private func getSchedule(habitId: UUID) -> ScheduledBlockData? {
        guard let data = defaults?.data(forKey: Self.schedulesKey) else {
            logger.error("❌ No schedules data in UserDefaults")
            return nil
        }
        
        guard let schedules = try? JSONDecoder().decode([ScheduledBlockData].self, from: data) else {
            logger.error("❌ Failed to decode schedules")
            return nil
        }
        
        logger.info("📊 Found \(schedules.count) schedules in store")
        return schedules.first { $0.id == habitId }
    }
    
    private func applyShields(from schedule: ScheduledBlockData) {
        // Decode and apply app tokens
        var appTokens = Set<ApplicationToken>()
        for base64 in schedule.appTokens {
            guard let data = Data(base64Encoded: base64),
                  let token = try? JSONDecoder().decode(ApplicationToken.self, from: data) else { continue }
            appTokens.insert(token)
        }
        
        // Decode and apply category tokens
        var categoryTokens = Set<ActivityCategoryToken>()
        for base64 in schedule.categoryTokens {
            guard let data = Data(base64Encoded: base64),
                  let token = try? JSONDecoder().decode(ActivityCategoryToken.self, from: data) else { continue }
            categoryTokens.insert(token)
        }
        
        logger.info("🛡️ Applying shields: \(appTokens.count) apps, \(categoryTokens.count) categories")
        
        if !appTokens.isEmpty {
            store.shield.applications = appTokens
        }
        if !categoryTokens.isEmpty {
            store.shield.applicationCategories = .specific(categoryTokens)
        }
    }
}

// MARK: - Data Model (must match ScheduleBlockingStore.ScheduledBlock)

private struct ScheduledBlockData: Codable, Identifiable {
    let id: UUID
    let habitName: String
    let habitEmoji: String
    let visionGroupId: UUID
    let startHour: Int
    let startMinute: Int
    let endHour: Int
    let endMinute: Int
    let recurrenceDays: Set<Int>
    let appTokens: [String]
    let categoryTokens: [String]
}
