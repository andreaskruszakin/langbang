import Foundation
import Observation
import SwiftUI

enum NewHabitDiscoveryCategory: String, CaseIterable, Identifiable {
    case popular = "Popular"
    case exerciseMovement = "Exercise and movement"
    case focusAndScreentime = "Focus and screentime"
    case diet = "Diet"
    case sleep = "Sleep"
    case relationships = "Relationships"
    case learningAndSkills = "Learning and skills"
    case mindfulness = "Mindfulness"
    case addictiveBehaviors = "Addictive behaviours"
    case others = "Others"

    var id: String { rawValue }

    var symbolName: String {
        switch self {
        case .popular: return "sparkles"
        case .exerciseMovement: return "figure.run"
        case .focusAndScreentime: return "iphone.gen3"
        case .diet: return "fork.knife"
        case .sleep: return "bed.double.fill"
        case .relationships: return "heart.fill"
        case .learningAndSkills: return "book.closed.fill"
        case .mindfulness: return "brain.head.profile"
        case .addictiveBehaviors: return "flame.fill"
        case .others: return "square.grid.2x2.fill"
        }
    }

    var accentColor: Color {
        switch self {
        case .popular: return Color(red: 0.96, green: 0.76, blue: 0.39)
        case .exerciseMovement: return Color(red: 0.95, green: 0.47, blue: 0.29)
        case .focusAndScreentime: return Color(red: 0.31, green: 0.72, blue: 0.73)
        case .diet: return Color(red: 0.49, green: 0.74, blue: 0.36)
        case .sleep: return Color(red: 0.36, green: 0.52, blue: 0.92)
        case .relationships: return Color(red: 0.92, green: 0.48, blue: 0.53)
        case .learningAndSkills: return Color(red: 0.89, green: 0.63, blue: 0.26)
        case .mindfulness: return Color(red: 0.42, green: 0.82, blue: 0.68)
        case .addictiveBehaviors: return Color(red: 0.78, green: 0.39, blue: 0.33)
        case .others: return Color(red: 0.69, green: 0.72, blue: 0.78)
        }
    }

    var cardGradient: [Color] {
        switch self {
        case .popular:
            return [Color(red: 0.16, green: 0.24, blue: 0.25), Color(red: 0.08, green: 0.09, blue: 0.10)]
        case .exerciseMovement:
            return [Color(red: 0.28, green: 0.16, blue: 0.12), Color(red: 0.10, green: 0.08, blue: 0.08)]
        case .focusAndScreentime:
            return [Color(red: 0.10, green: 0.20, blue: 0.22), Color(red: 0.06, green: 0.09, blue: 0.10)]
        case .diet:
            return [Color(red: 0.15, green: 0.23, blue: 0.16), Color(red: 0.08, green: 0.09, blue: 0.08)]
        case .sleep:
            return [Color(red: 0.10, green: 0.14, blue: 0.26), Color(red: 0.05, green: 0.06, blue: 0.11)]
        case .relationships:
            return [Color(red: 0.26, green: 0.13, blue: 0.15), Color(red: 0.10, green: 0.08, blue: 0.09)]
        case .learningAndSkills:
            return [Color(red: 0.24, green: 0.19, blue: 0.11), Color(red: 0.09, green: 0.08, blue: 0.07)]
        case .mindfulness:
            return [Color(red: 0.12, green: 0.24, blue: 0.20), Color(red: 0.07, green: 0.10, blue: 0.09)]
        case .addictiveBehaviors:
            return [Color(red: 0.23, green: 0.12, blue: 0.10), Color(red: 0.10, green: 0.07, blue: 0.07)]
        case .others:
            return [Color(red: 0.18, green: 0.19, blue: 0.20), Color(red: 0.09, green: 0.09, blue: 0.10)]
        }
    }
}

struct NewHabitDiscoverySuggestion: Identifiable, Hashable {
    let category: NewHabitDiscoveryCategory
    let title: String
    let quote: String?
    let author: String?

    var id: String { "\(category.rawValue)-\(title)" }
    var hasQuote: Bool { quote?.isEmpty == false }
}

struct NewHabitDiscoveryMetric: Identifiable, Hashable {
    enum Kind: String, Hashable {
        case timeRange
        case screenTimeBlock
        case healthData
    }

    let kind: Kind
    let text: String

    var id: String { "\(kind.rawValue)-\(text)" }
}

struct NewHabitAutofillOption: Identifiable {
    enum Template: String {
        case track
        case timer
        case schedule
    }

    let id: String
    let template: Template
    let title: String
    let subtitle: String
    let emoji: String
    let accentColor: Color
    let metrics: [NewHabitDiscoveryMetric]
    let draft: HabitDraft
}

@MainActor
@Observable
final class NewHabitDiscoveryViewModel {
    var searchText: String = ""
    var selectedCategory: NewHabitDiscoveryCategory = .popular

    private let catalog = NewHabitDiscoveryCatalog.suggestions

    var categories: [NewHabitDiscoveryCategory] {
        NewHabitDiscoveryCategory.allCases
    }

    var isSearching: Bool {
        !trimmedSearchText.isEmpty
    }

    var smartAutofillOptions: [NewHabitAutofillOption] {
        guard isSearching else { return [] }

        let query = trimmedSearchText

        return [
            buildAutofillOption(template: .track, query: query),
            buildAutofillOption(template: .timer, query: query),
            buildAutofillOption(template: .schedule, query: query)
        ]
    }

    var similarIdeaSuggestions: [NewHabitDiscoverySuggestion] {
        guard isSearching else { return [] }

        let query = normalizedSuggestionTitle(trimmedSearchText)
        guard query.count >= 2 else { return [] }
        let excludedTitles = Set(smartAutofillOptionTitles(for: trimmedSearchText).map(normalizedSuggestionTitle(_:)))

        let ranked = catalog
            .map { suggestion -> (NewHabitDiscoverySuggestion, Int) in
                (suggestion, similarityScore(for: suggestion, query: query))
            }
            .filter { $0.1 > 0 }
            .sorted { lhs, rhs in
                if lhs.1 != rhs.1 { return lhs.1 > rhs.1 }
                if lhs.0.category == selectedCategory && rhs.0.category != selectedCategory { return true }
                if lhs.0.category != selectedCategory && rhs.0.category == selectedCategory { return false }
                return lhs.0.title < rhs.0.title
            }

        var seen = Set<String>()
        var unique: [NewHabitDiscoverySuggestion] = []
        for (suggestion, _) in ranked {
            let normalizedTitle = normalizedSuggestionTitle(suggestion.title)
            if excludedTitles.contains(normalizedTitle) { continue }
            if seen.contains(normalizedTitle) { continue }
            seen.insert(normalizedTitle)
            unique.append(suggestion)
            if unique.count == 6 { break }
        }

        return unique
    }

    var searchCompletionSuggestions: [String] {
        guard isSearching else { return [] }

        var ordered: [String] = []
        ordered.append(contentsOf: smartAutofillOptions.map(\.title))
        ordered.append(contentsOf: similarIdeaSuggestions.map(\.title))

        var seen = Set<String>()
        return ordered.filter { title in
            let normalized = normalizedSuggestionTitle(title)
            if seen.contains(normalized) { return false }
            seen.insert(normalized)
            return true
        }
    }

