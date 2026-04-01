import Foundation
import CoreData

final class LocalProfileRepository: @unchecked Sendable {
    private let store: OfflineStore
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    init(store: OfflineStore) {
        self.store = store
        encoder.dateEncodingStrategy = .iso8601
        decoder.dateDecodingStrategy = .iso8601
    }

    func fetchProfile(id: UUID) async -> AppUser? {
        let context = store.newBackgroundContext()
        return await context.perform {
            let request = NSFetchRequest<ProfileLocal>(entityName: "ProfileLocal")
            request.fetchLimit = 1
            request.predicate = NSPredicate(format: "id == %@", id as CVarArg)
            guard let row = try? context.fetch(request).first else { return nil }
            return self.decodeProfile(from: row)
        }
    }

    func upsertProfile(_ profile: AppUser) async {
        let context = store.newBackgroundContext()
        await context.perform {
            let request = NSFetchRequest<ProfileLocal>(entityName: "ProfileLocal")
            request.fetchLimit = 1
            request.predicate = NSPredicate(format: "id == %@", profile.id as CVarArg)
            let row = (try? context.fetch(request).first) ?? ProfileLocal(context: context)
            
            row.id = profile.id
            row.username = profile.username
            row.displayName = profile.displayName
            row.email = profile.email
            row.profileImageUrl = profile.profileImageUrl
            row.isPremium = profile.isPremium
            row.updatedAt = profile.updatedAt
            row.payloadJSON = try? self.encoder.encode(profile)
            
            self.store.save(context, source: #function)
        }
    }

    private func decodeProfile(from row: ProfileLocal) -> AppUser? {
        if let data = row.payloadJSON, let profile = try? decoder.decode(AppUser.self, from: data) {
            return profile
        }
        return nil
    }
}
