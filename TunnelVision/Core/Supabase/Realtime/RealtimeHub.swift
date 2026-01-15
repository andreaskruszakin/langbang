import Foundation
import Realtime

/// Aggregates shared realtime infrastructure (diagnostics + registry).
@MainActor
final class RealtimeHub {
    let diagnostics: RealtimeDiagnostics
    let client: RealtimeClientV2
    let registry: RealtimeRegistry

    init(client: RealtimeClientV2, diagnostics: RealtimeDiagnostics? = nil) {
        if let diagnostics {
            self.diagnostics = diagnostics
        } else {
            self.diagnostics = .shared
        }
        self.client = client
        self.registry = RealtimeRegistry(client: client, diagnostics: self.diagnostics)
    }
}

