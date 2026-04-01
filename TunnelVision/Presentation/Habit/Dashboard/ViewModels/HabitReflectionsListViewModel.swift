import Foundation
import Observation

@MainActor
@Observable
final class HabitReflectionsListViewModel {
    // MARK: - Types

    struct Section: Identifiable, Equatable {
        let id: String
        let title: String
        let items: [Item]
    }

    struct Item: Identifiable, Equatable {
        let summary: HabitReflectionSummary
        var id: UUID { summary.id }
        let headline: String
        let dateLabel: String
        var createdAt: Date { summary.createdAt }
    }

    // MARK: - State

    let habitId: UUID
    let habitName: String
    let habitEmoji: String

    var sections: [Section] = []
    var isLoading = false
    var errorMessage: String?

    // MARK: - Dependencies

    @ObservationIgnored
    private let repository: HabitReflectionRepositoryProtocol
    @ObservationIgnored
    private let sessionProvider: AuthSessionProviding

    // MARK: - Internal

    @ObservationIgnored
    private var hasLoaded = false

    // MARK: - Init

    init(
        habitId: UUID,
        habitName: String,
        habitEmoji: String,
        repository: HabitReflectionRepositoryProtocol,
        sessionProvider: AuthSessionProviding
    ) {
        self.habitId = habitId
        self.habitName = habitName
        self.habitEmoji = habitEmoji
        self.repository = repository
        self.sessionProvider = sessionProvider
    }

    // MARK: - Actions

    func onAppear() async {
        guard !hasLoaded else { return }
        hasLoaded = true
        await refresh()
    }

    func refresh() async {
        guard let userId = sessionProvider.getCurrentSession()?.userId else {
            sections = []
            errorMessage = DomainError.notAuthenticated.localizedDescription
            return
        }

        isLoading = true
        errorMessage = nil

        defer {
            isLoading = false
        }

        do {
            let reflections = try await repository.fetchReflections(userId: userId, habitId: habitId, limit: 100)
            sections = makeSections(from: reflections)
        } catch {
            errorMessage = (error as? DomainError)?.localizedDescription ?? error.localizedDescription
        }
    }

    // MARK: - Mapping

    private func makeSections(from reflections: [HabitReflectionSummary]) -> [Section] {
        guard !reflections.isEmpty else { return [] }

        let sorted = reflections.sorted { $0.createdAt > $1.createdAt }
        let calendar = Date.tv_calendar

        let todayItems = sorted
            .filter { calendar.isDateInToday($0.createdAt) }
            .map(makeItem)

        var groupedByMonth: [String: [HabitReflectionSummary]] = [:]
        var monthOrder: [String] = []

        for reflection in sorted where !calendar.isDateInToday(reflection.createdAt) {
            let key = monthGroupingKey(for: reflection.createdAt)
            if groupedByMonth[key] == nil {
                groupedByMonth[key] = []
                monthOrder.append(key)
            }
            groupedByMonth[key, default: []].append(reflection)
        }

        var result: [Section] = []

        if !todayItems.isEmpty {
            result.append(
                Section(
                    id: "today",
                    title: "Today",
                    items: todayItems
                )
            )
        }

        for monthKey in monthOrder {
            let monthItems = groupedByMonth[monthKey, default: []].map(makeItem)
            guard !monthItems.isEmpty else { continue }
            result.append(
                Section(
                    id: monthKey,
                    title: monthKey,
                    items: monthItems
                )
            )
        }

        return result
    }

    private func makeItem(from summary: HabitReflectionSummary) -> Item {
        let trimmedHeadline = summary.headline.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedNote = summary.note.trimmingCharacters(in: .whitespacesAndNewlines)
        let displayText = !trimmedHeadline.isEmpty
            ? trimmedHeadline
            : (!trimmedNote.isEmpty ? trimmedNote : summary.question)

        return Item(
            summary: summary,
            headline: displayText,
            dateLabel: formattedDateLabel(from: summary.createdAt)
        )
    }

    private func monthGroupingKey(for date: Date) -> String {
        let calendar = Date.tv_calendar
        let year = calendar.component(.year, from: date)
        let currentYear = calendar.component(.year, from: Date.now)

        if year == currentYear {
            return date.formatted(Date.FormatStyle().month(.wide))
        }

        return date.formatted(Date.FormatStyle().month(.wide).year())
    }

    private func formattedDateLabel(from date: Date) -> String {
        date.formatted(Date.FormatStyle().weekday(.wide).day().month(.abbreviated))
    }
}
