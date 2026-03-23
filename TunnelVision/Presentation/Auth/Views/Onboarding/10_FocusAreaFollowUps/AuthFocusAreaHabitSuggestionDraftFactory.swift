import Foundation

// MARK: - Auth Focus Area Habit Draft Factory

@MainActor
struct AuthFocusAreaHabitSuggestionDraftFactory {
    func makeDraft(
        suggestion: AuthFocusAreaHabitSuggestion,
        discoveryCategory: NewHabitDiscoveryCategory
    ) -> HabitDraft {
        if suggestion.createsCustomDraft {
            return HabitDraft(
                name: "",
                emoji: suggestion.emoji,
                type: .track,
                selectedDays: Set(1...7),
                reminderOn: false,
                reminderAt: nil,
                timezone: TimeZone.current.identifier,
                visionId: nil,
                visionTag: nil,
                visionEmoji: nil,
                goalEnabled: false,
                goalValue: 1,
                goalUnit: HabitUnit.times.rawValue,
                blockedApps: []
            )
        }

        let discoverySuggestion = NewHabitDiscoverySuggestion(
            category: discoveryCategory,
            title: suggestion.title,
            quote: nil,
            author: nil
        )
        let discoveryViewModel = NewHabitDiscoveryViewModel()
        var draft = discoveryViewModel.makeDraft(for: discoverySuggestion)
        normalizeDraftType(&draft, for: suggestion)
        if (draft.emoji ?? "").isEmpty {
            draft.emoji = suggestion.emoji
        }
        return draft
    }

    private func normalizeDraftType(_ draft: inout HabitDraft, for suggestion: AuthFocusAreaHabitSuggestion) {
        let desiredType = desiredHabitType(for: suggestion)
        draft.type = desiredType

        switch desiredType {
        case .track:
            draft.fromTime = nil
            draft.toTime = nil
            draft.durationSeconds = nil
        case .timer:
            draft.fromTime = nil
            draft.toTime = nil
            draft.goalEnabled = false
            draft.goalValue = nil
            draft.goalUnit = nil
            draft.healthSync = nil
            draft.durationSeconds = inferredTimerDuration(for: suggestion.title)
        case .schedule:
            draft.goalEnabled = false
            draft.goalValue = nil
            draft.goalUnit = nil
            draft.healthSync = nil
            draft.durationSeconds = nil
            let window = inferredScheduleWindow(for: suggestion)
            draft.fromTime = window.start
            draft.toTime = window.end
        }
    }

    private func desiredHabitType(for suggestion: AuthFocusAreaHabitSuggestion) -> HabitType {
        let title = suggestion.title.lowercased()

        if suggestion.metrics.contains(where: { $0.kind == .timeRange || $0.kind == .screenTimeBlock }) {
            return .schedule
        }

        if hasExplicitDurationCue(in: title) {
            return .timer
        }

        let scheduleKeywords = [
            "before", "after", "outside", "out of", "another room", "family time", "digital sabbath",
            "screen time block", "phone away", "finish last meal", "sleep with phone", "put phone away",
            "wake up by", "delay first nicotine use"
        ]
        if scheduleKeywords.contains(where: title.contains) {
            return .schedule
        }

        return .track
    }

    private func hasExplicitDurationCue(in title: String) -> Bool {
        let pattern = #"(?i)\b(?:\d+|one|two|three|four|five|six|seven|eight|nine|ten)\s*(?:h|hr|hrs|hour|hours|min|mins|minute|minutes|sec|secs|second|seconds)\b"#
        return title.range(of: pattern, options: .regularExpression) != nil
    }

    private func inferredTimerDuration(for title: String) -> Int {
        let normalized = title.lowercased()

        if normalized.contains("hour") {
            return max(1, firstNumber(in: normalized) ?? 1) * 60 * 60
        }
        if normalized.contains("second") {
            return max(10, firstNumber(in: normalized) ?? 30)
        }
        if normalized.contains("minute") || normalized.contains("min") {
            return max(1, firstNumber(in: normalized) ?? 10) * 60
        }
        return 10 * 60
    }

    private func inferredScheduleWindow(for suggestion: AuthFocusAreaHabitSuggestion) -> (start: DateComponents, end: DateComponents) {
        if let rangeMetric = suggestion.metrics.first(where: { $0.kind == .timeRange }),
           let parsed = parseTimeRange(rangeMetric.text) {
            return parsed
        }

        let title = suggestion.title.lowercased()
        if title.contains("before noon") {
            return (DateComponents(hour: 6, minute: 0), DateComponents(hour: 12, minute: 0))
        }
        if title.contains("before bed") {
            return (DateComponents(hour: 20, minute: 0), DateComponents(hour: 23, minute: 0))
        }
        if title.contains("outside bedroom") || title.contains("out of bedroom") {
            return (DateComponents(hour: 21, minute: 0), DateComponents(hour: 23, minute: 0))
        }
        if title.contains("after"), let time = firstClockTime(in: title) {
            return (time, DateComponents(hour: 23, minute: 59))
        }
        if title.contains("before"), let time = firstClockTime(in: title) {
            return (DateComponents(hour: 6, minute: 0), time)
        }
        if title.contains("by"), let time = firstClockTime(in: title) {
            return (time, oneHourAfter(time))
        }
        return (DateComponents(hour: 20, minute: 0), DateComponents(hour: 23, minute: 0))
    }

    private func parseTimeRange(_ text: String) -> (start: DateComponents, end: DateComponents)? {
        let separator: String
        if text.contains(" – ") {
            separator = " – "
        } else if text.contains(" - ") {
            separator = " - "
        } else {
            return nil
        }

        let parts = text.components(separatedBy: separator)
        guard parts.count == 2,
              let start = parseClockTime(parts[0]),
              let end = parseClockTime(parts[1]) else {
            return nil
        }
        return (start, end)
    }

    private func firstClockTime(in text: String) -> DateComponents? {
        let pattern = #"(\d{1,2})(?::(\d{2}))?\s*(am|pm)"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
            return nil
        }
        let range = NSRange(text.startIndex..., in: text)
        guard let match = regex.firstMatch(in: text, options: [], range: range),
              let hourRange = Range(match.range(at: 1), in: text),
              let periodRange = Range(match.range(at: 3), in: text) else {
            return nil
        }

        let minute: Int = {
            guard let minuteRange = Range(match.range(at: 2), in: text) else { return 0 }
            return Int(text[minuteRange]) ?? 0
        }()

        var hour = Int(text[hourRange]) ?? 0
        let period = text[periodRange].lowercased()
        if period == "pm", hour < 12 { hour += 12 }
        if period == "am", hour == 12 { hour = 0 }
        return DateComponents(hour: hour, minute: minute)
    }

    private func parseClockTime(_ text: String) -> DateComponents? {
        firstClockTime(in: text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased())
    }

    private func oneHourAfter(_ time: DateComponents) -> DateComponents {
        let hour = time.hour ?? 0
        let minute = time.minute ?? 0
        if hour >= 23 {
            return DateComponents(hour: 23, minute: 59)
        }
        return DateComponents(hour: hour + 1, minute: minute)
    }

    private func firstNumber(in text: String) -> Int? {
        text
            .split { !$0.isNumber }
            .compactMap { Int($0) }
            .first
    }
}
