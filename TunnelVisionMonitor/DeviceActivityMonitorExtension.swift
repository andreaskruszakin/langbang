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
    private static let persistentLimitBlocksKey = "limits.persistentLimitBlocks"
    private static let dailyLimitThresholdConfigurationsKey = "limits.dailyLimitThresholdConfigurations"
    private static let activeDailyLimitBlocksKey = "limits.activeDailyLimitBlocks"
    private static let temporaryAccessGrantsKey = "limits.temporaryAccessGrants"
    private static let breakStartPrefix = "habitBreak_"
    private static let breakEndPrefix = "habitBreakEnd_"
    private static let breakMinutesPrefix = "habitBreakMinutes_"
    private static let temporaryAccessPrefix = "temporary_access_"
    
    private let store = ManagedSettingsStore(named: .init("TunnelVision.Blocking"))
    private let legacyStore = ManagedSettingsStore()
    private let logger = Logger(subsystem: "com.davidpukha.TunnelVision.Monitor", category: "DeviceActivity")
    private var breakResumeTimers: [UUID: DispatchSourceTimer] = [:]
    
    private var defaults: UserDefaults? {
        UserDefaults(suiteName: Self.appGroupId)
    }
    
    /// Debug: Write a file to verify the extension is running
    private func writeDebugLog(_ message: String) {
        guard let containerURL = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: Self.appGroupId) else { return }
        let logURL = containerURL.appendingPathComponent("monitor_debug.log")
        
        let formatter = ISO8601DateFormatter()
        let timestamp = formatter.string(from: Date())
        let entry = "[\(timestamp)] \(message)\n"
        
        if let handle = try? FileHandle(forWritingTo: logURL) {
            handle.seekToEndOfFile()
            handle.write(Data(entry.utf8))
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

        if let dailyLimitId = extractDailyLimitId(from: activity) {
            handleDailyLimitIntervalDidStart(dailyLimitId)
            return
        }

        if let temporaryAccessId = extractTemporaryAccessId(from: activity) {
            logger.info("🔓 Temporary access interval started for \(temporaryAccessId.uuidString)")
            writeDebugLog("Temporary access interval started for \(temporaryAccessId)")
            return
        }
        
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
            applyMergedShields(activeSchedules: activeSchedules(excluding: habitId))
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
        
        // Apply merged shields (handles overlapping schedules + active timers)
        applyMergedShields(activeSchedules: activeSchedules())
        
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

        if let dailyLimitId = extractDailyLimitId(from: activity) {
            removeActiveDailyLimitBlock(id: dailyLimitId)
            applyMergedShields(activeSchedules: activeSchedules())
            refreshShieldContext(using: activeSchedules())
            return
        }

        if let temporaryAccessId = extractTemporaryAccessId(from: activity) {
            logger.info("🔒 Temporary access interval ended for \(temporaryAccessId.uuidString)")
            writeDebugLog("Temporary access interval ended for \(temporaryAccessId)")
            removeTemporaryAccessGrant(id: temporaryAccessId)
            applyMergedShields(activeSchedules: activeSchedules())
            refreshShieldContext(using: activeSchedules())
            return
        }
        
        applyMergedShields(activeSchedules: activeSchedules())
        
        if let habitId = extractHabitId(from: activity) {
            cancelBreakResume(for: habitId)
        }

        refreshShieldContext(using: activeSchedules())
        
        writeDebugLog("SUCCESS: Shields refreshed")
    }
    
    override func eventDidReachThreshold(_ event: DeviceActivityEvent.Name, activity: DeviceActivityName) {
        super.eventDidReachThreshold(event, activity: activity)
        logger.info("⚡ eventDidReachThreshold: \(event.rawValue) for \(activity.rawValue)")
        writeDebugLog("eventDidReachThreshold: \(event.rawValue) for \(activity.rawValue)")

        if let dailyLimitId = extractDailyLimitId(from: activity) {
            handleDailyLimitThresholdReached(dailyLimitId)
            return
        }
        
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
            applyMergedShields(activeSchedules: activeSchedules(excluding: habitId))
            scheduleBreakResume(for: habitId, schedule: schedule, breakEnd: breakEnd)
            return
        }
        
        logger.info("📅 Applying shields via threshold event for: \(schedule.habitName)")
        writeDebugLog("Applying shields via threshold for: \(schedule.habitName)")
        
        // Apply merged shields (handles overlapping schedules + active timers)
        applyMergedShields(activeSchedules: activeSchedules())
        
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

    private func extractDailyLimitId(from activity: DeviceActivityName) -> UUID? {
        let rawValue = activity.rawValue
        guard rawValue.hasPrefix("daily_limit_") else { return nil }
        let uuidString = String(rawValue.dropFirst("daily_limit_".count))
        return UUID(uuidString: uuidString)
    }

    private func extractTemporaryAccessId(from activity: DeviceActivityName) -> UUID? {
        let rawValue = activity.rawValue
        guard rawValue.hasPrefix(Self.temporaryAccessPrefix) else { return nil }
        let uuidString = String(rawValue.dropFirst(Self.temporaryAccessPrefix.count))
        return UUID(uuidString: uuidString)
    }
    
    private func getSchedule(habitId: UUID) -> ScheduledBlockData? {
        let schedules = loadSchedules()
        if schedules.isEmpty {
            logger.error("❌ No schedules data in UserDefaults")
            return nil
        }
        logger.info("📊 Found \(schedules.count) schedules in store")
        return schedules.first { $0.id == habitId }
    }

    private func loadSchedules() -> [ScheduledBlockData] {
        guard let data = defaults?.data(forKey: Self.schedulesKey),
              let schedules = try? JSONDecoder().decode([ScheduledBlockData].self, from: data) else {
            return []
        }
        return schedules
    }

    private func activeSchedules(excluding habitId: UUID? = nil) -> [ScheduledBlockData] {
        let schedules = loadSchedules()
        guard !schedules.isEmpty else { return [] }
        return schedules.filter { schedule in
            if let habitId, schedule.id == habitId { return false }
            return isScheduleActive(schedule)
        }
    }

    private func applyMergedShields(activeSchedules: [ScheduledBlockData]) {
        var appTokens = Set<ApplicationToken>()
        var categoryTokens = Set<ActivityCategoryToken>()
        var webDomainTokens = Set<WebDomainToken>()
        var exemptedAppTokens = Set<ApplicationToken>()
        var exemptedCategoryTokens = Set<ActivityCategoryToken>()

        let persistentLimitTokens = persistentLimitTokens()
        appTokens.formUnion(persistentLimitTokens.appTokens)
        categoryTokens.formUnion(persistentLimitTokens.categoryTokens)
        webDomainTokens.formUnion(persistentLimitTokens.webDomainTokens)

        for schedule in activeSchedules {
            appTokens.formUnion(decodeAppTokens(from: schedule.appTokens))
            categoryTokens.formUnion(decodeCategoryTokens(from: schedule.categoryTokens))
            webDomainTokens.formUnion(decodeWebDomainTokens(from: schedule.webDomainTokens))
        }

        let activeDailyLimitTokens = activeDailyLimitTokens()
        appTokens.formUnion(activeDailyLimitTokens.appTokens)
        categoryTokens.formUnion(activeDailyLimitTokens.categoryTokens)
        webDomainTokens.formUnion(activeDailyLimitTokens.webDomainTokens)

        let timerTokens = activeTimerTokens()
        appTokens.formUnion(timerTokens.appTokens)
        categoryTokens.formUnion(timerTokens.categoryTokens)

        let temporaryAccess = activeTemporaryAccessGrants()
        for grant in temporaryAccess {
            if let base64 = grant.requestedApplicationToken {
                exemptedAppTokens.formUnion(decodeAppTokens(from: [base64]))
            }
            if let base64 = grant.requestedCategoryToken {
                exemptedCategoryTokens.formUnion(decodeCategoryTokens(from: [base64]))
            }
        }

        appTokens.subtract(exemptedAppTokens)
        categoryTokens.subtract(exemptedCategoryTokens)

        logger.info("🛡️ Applying shields: \(appTokens.count) apps, \(categoryTokens.count) categories, \(webDomainTokens.count) websites")
        legacyStore.clearAllSettings()
        store.shield.applications = appTokens.isEmpty ? nil : appTokens
        store.shield.applicationCategories = categoryTokens.isEmpty
            ? nil
            : .specific(categoryTokens, except: exemptedAppTokens)
        store.shield.webDomains = webDomainTokens.isEmpty ? nil : webDomainTokens
    }

    private func refreshShieldContext(using activeSchedules: [ScheduledBlockData]) {
        if let first = activeSchedules.first {
            defaults?.set(first.habitName, forKey: Self.activeHabitNameKey)
            defaults?.set(first.habitEmoji, forKey: Self.activeHabitEmojiKey)
        } else {
            defaults?.removeObject(forKey: Self.activeHabitNameKey)
            defaults?.removeObject(forKey: Self.activeHabitEmojiKey)
        }
        defaults?.synchronize()
    }

    // The app mirrors permanent limit blocks into app-group storage so the
    // monitor can recompose shields without relying on potentially stale
    // persisted focus sessions.
    private func persistentLimitTokens() -> (appTokens: Set<ApplicationToken>, categoryTokens: Set<ActivityCategoryToken>, webDomainTokens: Set<WebDomainToken>) {
        guard
            let data = defaults?.data(forKey: Self.persistentLimitBlocksKey),
            let blocks = try? JSONDecoder().decode([PersistentLimitBlockData].self, from: data)
        else {
            return ([], [], [])
        }

        var blockedAppTokens = Set<ApplicationToken>()
        var blockedCategoryTokens = Set<ActivityCategoryToken>()
        var blockedWebDomainTokens = Set<WebDomainToken>()

        for block in blocks {
            blockedAppTokens.formUnion(decodeAppTokens(from: block.appTokens))
            blockedCategoryTokens.formUnion(decodeCategoryTokens(from: block.categoryTokens))
            blockedWebDomainTokens.formUnion(decodeWebDomainTokens(from: block.webDomainTokens))
        }

        return (blockedAppTokens, blockedCategoryTokens, blockedWebDomainTokens)
    }

    private func decodeAppTokens(from base64Tokens: [String]) -> Set<ApplicationToken> {
        var tokens = Set<ApplicationToken>()
        for base64 in base64Tokens {
            guard let data = Data(base64Encoded: base64),
                  let token = try? JSONDecoder().decode(ApplicationToken.self, from: data) else { continue }
            tokens.insert(token)
        }
        return tokens
    }

    private func decodeCategoryTokens(from base64Tokens: [String]) -> Set<ActivityCategoryToken> {
        var tokens = Set<ActivityCategoryToken>()
        for base64 in base64Tokens {
            guard let data = Data(base64Encoded: base64),
                  let token = try? JSONDecoder().decode(ActivityCategoryToken.self, from: data) else { continue }
            tokens.insert(token)
        }
        return tokens
    }

    private func decodeWebDomainTokens(from base64Tokens: [String]) -> Set<WebDomainToken> {
        var tokens = Set<WebDomainToken>()
        for base64 in base64Tokens {
            guard let data = Data(base64Encoded: base64),
                  let token = try? JSONDecoder().decode(WebDomainToken.self, from: data) else { continue }
            tokens.insert(token)
        }
        return tokens
    }

    private func activeTimerTokens() -> (appTokens: Set<ApplicationToken>, categoryTokens: Set<ActivityCategoryToken>) {
        guard let data = defaults?.data(forKey: Self.activeTimersKey),
              let timers = try? JSONDecoder().decode([PersistedTimer].self, from: data) else {
            return ([], [])
        }
        let now = Date()
        var appTokens = Set<ApplicationToken>()
        var categoryTokens = Set<ActivityCategoryToken>()

        for timer in timers {
            guard timer.startAt.addingTimeInterval(TimeInterval(timer.durationSeconds)) > now else { continue }
            appTokens.formUnion(decodeAppTokens(from: timer.appTokens))
            categoryTokens.formUnion(decodeCategoryTokens(from: timer.categoryTokens))
        }

        return (appTokens, categoryTokens)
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

    private func activeTemporaryAccessGrants() -> [TemporaryAccessGrantData] {
        guard
            let data = defaults?.data(forKey: Self.temporaryAccessGrantsKey),
            let grants = try? JSONDecoder().decode([TemporaryAccessGrantData].self, from: data)
        else {
            return []
        }

        let active = grants.filter(\.isActive)
        if active.count != grants.count,
           let encoded = try? JSONEncoder().encode(active) {
            defaults?.set(encoded, forKey: Self.temporaryAccessGrantsKey)
        }
        return active
    }

    private func saveTemporaryAccessGrants(_ grants: [TemporaryAccessGrantData]) {
        if grants.isEmpty {
            defaults?.removeObject(forKey: Self.temporaryAccessGrantsKey)
            defaults?.synchronize()
            return
        }

        guard let encoded = try? JSONEncoder().encode(grants) else { return }
        defaults?.set(encoded, forKey: Self.temporaryAccessGrantsKey)
        defaults?.synchronize()
    }

    private func activeDailyLimitTokens() -> (appTokens: Set<ApplicationToken>, categoryTokens: Set<ActivityCategoryToken>, webDomainTokens: Set<WebDomainToken>) {
        guard
            let data = defaults?.data(forKey: Self.activeDailyLimitBlocksKey),
            let blocks = try? JSONDecoder().decode([ActiveDailyLimitBlockData].self, from: data)
        else {
            return ([], [], [])
        }

        let activeBlocks = blocks.filter(\.isActive)
        if activeBlocks.count != blocks.count,
           let encoded = try? JSONEncoder().encode(activeBlocks) {
            defaults?.set(encoded, forKey: Self.activeDailyLimitBlocksKey)
        }

        var appTokens = Set<ApplicationToken>()
        var categoryTokens = Set<ActivityCategoryToken>()
        var webDomainTokens = Set<WebDomainToken>()
        for block in activeBlocks {
            appTokens.formUnion(decodeAppTokens(from: block.appTokens))
            categoryTokens.formUnion(decodeCategoryTokens(from: block.categoryTokens))
            webDomainTokens.formUnion(decodeWebDomainTokens(from: block.webDomainTokens))
        }
        return (appTokens, categoryTokens, webDomainTokens)
    }

    private func handleDailyLimitThresholdReached(_ dailyLimitId: UUID) {
        guard let config = loadDailyLimitThresholdConfiguration(id: dailyLimitId) else {
            logger.error("❌ No daily limit config found for: \(dailyLimitId.uuidString)")
            writeDebugLog("ERROR: No daily limit config found for \(dailyLimitId)")
            return
        }

        let isoWeekday = currentISOWeekday()
        guard config.activeDays.contains(isoWeekday) else {
            logger.info("⏭️ Skipping daily limit - not active today (today: \(isoWeekday), allowed: \(config.activeDays))")
            writeDebugLog("SKIP: Daily limit not active today for \(dailyLimitId)")
            return
        }

        let block = ActiveDailyLimitBlockData(
            id: config.id,
            appTokens: config.appTokens,
            categoryTokens: config.categoryTokens,
            webDomainTokens: config.webDomainTokens,
            expiry: endOfToday()
        )
        upsertActiveDailyLimitBlock(block)
        applyMergedShields(activeSchedules: activeSchedules())
    }

    private func handleDailyLimitIntervalDidStart(_ dailyLimitId: UUID) {
        logger.info("🌅 Daily limit interval started for \(dailyLimitId.uuidString)")
        writeDebugLog("Daily limit interval started for \(dailyLimitId) - clearing stale blocks")

        pruneExpiredActiveDailyLimitBlocks()
        removeActiveDailyLimitBlock(id: dailyLimitId)
        applyMergedShields(activeSchedules: activeSchedules())
        refreshShieldContext(using: activeSchedules())
    }

    private func loadDailyLimitThresholdConfiguration(id: UUID) -> DailyLimitThresholdConfigurationData? {
        guard
            let data = defaults?.data(forKey: Self.dailyLimitThresholdConfigurationsKey),
            let configs = try? JSONDecoder().decode([DailyLimitThresholdConfigurationData].self, from: data)
        else {
            return nil
        }

        return configs.first { $0.id == id }
    }

    private func upsertActiveDailyLimitBlock(_ block: ActiveDailyLimitBlockData) {
        var blocks = loadActiveDailyLimitBlocks()
        blocks.removeAll { $0.id == block.id }
        blocks.append(block)
        saveActiveDailyLimitBlocks(blocks)
    }

    private func removeActiveDailyLimitBlock(id: UUID) {
        var blocks = loadActiveDailyLimitBlocks()
        blocks.removeAll { $0.id == id }
        saveActiveDailyLimitBlocks(blocks)
    }

    private func pruneExpiredActiveDailyLimitBlocks() {
        let activeBlocks = loadActiveDailyLimitBlocks().filter(\.isActive)
        saveActiveDailyLimitBlocks(activeBlocks)
    }

    private func removeTemporaryAccessGrant(id: UUID) {
        let activeGrants = activeTemporaryAccessGrants().filter { $0.id != id }
        saveTemporaryAccessGrants(activeGrants)
    }

    private func loadActiveDailyLimitBlocks() -> [ActiveDailyLimitBlockData] {
        guard
            let data = defaults?.data(forKey: Self.activeDailyLimitBlocksKey),
            let blocks = try? JSONDecoder().decode([ActiveDailyLimitBlockData].self, from: data)
        else {
            return []
        }
        return blocks
    }

    private func saveActiveDailyLimitBlocks(_ blocks: [ActiveDailyLimitBlockData]) {
        if blocks.isEmpty {
            defaults?.removeObject(forKey: Self.activeDailyLimitBlocksKey)
            defaults?.synchronize()
            return
        }

        guard let encoded = try? JSONEncoder().encode(blocks) else { return }
        defaults?.set(encoded, forKey: Self.activeDailyLimitBlocksKey)
        defaults?.synchronize()
    }

    private func currentISOWeekday(at date: Date = .now) -> Int {
        let weekday = Calendar.current.component(.weekday, from: date)
        return weekday == 1 ? 7 : weekday - 1
    }

    private func endOfToday(from date: Date = .now) -> Date {
        let calendar = Calendar.current
        let startOfTomorrow = calendar.startOfDay(for: date).addingTimeInterval(24 * 60 * 60)
        return startOfTomorrow.addingTimeInterval(-1)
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
            
            self.applyMergedShields(activeSchedules: self.activeSchedules())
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
    enum Source: String, Codable {
        case habit
        case limit
    }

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
    let webDomainTokens: [String]
    let source: Source

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        habitName = try container.decode(String.self, forKey: .habitName)
        habitEmoji = try container.decode(String.self, forKey: .habitEmoji)
        visionGroupId = try container.decodeIfPresent(UUID.self, forKey: .visionGroupId)
        startHour = try container.decode(Int.self, forKey: .startHour)
        startMinute = try container.decode(Int.self, forKey: .startMinute)
        endHour = try container.decode(Int.self, forKey: .endHour)
        endMinute = try container.decode(Int.self, forKey: .endMinute)
        recurrenceDays = try container.decode(Set<Int>.self, forKey: .recurrenceDays)
        appTokens = try container.decodeIfPresent([String].self, forKey: .appTokens) ?? []
        categoryTokens = try container.decodeIfPresent([String].self, forKey: .categoryTokens) ?? []
        webDomainTokens = try container.decodeIfPresent([String].self, forKey: .webDomainTokens) ?? []
        source = try container.decodeIfPresent(Source.self, forKey: .source) ?? .habit
    }
}

