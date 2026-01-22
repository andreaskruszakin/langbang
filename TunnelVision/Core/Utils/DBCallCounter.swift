import Foundation

/// Debug-only counter for repository query execution per operation.
enum DBCallCounter {
#if DEBUG
    final class Counter {
        var count: Int = 0
    }

    @TaskLocal private static var current: Counter?

    static func withCount<T>(label: String, operation: () async throws -> T) async rethrows -> (T, Int) {
        let counter = Counter()
        return try await $current.withValue(counter) {
            let result = try await operation()
            return (result, counter.count)
        }
    }

    static func increment() {
        current?.count += 1
    }
#else
    static func withCount<T>(label: String, operation: () async throws -> T) async rethrows -> (T, Int) {
        (try await operation(), 0)
    }

    static func increment() {}
#endif
}
