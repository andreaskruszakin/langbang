//
//  HabitOccurrenceRepositoryProtocol.swift
//  TunnelVision
//
//  Domain interface defining habit occurrence data operations.
//  Implemented by SupabaseHabitOccurrenceRepository in the Data layer.
//

import Foundation

protocol HabitOccurrenceRepositoryProtocol {
    // MARK: - Fetch
    func fetchOccurrence(id: UUID) async throws -> HabitOccurrence
    func fetchOccurrences(habitId: UUID, dayKey: String) async throws -> [HabitOccurrence]
    func fetchOccurrencesForDateRange(habitId: UUID, from: String, to: String) async throws -> [HabitOccurrence]

    // MARK: - Mutate
    func createOccurrence(_ occurrence: HabitOccurrence) async throws -> HabitOccurrence
    func updateOccurrence(_ occurrence: HabitOccurrence) async throws -> HabitOccurrence
    func updateProgress(occurrenceId: UUID, value: Double, completed: Bool) async throws
    func markSkipped(occurrenceId: UUID) async throws
    func deleteOccurrence(id: UUID) async throws
}
