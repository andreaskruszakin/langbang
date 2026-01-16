import Foundation

/// Shared holder for the app's composition root.
/// Use this for non-SwiftUI entry points (e.g., app delegates).
@MainActor
final class AppDependencyContainer {
    static let shared = AppDependencyContainer()
    private var dependencies: AppDependencies?

    private init() {}

    func set(_ dependencies: AppDependencies) {
        self.dependencies = dependencies
    }

    func get() -> AppDependencies? {
        dependencies
    }
}
