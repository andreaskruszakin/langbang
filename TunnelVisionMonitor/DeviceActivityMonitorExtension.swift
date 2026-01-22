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
    private static let activeTimersKey = "activeTimers"
    private static let breakStartPrefix = "habitBreak_"
    private static let breakEndPrefix = "habitBreakEnd_"
    private static let breakMinutesPrefix = "habitBreakMinutes_"
    
    private let store = ManagedSettingsStore()
    private let logger = Logger(subsystem: "com.davidpukha.TunnelVision.Monitor", category: "DeviceActivity")
    private var breakResumeTimers: [UUID: DispatchSourceTimer] = [:]
    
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
        
        if let breakEnd = activeBreakEndTime(habitId: habitId) {
            logger.info("⏸️ Break active for \(schedule.habitName), skipping shields")
            writeDebugLog("BREAK: Active for \(schedule.habitName), skip shields")
            if !hasActiveTimers() {
                store.shield.applications = nil
                store.shield.applicationCategories = nil
            }
            scheduleBreakResume(for: habitId, schedule: schedule, breakEnd: breakEnd)
            return
        }
        
        // Check if today is a recurrence day (ISO 1=Mon...7=Sun)
        let weekday = Calendar.current.component(.weekday, from: Date()) // 1=Sun...7=Sat
        let isoWeekday = weekday == 1 ? 7 : weekday - 1
        guard schedule.recurrenceDays.contains(isoWeekday) else {
            logger.info("⏭️ Skipping - not a recurrence day (today: \(isoWeekday), allowed: \(schedule.recurrenceDays))")
            writeDebugLog("SKIP: Not recurrence day (today=\(isoWeekday))")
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
        
        // Clear shields only when no active timers remain
        if !hasActiveTimers() {
            store.shield.applications = nil
            store.shield.applicationCategories = nil
        }
        
        if let habitId = extractHabitId(from: activity) {
            cancelBreakResume(for: habitId)
        }
        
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
        
        if let breakEnd = activeBreakEndTime(habitId: habitId) {
            logger.info("⏸️ Break active for \(schedule.habitName), skipping shields")
            writeDebugLog("BREAK: Active for \(schedule.habitName), skip shields")
            if !hasActiveTimers() {
                store.shield.applications = nil
                store.shield.applicationCategories = nil
            }
            scheduleBreakResume(for: habitId, schedule: schedule, breakEnd: breakEnd)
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
        
        store.shield.applications = appTokens.isEmpty ? nil : appTokens
        store.shield.applicationCategories = categoryTokens.isEmpty ? nil : .specific(categoryTokens)
    }

    private func hasActiveTimers() -> Bool {
        guard let data = defaults?.data(forKey: Self.activeTimersKey),
              let timers = try? JSONDecoder().decode([PersistedTimer].self, from: data) else {
            return false
        }
        let now = Date()
        return timers.contains { timer in
            timer.startAt.addingTimeInterval(TimeInterval(timer.durationSeconds)) > now
        }
    }

    private func activeBreakEndTime(habitId: UUID) -> Date? {
        guard let defaults else { return nil }
        
        let startKey = "\(Self.breakStartPrefix)\(habitId.uuidString)"
        let endKey = "\(Self.breakEndPrefix)\(habitId.uuidString)"
        let minutesKey = "\(Self.breakMinutesPrefix)\(habitId.uuidString)"
        
        guard let timestamp = defaults.object(forKey: startKey) as? TimeInterval else {
            return nil
        }
        
        let startTime = Date(timeIntervalSince1970: timestamp)
        let calendar = Calendar.current
        guard calendar.isDate(startTime, inSameDayAs: Date()) else {
            clearBreakState(startKey: startKey, endKey: endKey, minutesKey: minutesKey)
            return nil
        }
        
        let endTime: Date = {
            if let endTimestamp = defaults.object(forKey: endKey) as? TimeInterval {
                return Date(timeIntervalSince1970: endTimestamp)
            }
            let minutesValue = defaults.integer(forKey: minutesKey)
            let normalizedMinutes = minutesValue == 0 ? 5 : minutesValue
            return startTime.addingTimeInterval(TimeInterval(normalizedMinutes * 60))
        }()
        
        if Date() >= endTime {
            clearBreakState(startKey: startKey, endKey: endKey, minutesKey: minutesKey)
            return nil
        }
        
        return endTime
    }

    private func clearBreakState(startKey: String, endKey: String, minutesKey: String) {
        defaults?.removeObject(forKey: startKey)
        defaults?.removeObject(forKey: endKey)
        defaults?.removeObject(forKey: minutesKey)
    }

    private func scheduleBreakResume(
        for habitId: UUID,
        schedule: ScheduledBlockData,
        breakEnd: Date
    ) {
        cancelBreakResume(for: habitId)
        
        let delay = max(0, breakEnd.timeIntervalSince(Date()))
        guard delay > 0 else { return }
        
        let timer = DispatchSource.makeTimerSource(queue: .main)
        timer.schedule(deadline: .now() + delay)
        timer.setEventHandler { [weak self] in
            guard let self else { return }
            self.cancelBreakResume(for: habitId)
            
            guard self.activeBreakEndTime(habitId: habitId) == nil else { return }
            guard self.isScheduleActive(schedule) else { return }
            
            self.applyShields(from: schedule)
            self.defaults?.set(schedule.habitName, forKey: Self.activeHabitNameKey)
            self.defaults?.set(schedule.habitEmoji, forKey: Self.activeHabitEmojiKey)
            self.defaults?.synchronize()
        }
        breakResumeTimers[habitId] = timer
        timer.resume()
    }

    private func cancelBreakResume(for habitId: UUID) {
        if let timer = breakResumeTimers[habitId] {
            timer.cancel()
            breakResumeTimers.removeValue(forKey: habitId)
        }
    }

    private func isScheduleActive(_ schedule: ScheduledBlockData, at date: Date = Date()) -> Bool {
        let calendar = Calendar.current
        let components = calendar.dateComponents([.hour, .minute, .weekday], from: date)
        guard let hour = components.hour,
              let minute = components.minute,
              let weekday = components.weekday else { return false }
        
        let isoWeekday = weekday == 1 ? 7 : weekday - 1
        guard schedule.recurrenceDays.contains(isoWeekday) else { return false }
        
        let currentMinutes = hour * 60 + minute
        let startMinutes = schedule.startHour * 60 + schedule.startMinute
        let endMinutes = schedule.endHour * 60 + schedule.endMinute
        
        if endMinutes <= startMinutes {
            return currentMinutes >= startMinutes || currentMinutes < endMinutes
        }
        
        return currentMinutes >= startMinutes && currentMinutes < endMinutes
    }
}

// MARK: - Data Model (must match ScheduleBlockingStore.ScheduledBlock)

private struct ScheduledBlockData: Codable, Identifiable {
    let id: UUID
    let habitName: String
    let habitEmoji: String
    let visionGroupId: UUID?
    let startHour: Int
    let startMinute: Int
    let endHour: Int
    let endMinute: Int
    let recurrenceDays: Set<Int>
    let appTokens: [String]
    let categoryTokens: [String]
}

private struct PersistedTimer: Codable {
    let habitId: String
    let habitName: String
    let habitEmoji: String
    let startAt: Date
    let durationSeconds: Int
}