    var featuredSuggestions: [NewHabitDiscoverySuggestion] {
        let suggestionsWithQuotes = filteredSuggestions.filter(\.hasQuote)
        return suggestionsWithQuotes
    }

    var rowSuggestions: [NewHabitDiscoverySuggestion] {
        let featuredIDs = Set(featuredSuggestions.map(\.id))
        return filteredSuggestions.filter { !featuredIDs.contains($0.id) }
    }

    var filteredPopularSuggestions: [NewHabitDiscoverySuggestion] {
        let popular = catalog.filter { $0.category == .popular }
        guard !trimmedSearchText.isEmpty else { return popular }
        return popular.filter { $0.matches(trimmedSearchText) }
    }

    var hasAnyResults: Bool {
        !featuredSuggestions.isEmpty || !rowSuggestions.isEmpty
    }

    var sectionTitle: String {
        trimmedSearchText.isEmpty ? selectedCategory.rawValue : "Results"
    }

    var sectionSubtitle: String {
        if trimmedSearchText.isEmpty {
            return "Start from a suggestion, then fine-tune it in the builder."
        }
        return "Search matches in \(selectedCategory.rawValue.lowercased())."
    }

    func makeCustomDraft() -> HabitDraft {
        let query = trimmedSearchText
        guard !query.isEmpty else {
            return HabitDraft(
                name: "",
                emoji: randomEditorEmoji(),
                type: .track,
                selectedDays: Set(1...7)
            )
        }

        let preset = healthSuggestionPreset(forQuery: query)
        return HabitDraft(
            name: normalizedDraftName(from: displayHabitTitle(query)),
            emoji: emoji(forQuery: query, type: .track),
            type: .track,
            selectedDays: Set(1...7),
            goalEnabled: preset != nil,
            goalValue: preset?.goalValue,
            goalUnit: preset?.goalUnit,
            healthSync: preset.map { HabitHealthSyncDraft(metric: $0.metric, isEnabled: true) }
        )
    }

    func makeDraft(for suggestion: NewHabitDiscoverySuggestion) -> HabitDraft {
        let preset = healthSuggestionPreset(forTitle: suggestion.title)
        let type: HabitType = preset == nil ? inferredType(for: suggestion) : .track

        return HabitDraft(
            name: normalizedDraftName(from: suggestion.title),
            emoji: emoji(for: suggestion),
            type: type,
            selectedDays: Set(1...7),
            reminderOn: false,
            reminderAt: nil,
            timezone: TimeZone.current.identifier,
            visionId: nil,
            visionTag: nil,
            visionEmoji: nil,
            fromTime: defaultStartTime(for: suggestion),
            toTime: defaultEndTime(for: suggestion),
            goalEnabled: preset != nil,
            goalValue: preset?.goalValue,
            goalUnit: preset?.goalUnit,
            healthSync: preset.map { HabitHealthSyncDraft(metric: $0.metric, isEnabled: true) },
            durationSeconds: type == .timer ? inferredDuration(for: suggestion) : nil,
            blockedApps: []
        )
    }

    func makeDraft(for autofill: NewHabitAutofillOption) -> HabitDraft {
        var draft = autofill.draft
        draft.name = normalizedDraftName(from: autofill.title)
        if draft.type == .track && draft.healthSync == nil {
            draft.goalEnabled = false
            draft.goalValue = nil
            draft.goalUnit = nil
        }
        return draft
    }

    func displayEmoji(for suggestion: NewHabitDiscoverySuggestion) -> String {
        emoji(for: suggestion)
    }

    func displayMetrics(for suggestion: NewHabitDiscoverySuggestion) -> [NewHabitDiscoveryMetric] {
        var metrics: [NewHabitDiscoveryMetric] = []

        if let placeholderTimeRange = placeholderTimeRange(for: suggestion) {
            metrics.append(NewHabitDiscoveryMetric(kind: .timeRange, text: placeholderTimeRange))
        }

        if supportsScreenTimePlaceholder(for: suggestion) {
            metrics.append(NewHabitDiscoveryMetric(kind: .screenTimeBlock, text: "Screen Time Block"))
        }

        if supportsHealthDataPlaceholder(for: suggestion) {
            metrics.append(NewHabitDiscoveryMetric(kind: .healthData, text: "Apple Health"))
        }

        return metrics
    }

