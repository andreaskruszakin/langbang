# Changelog

## 07-12-2026

Split from `Pukhaan/TunnelVision-Jailed` as the habit tracker's own repo, from its `dev` branch.

- **Builds on Xcode 27.2 again.** RevenueCat 5.59.0 no longer compiles with the current Swift
  (`init(stringRepresentation:)` is declared twice). The package rule in `project.pbxproj` now
  starts at 5.107.0.
- **Demo mode.** `-demo` signs in a local user with seeded habits and cuts the network;
  `-demoOnboarding` does the same with nobody signed in. New in `TunnelVision/App/Demo`:
  `DemoMode`, `DemoSeed`, `DemoHabitBackend` and the small stand-ins for auth, subscription,
  leaderboard and limits. Touched to let it in: `SupabaseClientProvider.init(session:)`,
  `RepositoryRegistry.habitRemote`, `TunnelVisionApp.init`, `AppSetup.bootstrap`. Solves: the app
  could not be opened past sign-up without an account on someone else's production backend.
- **Onboarding no longer dead-ends on Screen Time.** `ScreenTimePermissionView` showed an alert
  with Open Settings and Cancel when access was refused, and no way forward, so a person who said
  no never reached sign-up. The alert now offers "Continue without blocking".
- **Onboarding copy.** "Tunnelvision help you with this" reads "helps" in
  `RoutineSatisfactionInsightView`.
- **UI walkthrough tests.** `DemoWalkthroughTests` replaces Xcode's template in
  `TunnelVisionUITests`, run by the new `TunnelVisionWalkthrough` scheme.
- **208 compiler output files** (`.o`, `.d`, `.dia`, `.swiftdeps`) that were committed inside
  `TunnelVision.xcodeproj` are untracked and ignored.
- Known and not fixed: `TunnelVisionTests` does not compile. See the README.