private struct PersistedTimer: Codable {
    let habitId: String
    let habitName: String
    let habitEmoji: String
    let startAt: Date
    let durationSeconds: Int
    let appTokens: [String]
    let categoryTokens: [String]

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        habitId = try container.decode(String.self, forKey: .habitId)
        habitName = try container.decode(String.self, forKey: .habitName)
        habitEmoji = try container.decode(String.self, forKey: .habitEmoji)
        startAt = try container.decode(Date.self, forKey: .startAt)
        durationSeconds = try container.decode(Int.self, forKey: .durationSeconds)
        appTokens = try container.decodeIfPresent([String].self, forKey: .appTokens) ?? []
        categoryTokens = try container.decodeIfPresent([String].self, forKey: .categoryTokens) ?? []
    }
}

private struct TemporaryAccessGrantData: Codable, Identifiable {
    let id: UUID
    let requestedApplicationToken: String?
    let requestedCategoryToken: String?
    let expiry: Date

    var isActive: Bool { expiry > .now }
}

private struct PersistentLimitBlockData: Decodable {
    let id: UUID
    let appTokens: [String]
    let categoryTokens: [String]
    let webDomainTokens: [String]

    enum CodingKeys: String, CodingKey {
        case id, appTokens, categoryTokens, webDomainTokens
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        appTokens = try c.decodeIfPresent([String].self, forKey: .appTokens) ?? []
        categoryTokens = try c.decodeIfPresent([String].self, forKey: .categoryTokens) ?? []
        webDomainTokens = try c.decodeIfPresent([String].self, forKey: .webDomainTokens) ?? []
    }
}