    private var trimmedSearchText: String {
        searchText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var filteredSuggestions: [NewHabitDiscoverySuggestion] {
        let scoped = catalog.filter { $0.category == selectedCategory }
        guard !trimmedSearchText.isEmpty else { return scoped }
        return scoped.filter { $0.matches(trimmedSearchText) }
    }

    // MARK: - Smart Autofill

    private static let screenBlockKeywords: [String] = [
        "phone", "screen", "social", "instagram", "tiktok", "youtube", "doomscroll", "reddit",
        "gaming", "x ", "twitter", "facebook", "snapchat", "app"
    ]

    private static let blockableAppsByKeyword: [(keyword: String, app: String)] = [
        ("instagram", "Instagram"),
        ("tiktok", "TikTok"),
        ("youtube", "YouTube"),
        ("reddit", "Reddit"),
        ("twitter", "X"),
        ("x ", "X"),
        ("facebook", "Facebook"),
        ("snapchat", "Snapchat"),
        ("gaming", "Games")
    ]

    private static let queryStopWords: Set<String> = [
        "a", "an", "the", "to", "for", "of", "in", "on", "at", "and", "or", "my", "me", "with"
    ]

    private func buildAutofillOption(template: NewHabitAutofillOption.Template, query: String) -> NewHabitAutofillOption {
        let shouldSuggestScreenBlocking = queryNeedsScreenBlocking(query)
        let blockedApps = suggestedBlockedApps(for: query)

        let title: String
        let subtitle: String
        let type: HabitType
        let fromTime: DateComponents?
        let toTime: DateComponents?
        let goalEnabled: Bool
        let goalValue: Int?
        let goalUnit: String?
        let durationSeconds: Int?
        let scheduleRangeMetricText: String?
        let accentColor: Color

        switch template {
        case .track:
            title = trackAutofillTitle(for: query)
            subtitle = "Track this habit with a measurable daily target."
            type = .track
            fromTime = nil
            toTime = nil
            goalEnabled = false
            goalValue = nil
            goalUnit = nil
            durationSeconds = nil
            scheduleRangeMetricText = nil
            accentColor = Color(red: 0.49, green: 0.74, blue: 0.36)
        case .timer:
            title = timerAutofillTitle(for: query)
            subtitle = "Run this habit as a focused timed session."
            type = .timer
            fromTime = nil
            toTime = nil
            goalEnabled = false
            goalValue = nil
            goalUnit = nil
            durationSeconds = inferredDuration(fromQuery: query)
            scheduleRangeMetricText = nil
            accentColor = Color(red: 0.96, green: 0.76, blue: 0.39)
        case .schedule:
            title = scheduleAutofillTitle(for: query, screenBlocking: shouldSuggestScreenBlocking)
            subtitle = "Keep this habit inside a fixed daily time window."
            type = .schedule
            let window = inferredScheduleWindow(fromQuery: query, screenBlocking: shouldSuggestScreenBlocking)
            fromTime = window.start
            toTime = window.end
            goalEnabled = false
            goalValue = nil
            goalUnit = nil
            durationSeconds = nil
            scheduleRangeMetricText = "\(formattedTime(window.start)) – \(formattedTime(window.end))"
            accentColor = Color(red: 0.36, green: 0.52, blue: 0.92)
        }

        var metrics: [NewHabitDiscoveryMetric] = []
        if let scheduleRangeMetricText {
            metrics.append(NewHabitDiscoveryMetric(kind: .timeRange, text: scheduleRangeMetricText))
        }
        if shouldSuggestScreenBlocking {
            metrics.append(NewHabitDiscoveryMetric(kind: .screenTimeBlock, text: "Screen Time Block"))
        }
        let trackHealthPreset = type == .track ? healthSuggestionPreset(forQuery: query) : nil
        if trackHealthPreset != nil && type == .track {
            metrics.append(NewHabitDiscoveryMetric(kind: .healthData, text: "Apple Health"))
        }

        let draft = HabitDraft(
            name: title,
            emoji: emoji(forQuery: query, type: type),
            type: type,
            selectedDays: Set(1...7),
            reminderOn: false,
            reminderAt: nil,
            timezone: TimeZone.current.identifier,
            visionId: nil,
            visionTag: nil,
            visionEmoji: nil,
            fromTime: fromTime,
            toTime: toTime,
            goalEnabled: trackHealthPreset != nil ? true : goalEnabled,
            goalValue: trackHealthPreset?.goalValue ?? goalValue,
            goalUnit: trackHealthPreset?.goalUnit ?? goalUnit,
            healthSync: trackHealthPreset.map { HabitHealthSyncDraft(metric: $0.metric, isEnabled: true) },
            durationSeconds: durationSeconds,
            blockedApps: shouldSuggestScreenBlocking ? blockedApps : []
        )

        return NewHabitAutofillOption(
            id: "\(template.rawValue)-\(normalizedSuggestionTitle(query))",
            template: template,
            title: title,
            subtitle: subtitle,
            emoji: emoji(forQuery: query, type: type),
            accentColor: accentColor,
            metrics: metrics,
            draft: draft
        )
    }

    private func smartAutofillOptionTitles(for query: String) -> [String] {
        [
            trackAutofillTitle(for: query),
            timerAutofillTitle(for: query),
            scheduleAutofillTitle(for: query, screenBlocking: queryNeedsScreenBlocking(query))
        ]
    }

    private func trackAutofillTitle(for query: String) -> String {
        displayHabitTitle(query)
    }

    private func timerAutofillTitle(for query: String) -> String {
        let normalized = normalizedSuggestionTitle(query)
        if hasExplicitDuration(in: normalized) {
            return displayHabitTitle(query)
        }
        return "\(displayHabitTitle(query)) for 10 minutes"
    }

    private func scheduleAutofillTitle(for query: String, screenBlocking: Bool) -> String {
        let normalized = normalizedSuggestionTitle(query)
        if hasScheduleCue(in: normalized) {
            return displayHabitTitle(query)
        }
        if screenBlocking {
            let raw = removeNegativePrefix(from: displayHabitTitle(query))
            return "No \(raw) after 9:00 pm"
        }
        return "\(displayHabitTitle(query)) after 7:00 pm"
    }

    private func queryNeedsScreenBlocking(_ query: String) -> Bool {
        let normalized = normalizedSuggestionTitle(query)
        return Self.screenBlockKeywords.contains { normalized.contains($0) }
    }

    private func suggestedBlockedApps(for query: String) -> [String] {
        let normalized = normalizedSuggestionTitle(query)
        var apps: [String] = []
        for pair in Self.blockableAppsByKeyword where normalized.contains(pair.keyword) {
            if !apps.contains(pair.app) {
                apps.append(pair.app)
            }
        }
        return apps
    }

    private func inferredDuration(fromQuery query: String) -> Int {
        let normalized = normalizedSuggestionTitle(query)
        let number = firstNumber(in: normalized)

        if normalized.contains("hour") {
            return max(1, number ?? 1) * 60 * 60
        }
        if normalized.contains("second") {
            return max(10, number ?? 30)
        }
        if normalized.contains("minute") || normalized.contains("min") {
            return max(1, number ?? 10) * 60
        }
        return 10 * 60
    }

    private func inferredScheduleWindow(fromQuery query: String, screenBlocking: Bool) -> (start: DateComponents, end: DateComponents) {
        let normalized = normalizedSuggestionTitle(query)
        let parsedTimes = extractedClockTimes(from: normalized)

        if normalized.contains("between"), parsedTimes.count >= 2 {
            return (parsedTimes[0], parsedTimes[1])
        }
        if normalized.contains("before") || normalized.contains("by") {
            if let first = parsedTimes.first {
                return (DateComponents(hour: 6, minute: 0), first)
            }
            if normalized.contains("noon") {
                return (DateComponents(hour: 6, minute: 0), DateComponents(hour: 12, minute: 0))
            }
        }
        if normalized.contains("after"), let first = parsedTimes.first {
            return (first, DateComponents(hour: 23, minute: 0))
        }
        if normalized.contains("morning") {
            return (DateComponents(hour: 6, minute: 0), DateComponents(hour: 12, minute: 0))
        }
        if normalized.contains("afternoon") {
            return (DateComponents(hour: 12, minute: 0), DateComponents(hour: 17, minute: 0))
        }
        if normalized.contains("evening") {
            return (DateComponents(hour: 18, minute: 0), DateComponents(hour: 23, minute: 0))
        }
        if normalized.contains("night") || normalized.contains("before bed") {
            return (DateComponents(hour: 20, minute: 0), DateComponents(hour: 23, minute: 0))
        }
        if screenBlocking {
            return (DateComponents(hour: 21, minute: 0), DateComponents(hour: 23, minute: 0))
        }
        return (DateComponents(hour: 19, minute: 0), DateComponents(hour: 23, minute: 0))
    }

    private func similarityScore(for suggestion: NewHabitDiscoverySuggestion, query: String) -> Int {
        let title = normalizedSuggestionTitle(suggestion.title)
        let quote = normalizedSuggestionTitle(suggestion.quote ?? "")
        let author = normalizedSuggestionTitle(suggestion.author ?? "")
        let tokens = queryTokens(from: query)

        var score = 0
        let hasDirectMatch = title.localizedStandardContains(query) || query.localizedStandardContains(title)
        if hasDirectMatch {
            score += 12
        }

        var hasTokenEvidence = false
        for token in tokens {
            if title.contains(token) {
                score += 4
                hasTokenEvidence = true
            } else if quote.contains(token) || author.contains(token) {
                score += 2
                hasTokenEvidence = true
            }
        }

        guard hasDirectMatch || hasTokenEvidence else {
            return 0
        }

        if suggestion.category == selectedCategory {
            score += 2
        }

        return score
    }

    private func queryTokens(from query: String) -> [String] {
        normalizedSuggestionTitle(query)
            .split { !$0.isLetter && !$0.isNumber }
            .map(String.init)
            .filter { $0.count >= 2 && !Self.queryStopWords.contains($0) }
    }

    private func extractedClockTimes(from text: String) -> [DateComponents] {
        let pattern = #"(\d{1,2})(?::(\d{2}))?\s*(am|pm)"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
            return []
        }

        let range = NSRange(text.startIndex..., in: text)
        return regex.matches(in: text, options: [], range: range).compactMap { match in
            guard
                let hourRange = Range(match.range(at: 1), in: text),
                let periodRange = Range(match.range(at: 3), in: text)
            else {
                return nil
            }

            let minute: Int = {
                guard
                    let minuteRange = Range(match.range(at: 2), in: text),
                    let value = Int(text[minuteRange])
                else {
                    return 0
                }
                return value
            }()

            var hour = Int(text[hourRange]) ?? 0
            let period = text[periodRange].lowercased()
            if period == "pm", hour < 12 { hour += 12 }
            if period == "am", hour == 12 { hour = 0 }

            return DateComponents(hour: hour, minute: minute)
        }
    }

