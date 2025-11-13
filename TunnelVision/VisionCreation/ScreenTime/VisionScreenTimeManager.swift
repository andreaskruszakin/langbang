import Foundation
import FamilyControls
import ManagedSettings

enum VisionBlockItemType: String, Codable {
    case app
    case domain
}

struct VisionBlockPayload: Codable, Equatable {
    let visionGroupId: UUID
    let itemType: VisionBlockItemType
    let identifiers: [String]
}

/// Concrete implementation that bridges Screen Time selections to Supabase payloads.
final class VisionScreenTimeManager: VisionScreenTimeManaging {
    private let store: ManagedSettingsStore

    init(store: ManagedSettingsStore = ManagedSettingsStore()) {
        self.store = store
    }

    func refreshShielding(for selection: FamilyActivitySelection) async throws {
        store.shield.applications = selection.applicationTokens
        store.shield.applicationCategories = .specific(selection.categoryTokens)
        store.shield.webDomains = selection.webDomainTokens
    }

    func blocks(for visionId: UUID, selection: FamilyActivitySelection) -> [VisionBlockPayload] {
        var result: [VisionBlockPayload] = []

        let appIds = (selection.applicationTokens.map(encodeToken) + selection.categoryTokens.map(encodeToken)).compactMap { $0 }
        if !appIds.isEmpty {
            result.append(VisionBlockPayload(visionGroupId: visionId, itemType: .app, identifiers: appIds))
        }

        let domainIds = selection.webDomainTokens.compactMap(encodeToken)
        if !domainIds.isEmpty {
            result.append(VisionBlockPayload(visionGroupId: visionId, itemType: .domain, identifiers: domainIds))
        }

        return result
    }

    func selection(from blocks: [VisionBlockPayload]) -> FamilyActivitySelection {
        var selection = FamilyActivitySelection()

        for block in blocks {
            switch block.itemType {
            case .app:
                for raw in block.identifiers {
                    if let app = decodeApplicationToken(from: raw) {
                        selection.applicationTokens.insert(app)
                    } else if let category = decodeCategoryToken(from: raw) {
                        selection.categoryTokens.insert(category)
                    } else {
                        #if DEBUG
                        print("⚠️ [VisionScreenTimeManager] Unrecognized app/category payload = \(raw)")
                        #endif
                    }
                }
            case .domain:
                for raw in block.identifiers {
                    if let domain = decodeWebDomainToken(from: raw) {
                        selection.webDomainTokens.insert(domain)
                    } else {
                        #if DEBUG
                        print("⚠️ [VisionScreenTimeManager] Unrecognized domain payload = \(raw)")
                        #endif
                    }
                }
            }
        }

        return selection
    }

    private func encodeToken<T: Codable>(_ token: T) -> String? {
        guard let data = try? JSONEncoder().encode(token) else { return nil }
        return data.base64EncodedString()
    }

    private func decodeApplicationToken(from string: String) -> ApplicationToken? {
        guard let data = Data(base64Encoded: string) else { return nil }
        return try? JSONDecoder().decode(ApplicationToken.self, from: data)
    }

    private func decodeCategoryToken(from string: String) -> ManagedSettings.ActivityCategoryToken? {
        guard let data = Data(base64Encoded: string) else { return nil }
        return try? JSONDecoder().decode(ManagedSettings.ActivityCategoryToken.self, from: data)
    }

    private func decodeWebDomainToken(from string: String) -> WebDomainToken? {
        guard let data = Data(base64Encoded: string) else { return nil }
        return try? JSONDecoder().decode(WebDomainToken.self, from: data)
    }
}

