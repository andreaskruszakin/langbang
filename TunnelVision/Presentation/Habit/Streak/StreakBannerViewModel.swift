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
    private let analyticsService: AnalyticsServiceProtocol?
    
    // MARK: - Persistence
    
    private let lastShownKey = "streak_banner_last_shown_daykey"
    private let autoDismissDuration: Duration = .seconds(7)
    private static let milestoneThresholds: Set<Int> = [3, 7, 14, 30, 60, 90, 180, 365]
    
    // MARK: - Lifecycle
    
    private var dismissTask: Task<Void, Never>?
    private var recordAppOpenTask: Task<Void, Never>?
    
    init(
        loginStreakService: AuthLoginStreakServiceProtocol,
        authStore: AuthStoreProtocol,
        analyticsService: AnalyticsServiceProtocol? = nil
    ) {
        self.loginStreakService = loginStreakService
        self.authStore = authStore
        self.analyticsService = analyticsService
    }
    
    // MARK: - Public API
    
    func handleAppOpen() {
        guard authStore.isAuthenticated else { return }
        
        let todayKey = Date.now.toDayKey()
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
        
        recordAppOpenTask?.cancel()
        recordAppOpenTask = Task { [weak self, loginStreakService] in
            guard let self else { return }
            defer { self.recordAppOpenTask = nil }
            do {
                let newStreak = try await loginStreakService.recordAppOpen()
                guard !Task.isCancelled else { return }
                self.presentIfNeeded(
                    todayKey: todayKey,
                    newStreak: newStreak,
                    previousStreak: max(newStreak - 1, 0),
                    storageKey: storageKey
                )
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

    func cancelAutoDismiss() {
        dismissTask?.cancel()
        dismissTask = nil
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

        analyticsService?.logEvent(
            "login_streak_updated",
            parameters: [
                "previous_streak": previousStreakCount,
                "new_streak": streakCount
            ]
        )
        if newStreak > previousStreak,
           Self.milestoneThresholds.contains(newStreak) {
            analyticsService?.logEvent(
                "login_streak_milestone_reached",
                parameters: ["streak_count": newStreak]
            )
        }
        
        presentationID = UUID()
        withAnimation(.spring(response: 0.55, dampingFraction: 0.85)) {
            isPresented = true
        }
    }
    
    private func scheduleDismiss() {
        dismissTask?.cancel()
        let dismissDelay = autoDismissDuration
        dismissTask = Task { [weak self, dismissDelay] in
            try? await Task.sleep(for: dismissDelay)
            withAnimation(.spring(response: 0.55, dampingFraction: 0.85)) {
                self?.isPresented = false
            }
            self?.dismissTask = nil
        }
    }
}
