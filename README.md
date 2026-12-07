# TunnelVision

The habit tracker version of TunnelVision for iPhone: daily habits with timers, goals and
schedules, visions that group them, streaks, friends, a leaderboard and app limits. SwiftUI,
iOS 18.4 and up, with a Supabase backend and RevenueCat for the subscription.

This repo is the habit tracker as it stood in September 2026 (`dev` in
`Pukhaan/TunnelVision-Jailed`), before the product turned into a screen blocker. The blocker
lives in its own repo, https://github.com/andreaskruszakin/tunnel-vision-beacon, as TunnelBeacon.
It has its own bundle id, so both apps sit on one home screen. This one is named TunnelVision there.

## Show it to someone

Three new first runs sit beside the current one. Each ends on Today with real habits made, and
none asks for an account before that.

```bash
scripts/showcase.sh B      # first run B on the iPhone 17e simulator
scripts/showcase.sh demo   # the seeded app, signed in
```

The script builds, boots the simulator if it has to, installs and launches with the right
arguments. `SHOWCASE_DEVICE="iPhone 17 Pro"` picks another simulator. In Xcode, the schemes
`TunnelVision Demo` and `TunnelVision First Run A`, `B` and `C` do the same.

- **A, pick from the wall.** Tap the habits you want from a slowly drifting wall, then say
  morning, afternoon or evening for each. Three picks reach Today in five taps.
- **B, one habit as a sentence.** "I will 📚 read for 20 minutes 🍽️ after dinner 🔁 every day",
  each part tappable. Then a reminder, which asks for notifications. Two taps to Today.
  This is the one we picked.
- **C, two questions.** Up to three areas (sleep, focus, less phone and so on), then when the
  day is quietest. You get a plan to switch off or edit, then "Start this plan". Four taps.

A debug build shows an A, B, C switch at the top of the first screen. Today then shows a quiet
"Save your habits" row that opens the sign-up.

A simulator can't grant Screen Time, so C's app limit always shows its "not allowed" note, and
notifications land in the simulator's own centre, not on a phone.

![First run A](Docs/screenshots/first-run/habits-A.png)
![First run B](Docs/screenshots/first-run/habits-B.png)
![First run C](Docs/screenshots/first-run/habits-C.png)

## What it looks like

Demo mode on an iPhone 17e simulator, from the walkthrough test.

<table>
  <tr>
    <td><img src="Docs/screenshots/01-welcome.png" width="180" alt="Welcome screen"></td>
    <td><img src="Docs/screenshots/02-today.png" width="180" alt="Today with seeded habits"></td>
    <td><img src="Docs/screenshots/03-progress-logged.png" width="180" alt="Today after logging a glass of water"></td>
    <td><img src="Docs/screenshots/04-habit-detail.png" width="180" alt="A habit open in its detail sheet"></td>
    <td><img src="Docs/screenshots/05-leaderboard.png" width="180" alt="Leaderboard"></td>
    <td><img src="Docs/screenshots/06-profile.png" width="180" alt="Profile"></td>
    <td><img src="Docs/screenshots/07-limits.png" width="180" alt="Limits"></td>
  </tr>
</table>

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

`TunnelVisionWalkthrough` runs nine UI tests in demo mode. `DemoWalkthroughTests` keeps a
screenshot of every screen: the seeded app (Today, logging progress, a habit's detail,
Leaderboard, Profile, Limits) and the onboarding from the first screen to sign-up.
`PerformanceTests` measures launch time over five launches, and the CPU and wall-clock time of a
fixed script on Today (ten seconds idle, then four scrolls). Run those alone with
`-only-testing:TunnelVisionUITests/PerformanceTests` to compare a change against `main`.
`FirstRunVariantTests` walks each first run to Today, once more at the largest text size, and
saves its screens as `firstrun-<A|B|C>-<nn>-<slug>`.

The unit tests, 125 of them in `TunnelVisionTests`, run with the `TunnelVision` scheme:

```bash
xcodebuild test -project TunnelVision.xcodeproj -scheme TunnelVision \
  -destination 'platform=iOS Simulator,name=iPhone 17' -derivedDataPath .derived \
  -parallel-testing-enabled NO CODE_SIGNING_ALLOWED=NO
```

The test host starts in demo mode with nobody signed in, so unit tests never reach the backend.
Test doubles for `HabitRepositoryProtocol` get every method they don't write from
`HabitRepositoryTestDefaults.swift`, so a protocol change breaks only the mocks that use it.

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
