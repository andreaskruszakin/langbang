# Feature: Auth & Onboarding

- Status: In Progress
- Owner: App Team
- Last Updated: 2026-01-28
- Platforms: iOS 18.4+

## 1. Goal / Purpose
- Seamless sign‑in/sign‑up (Apple + Email/Password).
- Collect profile basics (username) and onboarding preferences.
- Persist session and restore on launch.

## 2. Behavior Overview
- Login/signup screens lead into onboarding when profile is incomplete.
- Onboarding includes username, notifications, friend invite, vision selection, paywall, and streak start.
- Password reset is handled via a dedicated reset view.

## 3. User Flow
1. `AuthWelcomeView_` → `AuthSignupOptionsView` → `AuthLoginView`/`AuthSignInView`.
2. Auth success → `AuthFlowManager` checks profile status.
3. Onboarding states (as needed):
   - `AuthUsernameInputView`
   - `AuthNotificationView`
   - `AuthFriendInviteView` / `AuthAddFriendsView`
   - `AuthOnboardingGoalsView` (vision selection)
   - `AuthPaywallView`
   - `AuthStreakStartView`
4. Password reset: `AuthForgotPasswordView` → `AuthResetPasswordView`.

## 4. Technical Notes
- View models: `AuthViewModel`, `AuthFlowManager`, `AuthAddFriendsViewModel`.
- Core auth services: `AuthSessionManager`, `AuthStore`, `AppleSignInService`, `ProfileManager`.
- Flow state: `AuthState` drives onboarding steps.

## 5. Design Notes
- Dark‑mode first styling.
- Clear primary CTAs and accessibility labels.

## 6. Open Questions / To‑Do
- [ ] Finalize Screen Time permission step behavior.
- [ ] Deep‑link routing for password reset in‑app.
