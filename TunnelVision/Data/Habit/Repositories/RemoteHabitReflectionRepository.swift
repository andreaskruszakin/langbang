import Foundation
import Supabase

public final class RemoteHabitReflectionRepository: HabitReflectionRepositoryProtocol {
    // MARK: - Dependencies

    private let client: SupabaseClient

    // MARK: - Init

    public init(client: SupabaseClient) {
        self.client = client
    }

    // MARK: - HabitReflectionRepositoryProtocol

    public func fetchReflections(userId: UUID, habitId: UUID, limit: Int) async throws -> [HabitReflectionSummary] {
        let normalizedLimit = max(1, min(limit, 200))

        do {
            let rows: [HabitReflectionRow] = try await client
                .from("habit_reflections")
                .select("id, habit_id, user_id, question, headline, note, created_at, updated_at")
                .eq("user_id", value: userId.uuidString.lowercased())
                .eq("habit_id", value: habitId.uuidString.lowercased())
                .order("created_at", ascending: false)
                .limit(normalizedLimit)
                .execute()
                .value

            return rows.map { $0.toDomain(messageCount: 0) }
        } catch {
            throw error.asDomainError
        }
    }

    public func fetchReflectionDetail(userId: UUID, reflectionId: UUID) async throws -> HabitReflectionDetail {
        do {
            let row: HabitReflectionDetailRow = try await client
                .from("habit_reflections")
                .select("""
                    id,
                    habit_id,
                    user_id,
                    question,
                    headline,
                    note,
                    created_at,
                    updated_at,
                    habit_reflection_messages(
                        id,
                        reflection_id,
                        role,
                        body,
                        order_index,
                        created_at
                    )
                    """)
                .eq("user_id", value: userId.uuidString.lowercased())
                .eq("id", value: reflectionId.uuidString.lowercased())
                .single()
                .execute()
                .value

            return row.toDomain()
        } catch {
            throw error.asDomainError
        }
    }

    public func createReflection(_ request: HabitReflectionCreateRequest) async throws -> HabitReflectionSummary {
        do {
            return try await createReflectionAtomically(request)
        } catch {
            if shouldFallbackToLegacyCreate(error) {
                return try await createReflectionLegacy(request)
            }
            throw error.asDomainError
        }
    }

    public func deleteReflection(userId: UUID, reflectionId: UUID) async throws {
        do {
            _ = try await client
                .from("habit_reflections")
                .delete()
                .eq("user_id", value: userId.uuidString.lowercased())
                .eq("id", value: reflectionId.uuidString.lowercased())
                .execute()
        } catch {
            throw error.asDomainError
        }
    }

    // MARK: - Create Reflection

    private func createReflectionAtomically(_ request: HabitReflectionCreateRequest) async throws -> HabitReflectionSummary {
        let normalizedHeadline = request.headline.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalizedQuestion = request.question.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalizedNote = request.note.trimmingCharacters(in: .whitespacesAndNewlines)
        let sanitizedMessages = request.messages
            .map { HabitReflectionMessagePayload(role: $0.role, text: $0.text.trimmingCharacters(in: .whitespacesAndNewlines)) }
            .filter { !$0.text.isEmpty }

        let params = CreateReflectionParams(
            p_habit_id: request.habitId,
            p_user_id: request.userId,
            p_question: normalizedQuestion,
            p_headline: normalizedHeadline,
            p_note: normalizedNote,
            p_messages: sanitizedMessages.map {
                CreateReflectionMessageParam(role: $0.role.rawValue, text: $0.text)
            }
        )

        let response = try await client
            .rpc("create_habit_reflection_with_messages", params: params)
            .execute()

        if let rows = try? JSONDecoder().decode([CreateReflectionResponseRow].self, from: response.data),
           let row = rows.first {
            return row.toDomain()
        }

        if let row = try? JSONDecoder().decode(CreateReflectionResponseRow.self, from: response.data) {
            return row.toDomain()
        }

        throw DomainError.invalidPayload
    }

    private func createReflectionLegacy(_ request: HabitReflectionCreateRequest) async throws -> HabitReflectionSummary {
        let normalizedHeadline = request.headline.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalizedQuestion = request.question.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalizedNote = request.note.trimmingCharacters(in: .whitespacesAndNewlines)

        let insert = HabitReflectionInsert(
            habitId: request.habitId,
            userId: request.userId,
            question: normalizedQuestion,
            headline: normalizedHeadline,
            note: normalizedNote
        )

        do {
            let row: HabitReflectionRow = try await client
                .from("habit_reflections")
                .insert(insert)
                .select("id, habit_id, user_id, question, headline, note, created_at, updated_at")
                .single()
                .execute()
                .value

            let sanitizedMessages = request.messages
                .map { HabitReflectionMessagePayload(role: $0.role, text: $0.text.trimmingCharacters(in: .whitespacesAndNewlines)) }
                .filter { !$0.text.isEmpty }

            if !sanitizedMessages.isEmpty {
                let messageInserts = sanitizedMessages.enumerated().map { index, message in
                    HabitReflectionMessageInsert(
                        reflectionId: row.id,
                        role: message.role.rawValue,
                        body: message.text,
                        orderIndex: index
                    )
                }

                do {
                    _ = try await client
                        .from("habit_reflection_messages")
                        .insert(messageInserts)
                        .execute()
                } catch {
                    _ = try? await client
                        .from("habit_reflections")
                        .delete()
                        .eq("id", value: row.id.uuidString.lowercased())
                        .execute()
                    throw error
                }
            }

            return row.toDomain(messageCount: sanitizedMessages.count)
        } catch {
            throw error.asDomainError
        }
    }

