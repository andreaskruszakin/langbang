# Auth Onboarding Stages

This folder is organized by the current auth onboarding flow order.

1. `01_Username` -> `AuthUsernameInputView.swift`
2. `02_Goals` -> `AuthOnboardingGoalsView.swift`
3. `03_StarterPlan` -> `AuthStarterPlanView.swift`
4. `04_OfferPitch` -> `AuthOneTimeOfferPitchView.swift`
5. `05_Paywall` -> `AuthOneTimeOfferPaywallView.swift` (active), `AuthPaywallView.swift` (legacy)
6. `06_Notifications` -> `AuthNotificationView.swift`
7. `07_Streak` -> `AuthStreakStartView.swift`

Optional/off-main-flow (kept for later sheet usage in Home):
- `08_Widget` -> `AuthWidgetSetupView.swift`
- `09_Friends` -> `AuthFriendInviteView.swift`, `AuthAddFriendsView.swift`

Source of truth for ordering:
`/Users/davidpukha/Developer/TunnelVision/TunnelVision/Presentation/Auth/State/AuthOnboardingStep.swift`