    private func firstNumber(in text: String) -> Int? {
        text
            .split { !$0.isNumber }
            .compactMap { Int($0) }
            .first
    }

    private func hasExplicitDuration(in text: String) -> Bool {
        text.contains("minute")
            || text.contains(" min")
            || text.contains("hour")
            || text.contains("second")
    }

    private func hasScheduleCue(in text: String) -> Bool {
        text.contains("before")
            || text.contains("after")
            || text.contains("between")
            || text.contains("by ")
            || text.contains("morning")
            || text.contains("afternoon")
            || text.contains("evening")
            || text.contains("night")
            || text.contains("noon")
            || text.contains("bed")
    }

    private func displayHabitTitle(_ text: String) -> String {
        let compact = text
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard let first = compact.first else { return text }
        return first.uppercased() + compact.dropFirst()
    }

    private func removeNegativePrefix(from title: String) -> String {
        let lowered = normalizedSuggestionTitle(title)
        if lowered.hasPrefix("no ") {
            return String(title.dropFirst(3))
        }
        if lowered.hasPrefix("limit ") {
            return String(title.dropFirst(6))
        }
        if lowered.hasPrefix("less ") {
            return String(title.dropFirst(5))
        }
        return title
    }

    private func normalizedDraftName(from displayTitle: String) -> String {
        let rules = [
            // "Do 60 minutes of deep work" -> "deep work"
            #"(?i)^do\s+\d+\s*(?:second|seconds|minute|minutes|hour|hours)\s+of\s+"#,

            // Remove quantified target chunks:
            // "5 000 steps", "50 body weight squats", "8 glasses of"
            #"(?i)\b(?:\d{1,3}(?:[ ,]\d{3})*|one|two|three|four|five|six|seven|eight|nine|ten)\s+(?:\w+\s+){0,2}?(?:second|seconds|minute|minutes|hour|hours|step|steps|rep|reps|mile|miles|km|kilometer|kilometers|meter|meters|glass|glasses|cup|cups|litre|litres|liter|liters|calorie|calories|flight|flights|pushup|pushups|squat|squats|times?)\b\s*(?:of\b)?"#,

            // Remove schedule clauses with clock times.
            #"(?i)\s+(?:before|after|by)\s+\d{1,2}(?::\d{2})?\s*(?:am|pm)\b"#,
            #"(?i)\s+(?:before|after)\s+noon\b"#,
            #"(?i)\s+between\s+\d{1,2}(?::\d{2})?\s*(?:am|pm)\s+(?:and|-)\s+\d{1,2}(?::\d{2})?\s*(?:am|pm)\b"#,

            // Fallback: remove standalone clock token remnants.
            #"(?i)\b\d{1,2}(?::\d{2})?\s*(?:am|pm)\b"#,

            // Remove explicit recurrence wording.
            #"(?i)\b(?:daily|every day|per day)\b"#
        ]

        var normalized = displayTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        for rule in rules {
            normalized = normalized.replacingOccurrences(of: rule, with: "", options: [.regularExpression])
        }

        // Common residue cleanup after quantified phrase stripping.
        normalized = normalized
            .replacingOccurrences(of: "(?i)\\bdrink\\s+of\\b", with: "Drink", options: [.regularExpression])
            .replacingOccurrences(of: "(?i)\\b(?:before|after|by|between|and)\\b$", with: "", options: [.regularExpression])
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))

        normalized = trimTrailingFillerWords(from: normalized)

        if normalized.isEmpty {
            return displayHabitTitle(displayTitle)
        }

        return displayHabitTitle(normalized)
    }

    private func trimTrailingFillerWords(from text: String) -> String {
        var result = text
        let filler = ["of", "for", "to", "and", "by", "before", "after", "between"]

        while true {
            let tokens = result.split(separator: " ")
            guard let last = tokens.last else { break }
            if filler.contains(last.lowercased()) {
                result = tokens.dropLast().joined(separator: " ")
            } else {
                break
            }
        }

        return result
    }

    private func emoji(forQuery query: String, type: HabitType) -> String {
        let category: NewHabitDiscoveryCategory = queryNeedsScreenBlocking(query) ? .focusAndScreentime : .others
        let suggestion = NewHabitDiscoverySuggestion(category: category, title: query, quote: nil, author: nil)
        let inferred = emoji(for: suggestion)

        if inferred != "✅" { return inferred }

        switch type {
        case .track: return "✅"
        case .timer: return "⏱️"
        case .schedule: return "🗓️"
        }
    }

    private func randomEditorEmoji() -> String {
        let reservedTemplateEmojis: Set<String> = ["✅", "⏱️", "🗓️"]
        var candidate = HabitDraft.randomEmoji()
        var attempts = 0
        while reservedTemplateEmojis.contains(candidate) && attempts < 8 {
            candidate = HabitDraft.randomEmoji()
            attempts += 1
        }
        return candidate
    }

    private func hasExplicitDurationCue(in title: String) -> Bool {
        let pattern = #"(?i)\b(?:\d+|one|two|three|four|five|six|seven|eight|nine|ten)\s*(?:h|hr|hrs|hour|hours|min|mins|minute|minutes|sec|secs|second|seconds)\b"#
        return title.range(of: pattern, options: .regularExpression) != nil
    }

    private func inferredType(for suggestion: NewHabitDiscoverySuggestion) -> HabitType {
        let title = suggestion.title.lowercased()

        let scheduleKeywords = [
            "before", "after", "outside", "out of", "by 10pm", "by 7am",
            "another room", "sabbath", "screen time block", "family time",
            "phone away", "no blue light", "no caffeine", "no liquids",
            "no alcohol", "finish last meal", "gaming to 1 hour", "before noon",
            "delay first nicotine use", "sleep with phone"
        ]
        if scheduleKeywords.contains(where: title.contains) || hasScheduleCue(in: title) {
            return .schedule
        }

        if hasExplicitDurationCue(in: title) {
            return .timer
        }

        return .track
    }

    private func inferredDuration(for suggestion: NewHabitDiscoverySuggestion) -> Int? {
        guard inferredType(for: suggestion) == .timer else { return nil }

        let title = suggestion.title.lowercased()
        let firstNumber = title
            .split(separator: " ")
            .compactMap { Int($0.replacingOccurrences(of: ",", with: "")) }
            .first

        if title.contains("1 hour") {
            return 60 * 60
        }
        if title.contains("one page") {
            return 15 * 60
        }
        if title.contains("swim") {
            return 20 * 60
        }
        if let firstNumber {
            return firstNumber * 60
        }
        return 10 * 60
    }

    private func defaultStartTime(for suggestion: NewHabitDiscoverySuggestion) -> DateComponents? {
        guard inferredType(for: suggestion) == .schedule else { return nil }

        let title = suggestion.title.lowercased()
        if title.contains("before 10am") { return DateComponents(hour: 6, minute: 0) }
        if title.contains("after 7pm") { return DateComponents(hour: 19, minute: 0) }
        if title.contains("before noon") { return DateComponents(hour: 6, minute: 0) }
        if title.contains("by 10pm") { return DateComponents(hour: 22, minute: 0) }
        if title.contains("by 7am") { return DateComponents(hour: 7, minute: 0) }
        if title.contains("after 8pm") { return DateComponents(hour: 20, minute: 0) }
        if title.contains("after 12pm") { return DateComponents(hour: 12, minute: 0) }
        if title.contains("after 5pm") { return DateComponents(hour: 17, minute: 0) }
        if title.contains("outside bedroom") || title.contains("out of bedroom") || title.contains("phone away at 9pm") {
            return DateComponents(hour: 21, minute: 0)
        }
        return DateComponents(hour: 20, minute: 0)
    }

    private func defaultEndTime(for suggestion: NewHabitDiscoverySuggestion) -> DateComponents? {
        guard inferredType(for: suggestion) == .schedule else { return nil }

        let title = suggestion.title.lowercased()
        if title.contains("before 10am") { return DateComponents(hour: 10, minute: 0) }
        if title.contains("after 7pm") { return DateComponents(hour: 23, minute: 0) }
        if title.contains("before noon") { return DateComponents(hour: 12, minute: 0) }
        if title.contains("by 10pm") { return DateComponents(hour: 23, minute: 0) }
        if title.contains("by 7am") { return DateComponents(hour: 8, minute: 0) }
        if title.contains("after 8pm") { return DateComponents(hour: 23, minute: 0) }
        if title.contains("after 12pm") { return DateComponents(hour: 23, minute: 0) }
        if title.contains("after 5pm") { return DateComponents(hour: 23, minute: 0) }
        if title.contains("before bed") { return DateComponents(hour: 23, minute: 0) }
        return DateComponents(hour: 23, minute: 0)
    }

    private func emoji(for suggestion: NewHabitDiscoverySuggestion) -> String {
        let title = suggestion.title.lowercased()

        if title.contains("deep work") { return "🎯" }
        if title.contains("workout") || title.contains("body weight workout") { return "🏋️" }
        if title.contains("pushups") { return "🤸" }
        if title.contains("squats") { return "🦵" }
        if title.contains("plank") { return "🪵" }
        if title.contains("bike") { return "🚴" }
        if title.contains("run") { return "🏃" }
        if title.contains("swim") { return "🏊" }
        if title.contains("row") { return "🚣" }
        if title.contains("stairs") { return "🪜" }
        if title.contains("walk") || title.contains("steps") { return "🚶" }
        if title.contains("stand every hour") { return "🧍" }
        if title.contains("sun salutations") { return "🌞" }
        if title.contains("calories") { return "🔥" }
        if title.contains("stretch") || title.contains("mobility") || title.contains("foam roll") || title.contains("desk stretches") {
            return "🤸‍♀️"
        }
        if title.contains("meditate") || title.contains("breathing") || title.contains("mindful") {
            return "🧘"
        }
        if title.contains("nsdr") { return "😌" }
        if title.contains("write") || title.contains("journal") || title.contains("morning pages") {
            return "✍️"
        }
        if title.contains("read") || title.contains("audiobook") {
            return "📚"
        }
        if title.contains("language") { return "🗣️" }
        if title.contains("crossword") { return "🧩" }
        if title.contains("fact") || title.contains("teach someone") || title.contains("summarize") {
            return "🧠"
        }
        if title.contains("instrument") { return "🎸" }
        if title.contains("hug") { return "🫂" }
        if title.contains("partner") { return "💞" }
        if title.contains("friend") { return "👋" }
        if title.contains("parents") { return "☎️" }
        if title.contains("stranger") { return "🙂" }
        if title.contains("child") { return "🧸" }
        if title.contains("thank-you") { return "💌" }
        if title.contains("gratitude") || title.contains("grateful") {
            return "🙏"
        }
        if title.contains("yoga") { return "🧘" }
        if title.contains("sleep") || title.contains("bed") || title.contains("wake up") || title.contains("sleep mask") {
            return "😴"
        }
        if title.contains("sleep with phone") || title.contains("phone out of bedroom") || title.contains("phone outside bedroom") {
            return "🛏️"
        }
        if title.contains("protein") || title.contains("breakfast") || title.contains("meal") || title.contains("food") {
            return "🍳"
        }
        if title.contains("salad") { return "🥗" }
        if title.contains("fruit") { return "🍎" }
        if title.contains("greek yogurt") { return "🥣" }
        if title.contains("protein shake") { return "🥤" }
        if title.contains("soda") || title.contains("sugary drinks") { return "🥤" }
        if title.contains("dessert") || title.contains("treat") { return "🍰" }
        if title.contains("snack") { return "🍿" }
        if title.contains("vitamins") { return "💊" }
        if title.contains("labels") { return "🏷️" }
        if title.contains("cook dinner") { return "🍲" }
        if title.contains("hard thing") { return "⚡" }
        if title.contains("most important work") || title.contains("top priority") {
            return "📌"
        }
        if title.contains("water") || title.contains("hydrate") { return "💧" }
        if title.contains("sunlight") { return "☀️" }
        if title.contains("cold shower") { return "🚿" }
        if title.contains("social media") { return "📵" }
        if title.contains("phone") || title.contains("screen") { return "📱" }
        if title.contains("digital sabbath") { return "🛑" }
        if title.contains("screen time block") { return "⛔️" }
        if title.contains("email") { return "📫" }
        if title.contains("family time") { return "👨‍👩‍👧" }
        if title.contains("milk") { return "🥛" }
        if title.contains("gaming") { return "🎮" }
        if title.contains("alcohol") || title.contains("drink") || title.contains("drinks") { return "🍷" }
        if title.contains("nicotine") { return "🚭" }
        if title.contains("porn") { return "🙈" }
        if title.contains("urge surf") { return "🌊" }
        if title.contains("laundry") { return "🧺" }
        if title.contains("clean") { return "🧼" }
        if title.contains("floss") { return "🪥" }
        if title.contains("plants") { return "🪴" }
        if title.contains("make your bed") { return "🛏️" }

        switch suggestion.category {
        case .popular: return "✨"
        case .exerciseMovement: return "🏃"
        case .focusAndScreentime: return "📵"
        case .diet: return "🍎"
        case .sleep: return "🛌"
        case .relationships: return "💬"
        case .learningAndSkills: return "📖"
        case .mindfulness: return "🌿"
        case .addictiveBehaviors: return "🧠"
        case .others: return "✅"
        }
    }

    // MARK: - Design Placeholders

    private func placeholderTimeRange(for suggestion: NewHabitDiscoverySuggestion) -> String? {
        let title = suggestion.title.lowercased()

        if title.contains("family time") {
            return "6:00 pm – 8:00 pm"
        }

        guard inferredType(for: suggestion) == .schedule,
              let start = defaultStartTime(for: suggestion),
              let end = defaultEndTime(for: suggestion)
        else {
            return nil
        }

        return "\(formattedTime(start)) – \(formattedTime(end))"
    }

    // MARK: - Screen Time Compatibility

    /// Strict allowlist for habits that clearly map to app/site blocking behavior.
    /// This avoids attaching Screen Time badges to habits that are behavioral-only.
    private static let screenTimeCompatibleSuggestionTitles: Set<String> = [
        "do 60 minutes of deep work",
        "digital sabbath",
        "no social media before 10am",
        "no social media after 7pm",
        "screen time block",
        "limit gaming to 1 hour",
        "no gaming before noon"
    ]

    private func supportsScreenTimePlaceholder(for suggestion: NewHabitDiscoverySuggestion) -> Bool {
        Self.screenTimeCompatibleSuggestionTitles.contains(normalizedSuggestionTitle(suggestion.title))
    }

    // MARK: - Health Data Compatibility

    private struct HealthSuggestionPreset {
        let metric: HabitHealthMetric
        let goalValue: Int
        let goalUnit: String
    }

    /// Exact-title presets to avoid false-positive Health sync links.
    private static let healthSuggestionPresets: [String: HealthSuggestionPreset] = [
        "walk 5 000 steps": .init(metric: .stepCount, goalValue: 5_000, goalUnit: "steps"),
        "burn 500 active calories": .init(metric: .activeEnergyBurned, goalValue: 500, goalUnit: "kcal"),
        "climb 10 flights of stairs": .init(metric: .flightsClimbed, goalValue: 10, goalUnit: "floors"),
        "bike 3 miles": .init(metric: .distanceCycling, goalValue: 3, goalUnit: "mi"),
        "run 1 mile": .init(metric: .distanceWalkingRunning, goalValue: 1, goalUnit: "mi"),
        "swim": .init(metric: .distanceSwimming, goalValue: 1, goalUnit: "km"),
        "row 2 000 meters": .init(metric: .distanceRowing, goalValue: 2_000, goalUnit: "m"),
        "get 8 hours of sleep": .init(metric: .sleepHours, goalValue: 8, goalUnit: "h"),
        "drink 8 glasses of water": .init(metric: .dietaryWater, goalValue: 2, goalUnit: "l"),
        "meditate for 5 minutes": .init(metric: .mindfulMinutes, goalValue: 5, goalUnit: "min"),
        "box breathing": .init(metric: .mindfulMinutes, goalValue: 5, goalUnit: "min"),
        "4-7-8 breathing": .init(metric: .mindfulMinutes, goalValue: 5, goalUnit: "min"),
        "breathwork for 5 minutes": .init(metric: .mindfulMinutes, goalValue: 5, goalUnit: "min"),
        "gratitude meditation": .init(metric: .mindfulMinutes, goalValue: 10, goalUnit: "min"),
        "nsdr meditation for 10 minutes": .init(metric: .mindfulMinutes, goalValue: 10, goalUnit: "min"),
        "stress relief meditation": .init(metric: .mindfulMinutes, goalValue: 10, goalUnit: "min"),
        "wim hof breathing": .init(metric: .mindfulMinutes, goalValue: 10, goalUnit: "min"),
        "sleep meditation before bed": .init(metric: .mindfulMinutes, goalValue: 10, goalUnit: "min"),
        "yoga for 10 minutes": .init(metric: .exerciseMinutes, goalValue: 10, goalUnit: "min"),
        "bedtime yoga": .init(metric: .exerciseMinutes, goalValue: 10, goalUnit: "min"),
        "gentle yoga for relaxation": .init(metric: .exerciseMinutes, goalValue: 10, goalUnit: "min"),
        "workout 15 minutes": .init(metric: .exerciseMinutes, goalValue: 15, goalUnit: "min"),
        "body weight workout": .init(metric: .exerciseMinutes, goalValue: 20, goalUnit: "min"),
        "zone 2 cardio for 15 minutes": .init(metric: .exerciseMinutes, goalValue: 15, goalUnit: "min")
    ]

    private func supportsHealthDataPlaceholder(for suggestion: NewHabitDiscoverySuggestion) -> Bool {
        healthSuggestionPreset(forTitle: suggestion.title) != nil
    }

    private func healthSuggestionPreset(forTitle title: String) -> HealthSuggestionPreset? {
        guard let preset = Self.healthSuggestionPresets[normalizedSuggestionTitle(title)] else {
            return nil
        }
        let unit = preset.metric.normalizedGoalUnit(preset.goalUnit)
        return .init(
            metric: preset.metric,
            goalValue: max(1, preset.goalValue),
            goalUnit: unit
        )
    }

    private func healthSuggestionPreset(forQuery query: String) -> HealthSuggestionPreset? {
        let normalized = normalizedSuggestionTitle(query)

        func preset(
            _ metric: HabitHealthMetric,
            unit: String? = nil,
            value: Int? = nil
        ) -> HealthSuggestionPreset {
            let normalizedUnit = metric.normalizedGoalUnit(unit)
            let normalizedValue = max(1, value ?? metric.defaultGoalValue(for: normalizedUnit))
            return .init(metric: metric, goalValue: normalizedValue, goalUnit: normalizedUnit)
        }

        if normalized.contains("step") {
            return preset(.stepCount)
        }
        if normalized.contains("water") {
            if normalized.contains("liter") || normalized.contains("litre") {
                return preset(.dietaryWater, unit: "l")
            }
            return preset(.dietaryWater, unit: "ml")
        }
        if normalized.contains("sleep") {
            return preset(.sleepHours)
        }
        if normalized.contains("calorie") {
            return preset(.activeEnergyBurned)
        }
        if normalized.contains("run")
            || normalized.contains("jog")
            || normalized.contains("hike")
            || normalized.contains("walk") {
            let unit = normalized.contains("mile") ? "mi" : "km"
            return preset(.distanceWalkingRunning, unit: unit)
        }
        if normalized.contains("bike") || normalized.contains("cycle") {
            let unit = normalized.contains("mile") ? "mi" : "km"
            return preset(.distanceCycling, unit: unit)
        }
        if normalized.contains("swim") {
            let unit = normalized.contains("meter") || normalized.contains("metre") ? "m" : "km"
            return preset(.distanceSwimming, unit: unit)
        }
        if normalized.contains("row") {
            let unit = normalized.contains("meter") || normalized.contains("metre") ? "m" : "km"
            return preset(.distanceRowing, unit: unit)
        }
        if normalized.contains("stairs") || normalized.contains("flight") {
            return preset(.flightsClimbed)
        }
        if normalized.contains("meditat") || normalized.contains("breath") || normalized.contains("mindful") {
            return preset(.mindfulMinutes)
        }
        if normalized.contains("workout")
            || normalized.contains("exercise")
            || normalized.contains("yoga")
            || normalized.contains("pilates")
            || normalized.contains("cardio") {
            return preset(.exerciseMinutes)
        }

        return nil
    }

    private func normalizedSuggestionTitle(_ title: String) -> String {
        title
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
    }

    private func formattedTime(_ components: DateComponents) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "h:mm a"

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone.current

        let date = calendar.date(from: components) ?? .now
        return formatter.string(from: date).lowercased()
    }

}

