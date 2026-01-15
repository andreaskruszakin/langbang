//
//  SupabaseHabitOccurrenceRepository.swift
//  TunnelVision
//
//  Concrete implementation of HabitOccurrenceRepositoryProtocol using Supabase.
//  Flow: Fetch DTO → Map to Domain → Return
//

import Foundation
import Supabase

final class SupabaseHabitOccurrenceRepository: HabitOccurrenceRepositoryProtocol {

    private let client: SupabaseClient

    init(client: SupabaseClient) {
        self.client = client
    }

    // MARK: - Fetch

    func fetchOccurrence(id: UUID) async throws -> HabitOccurrence {
        let occurrenceDTO: PublicSchema.HabitOccurrencesSelect = try await client
            .from("habit_occurrences")
            .select()
            .eq("id", value: id)
            .single()
            .execute()
            .value

        // Fetch associated progress
        let progressDTOs: [PublicSchema.HabitProgressSelect] = try await client
            .from("habit_progress")
            .select()
            .eq("occurrence_id", value: id)
            .limit(1)
            .execute()
            .value

        return HabitOccurrenceMapper.toDomain(occurrenceDTO, progress: progressDTOs.first)
    }

    func fetchOccurrences(habitId: UUID, dayKey: String) async throws -> [HabitOccurrence] {
        let occurrenceDTOs: [PublicSchema.HabitOccurrencesSelect] = try await client
            .from("habit_occurrences")
            .select()
            .eq("habit_id", value: habitId)
            .eq("day_key", value: dayKey)
            .execute()
            .value

        guard !occurrenceDTOs.isEmpty else { return [] }

        // Fetch progress for all occurrences
        let occurrenceIds = occurrenceDTOs.map { $0.id }
        let progressDTOs: [PublicSchema.HabitProgressSelect] = try await client
            .from("habit_progress")
            .select()
            .in("occurrence_id", values: occurrenceIds)
            .execute()
            .value

        // Create lookup dictionary for progress
        let progressByOccurrence = Dictionary(grouping: progressDTOs, by: { $0.occurrenceId })

        return occurrenceDTOs.map { occ in
            HabitOccurrenceMapper.toDomain(occ, progress: progressByOccurrence[occ.id]?.first)
        }
    }

    func fetchOccurrencesForDateRange(
        habitId: UUID,
        from startDayKey: String,
        to endDayKey: String
    ) async throws -> [HabitOccurrence] {
        let occurrenceDTOs: [PublicSchema.HabitOccurrencesSelect] = try await client
            .from("habit_occurrences")
            .select()
            .eq("habit_id", value: habitId)
            .gte("day_key", value: startDayKey)
            .lte("day_key", value: endDayKey)
            .order("day_key", ascending: true)
            .execute()
            .value

        guard !occurrenceDTOs.isEmpty else { return [] }

        // Fetch progress for all occurrences
        let occurrenceIds = occurrenceDTOs.map { $0.id }
        let progressDTOs: [PublicSchema.HabitProgressSelect] = try await client
            .from("habit_progress")
            .select()
            .in("occurrence_id", values: occurrenceIds)
            .execute()
            .value

        let progressByOccurrence = Dictionary(grouping: progressDTOs, by: { $0.occurrenceId })

        return occurrenceDTOs.map { occ in
            HabitOccurrenceMapper.toDomain(occ, progress: progressByOccurrence[occ.id]?.first)
        }
    }

    // MARK: - Mutate

    func createOccurrence(_ occurrence: HabitOccurrence) async throws -> HabitOccurrence {
        let insert = PublicSchema.HabitOccurrencesInsert(
            dayKey: occurrence.dayKey,
            endAt: occurrence.endAt.map { formatISO8601($0) },
            habitId: occurrence.habitId,
            id: occurrence.id,
            startAt: occurrence.startAt.map { formatISO8601($0) },
            updatedAt: nil
        )

        let dto: PublicSchema.HabitOccurrencesSelect = try await client
            .from("habit_occurrences")
            .insert(insert)
            .select()
            .single()
            .execute()
            .value

        return HabitOccurrenceMapper.toDomain(dto, progress: nil)
    }