    private func shouldFallbackToLegacyCreate(_ error: Error) -> Bool {
        let description = error.localizedDescription.lowercased()
        if description.contains("create_habit_reflection_with_messages") {
            return true
        }
        if description.contains("function") && description.contains("does not exist") {
            return true
        }
        return false
    }
}

// MARK: - DTOs

private struct HabitReflectionRow: Decodable {
    let id: UUID
    let habitId: UUID
    let userId: UUID
    let question: String
    let headline: String
    let note: String
    let createdAt: String
    let updatedAt: String

    enum CodingKeys: String, CodingKey {
        case id
        case habitId = "habit_id"
        case userId = "user_id"
        case question
        case headline
        case note
        case createdAt = "created_at"
        case updatedAt = "updated_at"
    }

    func toDomain(messageCount: Int) -> HabitReflectionSummary {
        HabitReflectionSummary(
            id: id,
            habitId: habitId,
            userId: userId,
            question: question,
            headline: headline,
            note: note,
            createdAt: createdAt.iso8601ToDateOrNow(),
            updatedAt: updatedAt.iso8601ToDateOrNow(),
            messageCount: messageCount
        )
    }
}

private struct HabitReflectionDetailRow: Decodable {
    let id: UUID
    let habitId: UUID
    let userId: UUID
    let question: String
    let headline: String
    let note: String
    let createdAt: String
    let updatedAt: String
    let messages: [HabitReflectionMessageRow]?

    enum CodingKeys: String, CodingKey {
        case id
        case habitId = "habit_id"
        case userId = "user_id"
        case question
        case headline
        case note
        case createdAt = "created_at"
        case updatedAt = "updated_at"
        case messages = "habit_reflection_messages"
    }

    func toDomain() -> HabitReflectionDetail {
        HabitReflectionDetail(
            id: id,
            habitId: habitId,
            userId: userId,
            question: question,
            headline: headline,
            note: note,
            createdAt: createdAt.iso8601ToDateOrNow(),
            updatedAt: updatedAt.iso8601ToDateOrNow(),
            messages: (messages ?? []).sorted { $0.orderIndex < $1.orderIndex }.map { $0.toDomain() }
        )
    }
}

private struct HabitReflectionMessageRow: Decodable {
    let id: UUID
    let reflectionId: UUID
    let role: String
    let body: String
    let orderIndex: Int
    let createdAt: String

    enum CodingKeys: String, CodingKey {
        case id
        case reflectionId = "reflection_id"
        case role
        case body
        case orderIndex = "order_index"
        case createdAt = "created_at"
    }

    func toDomain() -> HabitReflectionMessage {
        HabitReflectionMessage(
            id: id,
            reflectionId: reflectionId,
            role: HabitReflectionMessageRole(rawValue: role) ?? .user,
            text: body,
            orderIndex: orderIndex,
            createdAt: createdAt.iso8601ToDateOrNow()
        )
    }
}

private struct HabitReflectionInsert: Encodable {
    let habitId: UUID
    let userId: UUID
    let question: String
    let headline: String
    let note: String

    enum CodingKeys: String, CodingKey {
        case habitId = "habit_id"
        case userId = "user_id"
        case question
        case headline
        case note
    }
}

private struct CreateReflectionMessageParam: Encodable {
    let role: String
    let text: String
}

private struct CreateReflectionParams: Encodable {
    let p_habit_id: UUID
    let p_user_id: UUID
    let p_question: String
    let p_headline: String
    let p_note: String
    let p_messages: [CreateReflectionMessageParam]
}

private struct CreateReflectionResponseRow: Decodable {
    let id: UUID
    let habitId: UUID
    let userId: UUID
    let question: String
    let headline: String
    let note: String
    let createdAt: String
    let updatedAt: String
    let messageCount: Int

    enum CodingKeys: String, CodingKey {
        case id
        case habitId = "habit_id"
        case userId = "user_id"
        case question
        case headline
        case note
        case createdAt = "created_at"
        case updatedAt = "updated_at"
        case messageCount = "message_count"
    }

    func toDomain() -> HabitReflectionSummary {
        HabitReflectionSummary(
            id: id,
            habitId: habitId,
            userId: userId,
            question: question,
            headline: headline,
            note: note,
            createdAt: createdAt.iso8601ToDateOrNow(),
            updatedAt: updatedAt.iso8601ToDateOrNow(),
            messageCount: messageCount
        )
    }
}

private struct HabitReflectionMessageInsert: Encodable {
    let reflectionId: UUID
    let role: String
    let body: String
    let orderIndex: Int

    enum CodingKeys: String, CodingKey {
        case reflectionId = "reflection_id"
        case role
        case body
        case orderIndex = "order_index"
    }
}