private struct DailyLimitThresholdConfigurationData: Decodable {
    let id: UUID
    let minutesPerDay: Int
    let activeDays: Set<Int>
    let appTokens: [String]
    let categoryTokens: [String]
    let webDomainTokens: [String]

    enum CodingKeys: String, CodingKey {
        case id, minutesPerDay, activeDays, appTokens, categoryTokens, webDomainTokens
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        minutesPerDay = try c.decode(Int.self, forKey: .minutesPerDay)
        activeDays = try c.decode(Set<Int>.self, forKey: .activeDays)
        appTokens = try c.decodeIfPresent([String].self, forKey: .appTokens) ?? []
        categoryTokens = try c.decodeIfPresent([String].self, forKey: .categoryTokens) ?? []
        webDomainTokens = try c.decodeIfPresent([String].self, forKey: .webDomainTokens) ?? []
    }
}

private struct ActiveDailyLimitBlockData: Codable, Identifiable {
    let id: UUID
    let appTokens: [String]
    let categoryTokens: [String]
    let webDomainTokens: [String]
    let expiry: Date

    var isActive: Bool { expiry > .now }

    enum CodingKeys: String, CodingKey {
        case id, appTokens, categoryTokens, webDomainTokens, expiry
    }

    init(id: UUID, appTokens: [String], categoryTokens: [String], webDomainTokens: [String] = [], expiry: Date) {
        self.id = id
        self.appTokens = appTokens
        self.categoryTokens = categoryTokens
        self.webDomainTokens = webDomainTokens
        self.expiry = expiry
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        appTokens = try c.decodeIfPresent([String].self, forKey: .appTokens) ?? []
        categoryTokens = try c.decodeIfPresent([String].self, forKey: .categoryTokens) ?? []
        webDomainTokens = try c.decodeIfPresent([String].self, forKey: .webDomainTokens) ?? []
        expiry = try c.decode(Date.self, forKey: .expiry)
    }
}
