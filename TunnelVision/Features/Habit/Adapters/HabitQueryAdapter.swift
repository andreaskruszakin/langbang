import Foundation

final class HabitQueryAdapter: HabitQueryService {
    private let repository: HabitRepositoryProtocol
    private let sessionProvider: AuthSessionProviding
    
    init(repository: HabitRepositoryProtocol, sessionProvider: AuthSessionProviding) {
        self.repository = repository
        self.sessionProvider = sessionProvider
    }
    
    func fetchHabits() async throws -> [Habit] {
        guard let userId = sessionProvider.getCurrentSession()?.userId else {
            return []
        }
        return try await repository.fetchHabits(userId: userId)
    }
}
