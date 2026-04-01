import Foundation
import SwiftUI

// MARK: - Display Helpers Extension

/// Extension containing display-related computed properties
/// Moved from HabitsView+Helpers.swift to keep Views dumb
@MainActor
extension HabitsViewModel {

    // MARK: - Display Models

    struct HabitListRowDisplay {
        let subtitleText: String
        let titleColor: Color
        let isStrikethrough: Bool
        let emojiOpacity: Double
        let visionGlowHex: String?
    }

    struct DisabledHabitInfo: Identifiable {
        let id: UUID
        let title: String
        let message: String
    }

    enum HabitListTapAction {
        case openDetail
        case showDisabled(DisabledHabitInfo)
    }

    // MARK: - Main View Display

    struct HabitsMainRowDisplay: Identifiable, Equatable {
        let row: HabitsMainRow
        let titleColor: Color
        let isStrikethrough: Bool
        let emojiOpacity: Double
        let subtitleParts: [HabitRowSubtitlePart]
        let showsActionButton: Bool
        let showsHealthGauge: Bool
        let healthCompletionRatio: Double?
        let cardStyle: HabitRowCardStyle
        let visionGlowHex: String?

        var id: UUID { row.id }
        var isCompleted: Bool { row.isCompleted }
        var showsTrailing: Bool { showsActionButton || showsHealthGauge }
    }

    struct HabitsMainRowSections {
        let activeRows: [HabitsMainRowDisplay]
        let completedRows: [HabitsMainRowDisplay]
    }

    enum HabitsMainRowDisplayMapper {
        static func sections(from rows: [HabitsMainRow], visionColorHexById: [UUID: String]) -> HabitsMainRowSections {
            let activeRows = rows.filter { !$0.isCompleted }.map { display(for: $0, visionColorHexById: visionColorHexById) }
            let completedRows = rows.filter { $0.isCompleted }.map { display(for: $0, visionColorHexById: visionColorHexById) }
            return HabitsMainRowSections(activeRows: activeRows, completedRows: completedRows)
        }

        static func display(for row: HabitsMainRow, visionColorHexById: [UUID: String]) -> HabitsMainRowDisplay {
            let isCompleted = row.isCompleted
            let titleColor: Color = isCompleted ? .gray : .white
            let subtitleParts = isCompleted
                ? row.subtitleParts.map { .muted($0.text) }
                : row.subtitleParts
            let showsActionButton = isCompleted ? false : row.showsAction
            let showsHealthGauge = !isCompleted && row.isHealthSynced
            let healthCompletionRatio = showsHealthGauge
                ? max(0, min(1, row.healthCompletionRatio ?? row.actionStyle.progress ?? 0))
                : nil
            let cardStyle = isCompleted ? HabitRowCardStyle.outline : row.cardStyle
            let visionGlowHex = isCompleted ? nil : row.visionGroupId.flatMap { visionColorHexById[$0] }
            return HabitsMainRowDisplay(
                row: row,
                titleColor: titleColor,
                isStrikethrough: isCompleted,
                emojiOpacity: isCompleted ? 0.7 : 1.0,
                subtitleParts: subtitleParts,
                showsActionButton: showsActionButton,
                showsHealthGauge: showsHealthGauge,
                healthCompletionRatio: healthCompletionRatio,
                cardStyle: cardStyle,
                visionGlowHex: visionGlowHex
            )
        }
    }

    // MARK: - Date Range for Pager
    
    /// Date range for horizontal pager: 3 weeks (last + current + next).
    /// Used by the View to render pageable day content.
    var pageableDates: [Date] {
        let cal = Date.tv_calendar
        let today = Date.now
        let currentWeekMonday = Self.monday(of: today)
        guard let lastWeekMonday = cal.date(byAdding: .day, value: -7, to: currentWeekMonday) else {
            return []
        }
        return (0..<21).compactMap { cal.date(byAdding: .day, value: $0, to: lastWeekMonday) }
    }
    
    // MARK: - Title Formatting
    
    /// Returns display title for a date (Today, Yesterday, Tomorrow, or formatted).
    func titleFor(_ date: Date) -> String {
        let cal = Date.tv_calendar
        if cal.isDateInToday(date) { return "Today" }
        if cal.isDateInYesterday(date) { return "Yesterday" }
        if cal.isDateInTomorrow(date) { return "Tomorrow" }
        return date.toMonthDayString()
    }

    // MARK: - Main View Data

    func mainTitleParts(for date: Date) -> (prefix: String, suffix: String) {
        let calendar = Date.tv_calendar
        let suffix = ", \(date.toMonthDayString())"
        if calendar.isDateInToday(date) { return ("Today", suffix) }
        if calendar.isDateInYesterday(date) { return ("Yesterday", suffix) }
        if calendar.isDateInTomorrow(date) { return ("Tomorrow", suffix) }
        return (date.toMonthDayString(), "")
    }

    var mainItemsById: [UUID: HabitInstance] {
        var itemsById: [UUID: HabitInstance] = [:]
        for item in mainActiveItems + mainCompletedItems {
            itemsById[item.id] = item
        }
        return itemsById
    }

    func refreshMainRowSections(now: Date, force: Bool = false) {
        let dayKey = dayKeyProvider.dayKey(for: selectedDate, timeZone: nil)
        if !force,
           !mainNeedsTimerTick,
           mainRowSectionsDayKey == dayKey,
           (!mainRowSectionsCache.activeRows.isEmpty || !mainRowSectionsCache.completedRows.isEmpty) {
            return
        }
        let rows = HabitsMainRowMapper.rows(
            active: mainActiveItems,
            completed: mainCompletedItems,
            dayKey: dayKey,
            now: now,
            shieldRepository: systemServices.shieldRepository,
            healthSyncedHabitIds: healthLinkedHabitIds
        )
        let sections = HabitsMainRowDisplayMapper.sections(from: rows, visionColorHexById: visionColorHexById)
        setMainRowSectionsCache(sections, dayKey: dayKey)
    }

