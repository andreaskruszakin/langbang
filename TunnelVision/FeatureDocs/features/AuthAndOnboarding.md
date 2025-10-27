# Feature: Auth & Onboarding

- Status: In Progress
- Owner: App Team
- Last Updated: 2025-10-24
- Platforms: iOS 18+

## 1. Goal / Purpose
- Seamless sign-in/sign-up (Apple + Email/Password), username selection, and initial profile/bootstrap.

## 2. Behavior Overview
- First launch → choose sign-in method.
- On success → ensure profile exists; collect basic info (name, username, avatar optional), optionally add friends and grant notifications.
- Persist session and auto-restore on app launch.

## 3. User Flow
1. `LoginOptionsView` → choose Apple or Email.
2. `SignInView` / email path, or Apple SSO → `AuthFlowContainerView` handles progression.
3. `NameInputView` → `UsernameInputView` → `AddFriendsView` → `NotificationPermissionView` → Home.
4. Forgot password handled via `ForgotPasswordView`.

## 4. Technical Notes (key files, dependencies, architecture)
- Views: `SignUp/*` folder (`LoginOptionsView`, `SignInView`, `ForgotPasswordView`, `NameInputView`, `UsernameInputView`, `AddFriendsView`, `NotificationPermissionView`, `AuthFlowContainerView`).
- Services: `Supabase/AuthService.swift`, `SupabaseManager.swift` (session management), `AutoProfileCreator.swift` (bootstrap).
- Models: `UserProfile`.
- Dependencies: Supabase Auth; deep linking for password reset TBD.
- Testing: unit tests around `AuthService` and preview flows for each screen.

## 5. Design Notes (HIG alignment)
- Dark-only UI, SF Symbols for actions, clear primary CTAs.
- Respect system auth prompts; avoid custom overlays.
- Accessibility: descriptive labels for inputs and buttons.

## 6. Open Questions / To-Do
- [ ] Apple Sign In scopes (name/email) handling & updates.
- [ ] Password reset deep-link route inside the app.
- [ ] Profile image capture flow (optional during onboarding).