    func updateOccurrence(_ occurrence: HabitOccurrence) async throws -> HabitOccurrence {
        let update = PublicSchema.HabitOccurrencesUpdate(
            dayKey: occurrence.dayKey,
            endAt: occurrence.endAt.map { formatISO8601($0) },
            habitId: occurrence.habitId,
            id: nil,
            startAt: occurrence.startAt.map { formatISO8601($0) },
            updatedAt: nil
        )

        let dto: PublicSchema.HabitOccurrencesSelect = try await client
            .from("habit_occurrences")
            .update(update)
            .eq("id", value: occurrence.id)
            .select()
            .single()
            .execute()
            .value

        // We don't update progress here as per the architecture (separate calls)
        // Map the updated occurrence DTO to domain (without progress)
        let updatedBase = HabitOccurrenceMapper.toDomain(dto, progress: nil)
        
        // Return new domain object with the original progress attached
        return HabitOccurrence(
            id: updatedBase.id,
            habitId: updatedBase.habitId,
            dayKey: updatedBase.dayKey,
            startAt: updatedBase.startAt,
            endAt: updatedBase.endAt,
            updatedAt: updatedBase.updatedAt,
            progress: occurrence.progress // Preserve the existing progress
        )
    }

    func updateProgress(occurrenceId: UUID, value: Double, completed: Bool) async throws {
        // Check if progress exists
        let existing: [PublicSchema.HabitProgressSelect] = try await client
            .from("habit_progress")
            .select()
            .eq("occurrence_id", value: occurrenceId)
            .limit(1)
            .execute()
            .value

        if let existingProgress = existing.first {
            // Update existing
            let update = PublicSchema.HabitProgressUpdate(
                completed: completed,
                completedAt: completed ? formatISO8601(Date()) : nil,
                id: nil,
                isSkipped: nil,
                occurrenceId: nil,
                unit: nil,
                updatedAt: nil,
                value: Decimal(value)
            )

            try await client
                .from("habit_progress")
                .update(update)
                .eq("id", value: existingProgress.id)
                .execute()
        } else {
            // Insert new
            let insert = PublicSchema.HabitProgressInsert(
                completed: completed,
                completedAt: completed ? formatISO8601(Date()) : nil,
                id: nil,
                isSkipped: false,
                occurrenceId: occurrenceId,
                unit: .reps,
                updatedAt: nil,
                value: Decimal(value)
            )

            try await client
                .from("habit_progress")
                .insert(insert)
                .execute()
        }
    }

    func markSkipped(occurrenceId: UUID) async throws {
        // Check if progress exists
        let existing: [PublicSchema.HabitProgressSelect] = try await client
            .from("habit_progress")
            .select()
            .eq("occurrence_id", value: occurrenceId)
            .limit(1)
            .execute()
            .value

        if let existingProgress = existing.first {
            let update = PublicSchema.HabitProgressUpdate(
                completed: nil,
                completedAt: nil,
                id: nil,
                isSkipped: true,
                occurrenceId: nil,
                unit: nil,
                updatedAt: nil,
                value: nil
            )

            try await client
                .from("habit_progress")
                .update(update)
                .eq("id", value: existingProgress.id)
                .execute()
        } else {
            let insert = PublicSchema.HabitProgressInsert(
                completed: false,
                completedAt: nil,
                id: nil,
                isSkipped: true,
                occurrenceId: occurrenceId,
                unit: .reps,
                updatedAt: nil,
                value: 0
            )

            try await client
                .from("habit_progress")
                .insert(insert)
                .execute()
        }
    }

    func deleteOccurrence(id: UUID) async throws {
        // First delete associated progress
        try await client
            .from("habit_progress")
            .delete()
            .eq("occurrence_id", value: id)
            .execute()

        // Then delete occurrence
        try await client
            .from("habit_occurrences")
            .delete()
            .eq("id", value: id)
            .execute()
    }

    // MARK: - Private Helpers

    private static let iso8601Formatter = ISO8601DateFormatter()

    private func formatISO8601(_ date: Date) -> String {
        Self.iso8601Formatter.string(from: date)
    }
}