    func mainRowSectionsSnapshot(now: Date) -> HabitsMainRowSections {
        let dayKey = dayKeyProvider.dayKey(for: selectedDate, timeZone: nil)
        if !mainNeedsTimerTick,
           mainRowSectionsDayKey == dayKey,
           (!mainRowSectionsCache.activeRows.isEmpty || !mainRowSectionsCache.completedRows.isEmpty) {
            return mainRowSectionsCache
        }
        let rows = HabitsMainRowMapper.rows(
            active: mainActiveItems,
            completed: mainCompletedItems,
            dayKey: dayKey,
            now: now,
            shieldRepository: systemServices.shieldRepository,
            healthSyncedHabitIds: healthLinkedHabitIds
        )
        return HabitsMainRowDisplayMapper.sections(from: rows, visionColorHexById: visionColorHexById)
    }

    func mainRowSections(from rows: [HabitsMainRow]) -> HabitsMainRowSections {
        HabitsMainRowDisplayMapper.sections(from: rows, visionColorHexById: visionColorHexById)
    }

    // MARK: - List Row Display

    func listRowDisplay(for item: HabitInstance, showRecurrenceLabel: Bool) -> HabitListRowDisplay {
        let dayKey = dayKeyProvider.dayKey(for: selectedDate, timeZone: nil)
        let disabledUntilKey = data.disableState.disabledUntilDayKey(habitId: item.id, dayKey: dayKey)
        let isDisabled = disabledUntilKey != nil

        let baseSubtitleText: String = {
            guard let disabledUntilKey else {
                let wasReset = systemServices.shieldRepository.wasResetToday(habitId: item.id, dayKey: dayKey)
                return HabitRowDetailsFormatter.listSubtitleText(
                    item: item,
                    showRecurrenceLabel: showRecurrenceLabel,
                    dayKey: dayKey,
                    wasResetToday: wasReset
                )
            }
            if data.disableState.isIndefiniteDayKey(disabledUntilKey) {
                return "Disabled"
            }
            if let date = disabledUntilKey.dayKeyToDate() {
                return "Disabled until \(date.toMonthDayString())"
            }
            return "Disabled"
        }()

        let isCarryover = item.isCarryover(relativeTo: dayKey)
        let subtitleText: String = {
            guard isCarryover, !isDisabled else { return baseSubtitleText }
            if baseSubtitleText.isEmpty { return "Overnight" }
            return "Overnight: \(baseSubtitleText)"
        }()

        let titleColor: Color = isDisabled ? .gray : ((item.completed || item.skipped) ? .gray : .white)
        let isStrikethrough = isDisabled ? false : (item.completed || item.skipped)
        let emojiOpacity = isDisabled ? 0.7 : (item.completed ? 0.7 : 1.0)
        let visionGlowHex = (item.completed || item.skipped) ? nil : visionGlowHex(for: item)

        return HabitListRowDisplay(
            subtitleText: subtitleText,
            titleColor: titleColor,
            isStrikethrough: isStrikethrough,
            emojiOpacity: emojiOpacity,
            visionGlowHex: visionGlowHex
        )
    }

    private func visionGlowHex(for item: HabitInstance) -> String? {
        guard let visionGroupId = item.visionGroupId else { return nil }
        return visionColorHexById[visionGroupId]
    }

    func listTapAction(for item: HabitInstance) -> HabitListTapAction {
        if let info = disabledAlertInfo(for: item) {
            return .showDisabled(info)
        }
        return .openDetail
    }

    func enableDisabledHabit(habitId: UUID) {
        data.disableState.clear(habitId: habitId)
        Task { await load(force: true) }
    }

    private func disabledAlertInfo(for item: HabitInstance) -> DisabledHabitInfo? {
        let dayKey = dayKeyProvider.dayKey(for: selectedDate, timeZone: nil)
        guard let disabledUntilKey = data.disableState.disabledUntilDayKey(habitId: item.id, dayKey: dayKey) else {
            return nil
        }

        if data.disableState.isIndefiniteDayKey(disabledUntilKey) {
            return DisabledHabitInfo(
                id: item.id,
                title: "Disabled",
                message: "Hope you have a good time off!"
            )
        }

        let title: String
        let message: String
        if let disabledDate = disabledUntilKey.dayKeyToDate(),
           let currentDate = dayKey.dayKeyToDate() {
            title = "Disabled until \(disabledDate.toMonthDayString())"
            let daysRemaining = max(1, Date.tv_calendar.dateComponents([.day], from: currentDate, to: disabledDate).day ?? 1)
            let dayLabel = daysRemaining == 1 ? "day" : "days"
            message = "Hope you have a good time off! This habit will automatically be enabled in \(daysRemaining) \(dayLabel)."
        } else {
            title = "Disabled"
            message = "Hope you have a good time off!"
        }

        return DisabledHabitInfo(id: item.id, title: title, message: message)
    }
    
    // MARK: - Week Calculations
    
    /// Returns the Monday of the week containing the given date (ISO week).
    static func monday(of date: Date) -> Date {
        var cal = Date.tv_calendar
        cal.firstWeekday = 2 // Monday
        let base = date.tv_midnightUTC()
        let weekday = cal.component(.weekday, from: base)
        let daysSinceMonday = (weekday + 5) % 7
        return cal.date(byAdding: .day, value: -daysSinceMonday, to: base) ?? base
    }
}
