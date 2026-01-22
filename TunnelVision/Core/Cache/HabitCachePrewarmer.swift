import Foundation
import Combine
import UIKit

/// Pre-warms habit cache after login to enable instant cold-start loading.
/// Listens for `userSessionStarted` notification and fetches today's habits in background.
@MainActor
final class HabitCachePrewarmer {
    static let shared = HabitCachePrewarmer()
    
    private var cancellables = Set<AnyCancellable>()
    private var hasPrewarmed = false
    private var dependencies: AppDependencies?
    
    private init() {
        setupListener()
    }
    
    private func setupListener() {
        NotificationCenter.default.publisher(for: .userSessionStarted)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] notification in
                guard let self, let userId = notification.object as? UUID else { return }
                Task { @MainActor in
                    await self.prewarmCache(userId: userId)
                }
            }
            .store(in: &cancellables)
        
        // Also prewarm when app becomes active (in case we missed the session notification)
        NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                guard let self else { return }
                Task { @MainActor in
                    await self.prewarmIfNeeded()
                }
            }
            .store(in: &cancellables)
    }
    
    /// Pre-warms cache for a specific user after login
    private func prewarmCache(userId: UUID) async {
        guard !hasPrewarmed else { return }
        guard let dependencies else { return }
        hasPrewarmed = true
        
        #if DEBUG
        print("🔥 [CachePrewarmer] Starting cache prewarm for user \(userId)")
        let start = CFAbsoluteTimeGetCurrent()
        #endif
        
        do {
            let services = HabitServices.live(deps: dependencies)
            
            // Pre-fetch today's habits
            _ = try await services.queryService.loadDayWithProgress(date: Date())
            
            #if DEBUG
            let elapsed = CFAbsoluteTimeGetCurrent() - start
            print("✅ [CachePrewarmer] Cache prewarm complete in \(String(format: "%.2f", elapsed * 1000))ms")
            #endif
        } catch {
            #if DEBUG
            print("⚠️ [CachePrewarmer] Cache prewarm failed: \(error.localizedDescription)")
            #endif
        }
    }
    
    /// Checks if we should prewarm (e.g., app became active with existing session)
    private func prewarmIfNeeded() async {
        guard !hasPrewarmed else { return }
        
        // Check if we have a cached user ID
        guard let userId = AuthSessionManager.lastAuthenticatedUserId() else { return }
        
        #if DEBUG
        print("🔄 [CachePrewarmer] App active with existing session, prewarming...")
        #endif
        
        await prewarmCache(userId: userId)
    }
    
    /// Resets prewarm state (call on logout)
    func reset() {
        hasPrewarmed = false
    }
}

// MARK: - Initialization

extension HabitCachePrewarmer {
    /// Call this early in app lifecycle to start listening
    static func initialize() {
        _ = shared
    }

    static func initialize(dependencies: AppDependencies) {
        shared.dependencies = dependencies
        _ = shared
    }
}
