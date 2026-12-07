# TunnelVision Habits

The habit tracker version of TunnelVision for iPhone: daily habits with timers, goals and
schedules, visions that group them, streaks, friends, a leaderboard and app limits. SwiftUI,
iOS 18.4 and up, with a Supabase backend and RevenueCat for the subscription.

This repo is the habit tracker as it stood in September 2026 (`dev` in
`Pukhaan/TunnelVision-Jailed`), before the product turned into a screen blocker. The blocker
lives in its own repo, https://github.com/andreaskruszakin/tunnel-vision-beacon. The two share a
bundle id, so installing one on a device replaces the other.

## Run it without an account

Demo mode starts the app signed in as a local user with five habits, three visions and three
weeks of history. Nothing reaches the network: every request to Supabase is refused on the
device and RevenueCat is never started. Habits live in memory, so completing, logging, creating
and deleting them all work, and the next launch starts from the same seed.

```bash
xcodebuild -project TunnelVision.xcodeproj -scheme TunnelVision \
  -destination 'platform=iOS Simulator,name=iPhone 17' -derivedDataPath .derived \
  CODE_SIGNING_ALLOWED=NO build

xcrun simctl install booted .derived/Build/Products/Debug-iphonesimulator/TunnelVision.app
xcrun simctl launch booted com.davidpukha.TunnelVision -demo
```

| Launch argument | What you get |
|---|---|
| `-demo` | Signed in, seeded habits and history |
| `-demoOnboarding` | First run with nobody signed in, network still cut |
| none | The real app against the production backend |

In Xcode, add the argument under Product, Scheme, Edit Scheme, Run, Arguments. Demo mode exists
in debug builds only. Use a simulator or a spare install: it sets the same "onboarding done"
flags a real session does.

The seed is `TunnelVision/App/Demo/DemoSeed.swift`. History is counted back from today at
launch with a fixed pattern, so the demo never goes stale and two launches on one day look the
same. `DemoMode.swift` in the same folder explains what gets swapped and why.

What demo mode leaves out: friends, reflections, health links and reward cards still belong to
the backend, so those screens show their empty or offline state. App limits are empty because
Screen Time does nothing in a simulator.

## Tests

```bash
xcodebuild test -project TunnelVision.xcodeproj -scheme TunnelVisionWalkthrough \
  -destination 'platform=iOS Simulator,name=iPhone 17' -derivedDataPath .derived \
  CODE_SIGNING_ALLOWED=NO
```

`TunnelVisionWalkthrough` runs two UI tests in demo mode and keeps a screenshot of every screen:
the seeded app (Today, logging progress, a habit's detail, Leaderboard, Profile, Limits) and the
onboarding from the first screen to sign-up.

The unit test target, `TunnelVisionTests`, does not compile. It has 47 errors in six files:
stubs that fell behind `HabitRepositoryProtocol` and `LimitsRepositoryProtocol`, and tests for
types that were deleted (`HabitFeedRow`, `CommentsViewModel`, the etag service). `xcodebuild test
-scheme TunnelVision` fails until those are repaired or removed. That is the next piece of work.

## Before pointing it at the real backend

`TunnelVision/Resources/Info.plist` holds the production Supabase URL and anon key and the
RevenueCat key of the original project. A plain launch signs up real accounts there. Give this
repo its own Supabase project and keys before anyone uses it for more than the demo. The schema
dump in `supabase/schema.sql` is from February 2026 and the migrations after it are incomplete
(the limits tables from April are missing), so a fresh project needs the schema exported from the
live one.

## Where things are

- `agents.md` and `Docs/Architecture.md`: the architecture rules. Read these before changing code.
- `TunnelVision/App/CompositionRoot`: `AppContainer` wires every dependency.
- `TunnelVision/App/Demo`: demo mode.
- `TunnelVision/Domain`, `Data`, `Presentation`: rules, storage and screens, per feature.
- `supabase/`: schema dump, migrations and edge functions.
- `Docs/CHANGELOG.md`: what changed in this repo, newest first.

`upstream` is `Pukhaan/TunnelVision-Jailed`. `legacy/february` is that repo's `main`, the
February 2026 release.
