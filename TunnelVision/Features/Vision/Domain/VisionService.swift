import Foundation

struct VisionProgress: Identifiable, Equatable {
    let id: UUID
    let title: String
    let emoji: String
    let progress: Double  // 0…1 for today
}

protocol VisionServiceProtocol {
//    func fetchUserVisions(_ userId: UUID) async throws -> [VisionProgress]
}

@MainActor
final class VisionService: VisionServiceProtocol {
    static let shared = VisionService()
    
    private let visionRepository: VisionRepositoryProtocol
    private let visionGroupsService: VisionGroupsService
    private let habitsCrudService: HabitsCrudService
    
    init(
        visionRepository: VisionRepositoryProtocol? = nil,
        visionGroupsService: VisionGroupsService? = nil,
        habitsCrudService: HabitsCrudService? = nil
    ) {
        let supabase = SupabaseManager.shared
        
        if let visionRepository {
            self.visionRepository = visionRepository
        } else {
            self.visionRepository = supabase.repositoryRegistry.visionRepository
        }
        
        if let visionGroupsService {
            self.visionGroupsService = visionGroupsService
        } else {
            self.visionGroupsService = supabase.visionGroupsService
        }
        
        if let habitsCrudService {
            self.habitsCrudService = habitsCrudService
        } else {
            self.habitsCrudService = supabase.habitsCrudService
        }
    }

//    func fetchUserVisions(_ userId: UUID) async throws -> [VisionProgress] {
//        // 1) Load all habits (visions) for the user via HabitService
//        let rows = try await SupabaseManager.shared.habitsService.listHabits()
//
//        // 2) Fetch today's posts by vision_id to compute completion (>=1 post → 1.0)
//        let cal = Calendar.current
//        let start = cal.startOfDay(for: Date())
//        let end = cal.date(byAdding: .day, value: 1, to: start) ?? Date()
//        let startISO = ISO8601DateFormatter().string(from: start)
//        let endISO = ISO8601DateFormatter().string(from: end)
//
//        let rows2 = try await self.visionRepository.fetchPostVisions(userId: userId, startAt: startISO, endAt: endISO)
//
//        var todaysVisionIds: Set<String> = []
//        for r in rows2 { todaysVisionIds.insert(r.vision_id.supabaseString) }
//
//        // 3) Map to VisionProgress
//        let items: [VisionProgress] = rows.map { r in
//            let id = r.id ?? UUID()
//            let has = todaysVisionIds.contains(id.supabaseString)
//            return VisionProgress(
//                id: id,
//                title: r.action,
//                emoji: r.emoji ?? "",
//                progress: has ? 1.0 : 0.0
//            )
//        }
//        return items
//    }
}

extension VisionService: VisionManaging {
    func upsertVision(userId: UUID, visionId: UUID?, name: String, emoji: String) async throws -> UUID {
        if let id = visionId {
            // Fetch current to keep createdAt (or use current date if not found/critical? Better to fetch)
            // But standard update requires full object.
            // Using a fetch-first approach ensures data integrity.
            let current = try await self.visionRepository.fetchVisionGroup(id: id)
            let updated = VisionGroup(id: id, userId: userId, name: name, emoji: emoji, createdAt: current.createdAt)
            _ = try await self.visionRepository.updateVisionGroup(updated)
            return id
        } else {
            let newId = UUID()
            let newGroup = VisionGroup(id: newId, userId: userId, name: name, emoji: emoji, createdAt: Date())
            _ = try await self.visionRepository.createVisionGroup(newGroup)
            return newId
        }
    }

    func deleteVision(id: UUID) async throws {
        // First, migrate all habits from the deleted vision to the default vision
        // This ensures no habits are left with orphaned vision_group_id
        let fallbackVision = try await visionGroupsService.ensureDefaultVisionGroup()
        if fallbackVision.id != id {
            let migratedCount = try await habitsCrudService.migrateHabitsToVision(
                from: id,
                to: fallbackVision.id
            )
            #if DEBUG
            print("🔄 [VisionService] Migrated \(migratedCount) habits to fallback vision before deletion")
            #endif
            
            // Notify that habits were updated so views can refresh
            if migratedCount > 0 {
                await MainActor.run {
                    NotificationCenter.default.post(name: .habitUpdated, object: nil)
                }
            }
        }
        
        // Now delete the vision
        try await self.visionRepository.deleteVisionGroup(id: id)
    }
}