private extension NewHabitDiscoverySuggestion {
    func matches(_ query: String) -> Bool {
        title.localizedStandardContains(query)
            || (quote?.localizedStandardContains(query) ?? false)
            || (author?.localizedStandardContains(query) ?? false)
    }

    static func item(
        _ category: NewHabitDiscoveryCategory,
        _ title: String,
        quote: String? = nil,
        author: String? = nil
    ) -> NewHabitDiscoverySuggestion {
        NewHabitDiscoverySuggestion(category: category, title: title, quote: quote, author: author)
    }
}

private enum NewHabitDiscoveryCatalog {
    static let suggestions: [NewHabitDiscoverySuggestion] = [
        .item(.popular, "Do 60 minutes of deep work", quote: "The key to developing a deep work habit is to move beyond good intentions and add routines and rituals to your working life.", author: "Cal Newport"),
        .item(.popular, "Workout 15 minutes", quote: "My rule is to break one sweat a day.", author: "Matthew McConaughey"),
        .item(.popular, "Meditate for 5 minutes", quote: "If you ask me my three keys to a successful life, it is transcendental meditation, lift weights, and drink espresso.", author: "Jerry Seinfeld"),
        .item(.popular, "Write one page", quote: "I write every day of the year, including Christmas and my birthday.", author: "Stephen King"),
        .item(.popular, "Box Breathing", quote: "I practice box breathing in the morning, before a workout, while standing in line. It helps me slow down my breathing rate and deepen my concentration.", author: "Mark Divine"),
        .item(.popular, "Read 20 minutes", quote: "I just read and read and read. That's how knowledge works. It builds up, like compound interest.", author: "Warren Buffett"),
        .item(.popular, "Walk 5 000 steps", quote: "Walking is misunderstood, underrated. Nothing, nothing substitutes for it. Walking deprivation is similar to sleep deprivation.", author: "Nassim Nicholas Taleb"),
        .item(.popular, "Hug your partner for 20 seconds", quote: "A 20-second hug releases oxytocin, lowers cortisol, and reduces stress.", author: "John Gottman"),
        .item(.popular, "Yoga for 10 minutes", quote: "Yoga helps to strengthen and stretch my hips and lower back as well as avoid injuries.", author: "Novak Djokovic"),
        .item(.popular, "Sleep with phone out of bedroom", quote: "I declare an end to my day by removing my phone from my bedroom and putting it in a phone charging bed.", author: "Arianna Huffington"),
        .item(.popular, "Eat a high protein breakfast", quote: "I kick off my day with a slab of cod, two eggs and two cups of oatmeal.", author: "Dwayne \"The Rock\" Johnson"),
        .item(.popular, "No food after 6pm", quote: "Build this one life habit: Final food 4 hours before sleep. Never ever break it. It will change your life.", author: "Bryan Johnson"),
        .item(.popular, "Do one hard thing", quote: "Do something that sucks every day. When you overcome that suck, now you're powerful.", author: "David Goggins"),
        .item(.popular, "Write 3 things you're grateful for", quote: "I also keep a journal and write down three things I'm grateful for almost every day.", author: "Brené Brown"),
        .item(.popular, "Make your bed", quote: "No matter how sh*tty your day is, you can make your bed.", author: "Admiral William McRaven"),
        .item(.popular, "Get 8 hours of sleep", quote: "I get eight hours of sleep. I prioritize it. I think better; I have more energy. My mood is better. As a senior executive, you get paid to make a small number of high-quality decisions.", author: "Jeff Bezos"),
        .item(.popular, "Stretch for 5 minutes", quote: "You can ask any of my best friends growing up: before I went to sleep I would stretch, and as soon as I would wake up I would stretch.", author: "LeBron James"),
        .item(.popular, "Drink 8 glasses of water", quote: "Drinking at least a gallon of water a day... that is one thing that I make sure that I always do.", author: "Serena Williams"),
        .item(.popular, "Journal for 5 minutes", quote: "Journaling helps me trap my monkey mind on paper so it's not setting my agenda for the day.", author: "Tim Ferriss"),
        .item(.popular, "Get sunlight first thing", quote: "Getting sunlight in your eyes first thing in the morning is absolutely vital to mental and physical health.", author: "Andrew Huberman"),
        .item(.popular, "Swim", quote: "Generally I try to swim a mile every day, because I like the feeling and it gets me into my body.", author: "Meryl Streep"),
        .item(.popular, "Take a cold shower for 1 minute", quote: "Every morning, I wake up and plunge into a 57-degree Fahrenheit pool of water.", author: "Tony Robbins"),
        .item(.popular, "Hydrate before coffee", quote: "I wake up and drink 20 ounces of water with electrolytes.", author: "Tom Brady"),

        .item(.exerciseMovement, "Workout 15 minutes", quote: "My rule is to break one sweat a day.", author: "Matthew McConaughey"),
        .item(.exerciseMovement, "Walk 5 000 steps", quote: "Walking is misunderstood, underrated. Nothing, nothing substitutes for it. Walking deprivation is similar to sleep deprivation.", author: "Nassim Nicholas Taleb"),
        .item(.exerciseMovement, "Yoga for 10 minutes", quote: "Yoga helps to strengthen and stretch my hips and lower back as well as avoid injuries.", author: "Novak Djokovic"),
        .item(.exerciseMovement, "Stretch for 5 minutes", quote: "You can ask any of my best friends growing up: before I went to sleep I would stretch, and as soon as I would wake up I would stretch.", author: "LeBron James"),
        .item(.exerciseMovement, "Swim", quote: "Generally I try to swim a mile every day, because I like the feeling and it gets me into my body.", author: "Meryl Streep"),
        .item(.exerciseMovement, "Take a cold shower for 1 minute", quote: "Every morning, I wake up and plunge into a 57-degree Fahrenheit pool of water.", author: "Tony Robbins"),
        .item(.exerciseMovement, "1 minute plank before coffee"),
        .item(.exerciseMovement, "50 body weight squats"),
        .item(.exerciseMovement, "50 Pushups"),
        .item(.exerciseMovement, "Bike 3 miles"),
        .item(.exerciseMovement, "Body weight workout"),
        .item(.exerciseMovement, "Burn 500 active calories"),
        .item(.exerciseMovement, "Climb 10 flights of stairs"),
        .item(.exerciseMovement, "Desk stretches"),
        .item(.exerciseMovement, "Foam roll for 5 minutes"),
        .item(.exerciseMovement, "Mobility routine"),
        .item(.exerciseMovement, "Plank for 1 minute"),
        .item(.exerciseMovement, "Posture routine"),
        .item(.exerciseMovement, "Row 2 000 meters"),
        .item(.exerciseMovement, "Run 1 mile"),
        .item(.exerciseMovement, "Stand every hour"),
        .item(.exerciseMovement, "Sun salutations"),
        .item(.exerciseMovement, "Walk a lap after each meal"),
        .item(.exerciseMovement, "Zone 2 cardio for 15 minutes"),

        .item(.focusAndScreentime, "Do 60 minutes of deep work", quote: "The key to developing a deep work habit is to move beyond good intentions and add routines and rituals to your working life.", author: "Cal Newport"),
        .item(.focusAndScreentime, "No social media before 10am"),
        .item(.focusAndScreentime, "Batch-check email 2x only"),
        .item(.focusAndScreentime, "Calm sleep"),
        .item(.focusAndScreentime, "Digital sabbath"),
        .item(.focusAndScreentime, "Do most important work first"),
        .item(.focusAndScreentime, "Family time"),
        .item(.focusAndScreentime, "Keep phone in another room during meals"),
        .item(.focusAndScreentime, "No social media after 7pm"),
        .item(.focusAndScreentime, "Screen Time Block"),
        .item(.focusAndScreentime, "Sleep with phone outside bedroom"),
        .item(.focusAndScreentime, "Work with phone outside room"),
        .item(.focusAndScreentime, "Write down today's top priority"),

        .item(.diet, "Eat a high protein breakfast", quote: "I kick off my day with a slab of cod, two eggs and two cups of oatmeal.", author: "Dwayne \"The Rock\" Johnson"),
        .item(.diet, "No food after 6pm", quote: "Build this one life habit: Final food 4 hours before sleep. Never ever break it. It will change your life.", author: "Bryan Johnson"),
        .item(.diet, "Drink 8 glasses of water", quote: "Drinking at least a gallon of water a day... that is one thing that I make sure that I always do.", author: "Serena Williams"),
        .item(.diet, "Hydrate before coffee", quote: "I wake up and drink 20 ounces of water with electrolytes.", author: "Tom Brady"),
        .item(.diet, "Add Greek yogurt snack"),
        .item(.diet, "Choose water over soda"),
        .item(.diet, "Cook dinner"),
        .item(.diet, "Don't eat naked carbs"),
        .item(.diet, "Don't overeat"),
        .item(.diet, "Drink one glass of milk"),
        .item(.diet, "Drink water first thing"),
        .item(.diet, "Eat salad for lunch"),
        .item(.diet, "Have a protein shake"),
        .item(.diet, "No processed snacks"),
        .item(.diet, "No sugary drinks"),
        .item(.diet, "Pause 10 minutes before having seconds"),
        .item(.diet, "Plan tomorrow's meals"),
        .item(.diet, "Read all food labels"),
        .item(.diet, "Refill water bottle 4x"),
        .item(.diet, "Skip one dessert"),
        .item(.diet, "Skip one snack"),
        .item(.diet, "Substitute one treat with fruit"),
        .item(.diet, "Take a 5 minute walk after lunch"),
        .item(.diet, "Take vitamins"),
        .item(.diet, "Track calories at dinner"),
        .item(.diet, "Urge surf one sugar craving"),

        .item(.sleep, "Sleep with phone out of bedroom", quote: "I declare an end to my day by removing my phone from my bedroom and putting it in a phone charging bed.", author: "Arianna Huffington"),
        .item(.sleep, "Get 8 hours of sleep", quote: "I get eight hours of sleep. I prioritize it. I think better; I have more energy. My mood is better. As a senior executive, you get paid to make a small number of high-quality decisions.", author: "Jeff Bezos"),
        .item(.sleep, "Finish last meal 3 hours before bed"),
        .item(.sleep, "Get in bed by 10pm"),
        .item(.sleep, "No alcohol within 4 hours of bed"),
        .item(.sleep, "No blue light after 8pm"),
        .item(.sleep, "No caffeine after 12pm"),
        .item(.sleep, "No liquids after 8pm"),
        .item(.sleep, "Put phone away at 9pm"),
        .item(.sleep, "Read fiction before bed"),
        .item(.sleep, "Reflect on the day"),
        .item(.sleep, "Sleep meditation before bed"),
        .item(.sleep, "Wake up by 7am"),
        .item(.sleep, "Wear a sleep mask"),
        .item(.sleep, "Write tomorrow's top task before bed"),

        .item(.relationships, "Hug your partner for 20 seconds", quote: "A 20-second hug releases oxytocin, lowers cortisol, and reduces stress.", author: "John Gottman"),
        .item(.relationships, "Call your parents"),
        .item(.relationships, "Give your partner a heartfelt compliment"),
        .item(.relationships, "Make conversation with a stranger"),
        .item(.relationships, "Play on the floor with your child"),
        .item(.relationships, "Smile and say hello to a stranger"),
        .item(.relationships, "Text a friend you haven't talked to this month"),
        .item(.relationships, "Write a handwritten thank-you note"),

        .item(.learningAndSkills, "Read 20 minutes", quote: "I just read and read and read. That's how knowledge works. It builds up, like compound interest.", author: "Warren Buffett"),
        .item(.learningAndSkills, "Write one page", quote: "I write every day of the year, including Christmas and my birthday.", author: "Stephen King"),
        .item(.learningAndSkills, "Read for 10 minutes"),
        .item(.learningAndSkills, "Add one fact to spaced-repetition deck"),
        .item(.learningAndSkills, "Complete one language-app lesson"),
        .item(.learningAndSkills, "Do a daily crossword"),
        .item(.learningAndSkills, "Listen to an audiobook for 10 minutes"),
        .item(.learningAndSkills, "Practice an instrument for 10 minutes"),
        .item(.learningAndSkills, "Summarize one article in 3 bullet points"),
        .item(.learningAndSkills, "Take handwritten notes on a podcast episode"),
        .item(.learningAndSkills, "Teach someone a fact you learned today"),

        .item(.mindfulness, "Meditate for 5 minutes", quote: "If you ask me my three keys to a successful life, it is transcendental meditation, lift weights, and drink espresso.", author: "Jerry Seinfeld"),
        .item(.mindfulness, "Box Breathing", quote: "I practice box breathing in the morning, before a workout, while standing in line. It helps me slow down my breathing rate and deepen my concentration.", author: "Mark Divine"),
        .item(.mindfulness, "Journal for 5 minutes", quote: "Journaling helps me trap my monkey mind on paper so it's not setting my agenda for the day.", author: "Tim Ferriss"),
        .item(.mindfulness, "Get sunlight first thing", quote: "Getting sunlight in your eyes first thing in the morning is absolutely vital to mental and physical health.", author: "Andrew Huberman"),
        .item(.mindfulness, "4-7-8 breathing"),
        .item(.mindfulness, "Bedtime Yoga"),
        .item(.mindfulness, "Breathwork for 5 minutes"),
        .item(.mindfulness, "Gentle yoga for relaxation"),
        .item(.mindfulness, "Gratitude meditation"),
        .item(.mindfulness, "Morning pages"),
        .item(.mindfulness, "NSDR meditation for 10 minutes"),
        .item(.mindfulness, "Stress relief meditation"),
        .item(.mindfulness, "Wim Hof breathing"),

        .item(.addictiveBehaviors, "Alcohol-free day"),
        .item(.addictiveBehaviors, "Delay first nicotine use 1 hour"),
        .item(.addictiveBehaviors, "Limit 1 drink per evening"),
        .item(.addictiveBehaviors, "Limit gaming to 1 hour"),
        .item(.addictiveBehaviors, "Nicotine-free day"),
        .item(.addictiveBehaviors, "No gaming before noon"),
        .item(.addictiveBehaviors, "No nicotine after 5pm"),
        .item(.addictiveBehaviors, "Porn-free day"),
        .item(.addictiveBehaviors, "Read 10 minutes before gaming"),
        .item(.addictiveBehaviors, "Track drinks consumed"),
        .item(.addictiveBehaviors, "Track gameplay time"),
        .item(.addictiveBehaviors, "Urge surf one alcohol craving"),
        .item(.addictiveBehaviors, "Urge surf one nicotine craving"),
        .item(.addictiveBehaviors, "Urge surf one porn craving"),

        .item(.others, "Write 3 things you're grateful for", quote: "I also keep a journal and write down three things I'm grateful for almost every day.", author: "Brené Brown"),
        .item(.others, "Do one hard thing", quote: "Do something that sucks every day. When you overcome that suck, now you're powerful.", author: "David Goggins"),
        .item(.others, "Make your bed", quote: "No matter how sh*tty your day is, you can make your bed.", author: "Admiral William McRaven"),
        .item(.others, "Clean for 5 minutes"),
        .item(.others, "Do the laundry"),
        .item(.others, "Floss"),
        .item(.others, "Water houseplants")
    ]
}
