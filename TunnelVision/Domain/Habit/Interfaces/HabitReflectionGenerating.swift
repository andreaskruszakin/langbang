import Foundation

public protocol HabitReflectionGenerating: Sendable {
    func followUp(for userText: String) async throws -> String
}
