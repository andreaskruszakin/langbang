import Foundation

public actor UserHabitContextProvider: HabitInspirationContextProviding {
    private let habitRepository: HabitRepositoryProtocol
    private let sessionProvider: AuthSessionProviding

    public init(
        habitRepository: HabitRepositoryProtocol,
        sessionProvider: AuthSessionProviding
    ) {
        self.habitRepository = habitRepository
        self.sessionProvider = sessionProvider
    }

    public func habitContext() async throws -> String? {
        guard let userId = sessionProvider.getCurrentSession()?.userId else { return nil }
        let habits = try await habitRepository.fetchHabits(userId: userId)
        guard !habits.isEmpty else { return nil }

        let summaries = habits.prefix(8).map { habit in
            "\(habit.emoji) \(habit.title) (\(habit.habitType.rawValue))"
        }

        return "Current habits: " + summaries.joined(separator: "; ")
    }
}
