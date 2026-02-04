import Foundation
import Observation
import SwiftUI

/// ViewModel for the app-open streak banner.
@MainActor
@Observable
final class StreakBannerViewModel {
    // MARK: - State
    
    var isPresented = false
    var title = "STREAK GROWING"
    var subtitle = "Another day of winning!"
    var streakCount: Int = 0
    var previousStreakCount: Int = 0
    var progressSlots: Int = 5
    var progressPastCount: Int = 0
    var presentationID = UUID()
    
    // MARK: - Dependencies
    
    private let loginStreakService: AuthLoginStreakServiceProtocol
    private let authStore: AuthStoreProtocol
    
    // MARK: - Persistence
    
    private let lastShownKey = "streak_banner_last_shown_daykey"
    
    // MARK: - Lifecycle
    
    private var dismissTask: Task<Void, Never>?
    
    init(
        loginStreakService: AuthLoginStreakServiceProtocol,
        authStore: AuthStoreProtocol
    ) {
        self.loginStreakService = loginStreakService
        self.authStore = authStore
    }
    
    // MARK: - Public API
    
    func handleAppOpen() {
        guard authStore.isAuthenticated else { return }
        
        let todayKey = Date().toDayKey()
        let userKeySuffix = authStore.session?.userId.uuidString ?? "anonymous"
        let storageKey = "\(lastShownKey).\(userKeySuffix)"
        if UserDefaults.standard.string(forKey: storageKey) == todayKey {
            return
        }
        
        if authStore.userProfile?.stats.lastLoginDate == todayKey {
            let currentStreak = authStore.userProfile?.stats.loginStreak ?? 0
            presentIfNeeded(
                todayKey: todayKey,
                newStreak: currentStreak,
                previousStreak: max(currentStreak - 1, 0),
                storageKey: storageKey
            )
            return
        }
        
        Task.detached { [loginStreakService] in
            do {
                let newStreak = try await loginStreakService.recordAppOpen()
                await MainActor.run {
                    self.presentIfNeeded(
                        todayKey: todayKey,
                        newStreak: newStreak,
                        previousStreak: max(newStreak - 1, 0),
                        storageKey: storageKey
                    )
                }
            } catch {
                #if DEBUG
                print("⚠️ [StreakBanner] Failed to record app open: \(error)")
                #endif
            }
        }
    }
    
    func dismiss() {
        dismissTask?.cancel()
        dismissTask = nil
        withAnimation(.spring(response: 0.55, dampingFraction: 0.85)) {
            isPresented = false
        }
    }

    func startAutoDismiss() {
        guard isPresented else { return }
        scheduleDismiss()
    }
    
    // MARK: - Private
    
    private func presentIfNeeded(
        todayKey: String,
        newStreak: Int,
        previousStreak: Int,
        storageKey: String
    ) {
        guard newStreak > 0 else { return }
        UserDefaults.standard.set(todayKey, forKey: storageKey)
        
        let maxPastCount = 2
        let pastCount = min(max(newStreak - 1, 0), maxPastCount)
        
        previousStreakCount = max(previousStreak, 0)
        streakCount = newStreak
        progressSlots = 5
        progressPastCount = pastCount
        
        presentationID = UUID()
        withAnimation(.spring(response: 0.55, dampingFraction: 0.85)) {
            isPresented = true
        }
    }
    
    private func scheduleDismiss() {
        dismissTask?.cancel()
        dismissTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 5_500_000_000)
            await MainActor.run {
                withAnimation(.spring(response: 0.55, dampingFraction: 0.85)) {
                    self?.isPresented = false
                }
            }
        }
    }
}
