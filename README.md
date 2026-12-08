# TunnelVision

> **LangBang v0 lives here too.** A short-video feed for learning Japanese, built on this codebase. Open `LangBang.xcodeproj`; the guide is in [Docs/langbang/README.md](Docs/langbang/README.md).

A habit tracker for iPhone that also limits the apps that eat the day. You plan habits, do them
with a timer or a counter, keep a streak, and see friends on a leaderboard. When an app's time
runs out, a friend decides whether you get more. I was the designer on the app in a team of
three, before the product turned into a screen blocker.

<table>
  <tr>
    <td><img src="Docs/screenshots/first-run/firstrun-01-sentence.png" width="200" alt="First run: one habit written as a sentence"></td>
    <td><img src="Docs/screenshots/02-today.png" width="200" alt="Today with five habits"></td>
    <td><img src="Docs/screenshots/04-habit-detail.png" width="200" alt="A habit open with its timer and momentum"></td>
    <td><img src="Docs/screenshots/05-leaderboard.png" width="200" alt="Leaderboard with friends in orbit"></td>
  </tr>
</table>

This repo is the habit tracker as it stood in September 2026 (`dev` in
`Pukhaan/TunnelVision-Jailed`). The blocker it became lives in its own repo as TunnelBeacon,
https://github.com/andreaskruszakin/tunnel-vision-beacon. The two have separate bundle ids and
share one icon, so both sit on one home screen and the name tells them apart.

## What it does

- **Today.** The day's habits in the order they happen. A habit is one of three kinds: a
  counter ("8 cups of water"), a timer ("read for 20 minutes") or a time window ("no phone,
  21:00 to 22:00"). One tap logs progress or starts the timer.
- **Momentum and streaks.** Each habit has a momentum number that goes up one for every planned
  day you do it and down one for every day you miss. Days in a row count as a streak.
- **Visions.** A vision groups the habits that serve one goal, such as "Run a half marathon".
- **Cards.** Finishing habits fills a bar at the top of Today. A full bar opens a quote card.
- **Friends.** Add friends, see everyone on a weekly leaderboard, and share a habit with one of
  them.
- **Limits.** Daily time limits and schedules for apps, built on Apple's Screen Time. When the
  time runs out the app is blocked, and a friend can approve more.
- **Widgets and reminders.** Home screen widgets show the day, and a habit can remind you at
  the time you set.

<table>
  <tr>
    <td><img src="Docs/screenshots/02-today.png" width="180" alt="Today with seeded habits"></td>
    <td><img src="Docs/screenshots/03-progress-logged.png" width="180" alt="Today after logging a glass of water"></td>
    <td><img src="Docs/screenshots/04-habit-detail.png" width="180" alt="A habit open in its detail sheet"></td>
    <td><img src="Docs/screenshots/05-leaderboard.png" width="180" alt="Leaderboard"></td>
    <td><img src="Docs/screenshots/06-profile.png" width="180" alt="Profile"></td>
    <td><img src="Docs/screenshots/07-limits.png" width="180" alt="Limits"></td>
  </tr>
</table>

The seeded demo on an iPhone 17e simulator: Today, Today after a glass of water is logged, a
habit's detail, the leaderboard, the profile and the limits.

## Where it came from

TunnelVision ran from May 2025 to March 2026. Three of us worked on it: David Pukha, a
co-founder, who designed and engineered the app; a second founder who looked after the brand and
the marketing; and me, designing the app itself.

**The problem.** Most people drop a habit app before the habit forms. A habit takes a median of
66 days to form, and fewer than one in six people still open a health app after 30 days.
Tracking and reminders help someone repeat a thing. They do little to make it stick.

**What we tried first.** The team interviewed about 60 people from the running clubs it ran and
the sport and productivity crowd around them, and about 30 students. The first idea was a feed
of photo proofs: post a photo when you do the habit and see your friends' photos. Every new
person opened an empty feed, so it never started. The second was habits shared with friends.
Neither held, but sharing led to the idea that stayed.

**What set it apart.** A friend decides your screen time. The apps you lose time to are blocked
when their limit runs out, and the block screen has one way out: ask a friend. The friend sees
the request beside the habits you did that day and answers with that in view. Knowing a friend
would see the day kept people at it more than the reward cards or the AI replies did. Two
smaller choices go the same way: a missed day lowers momentum a little and wipes nothing, and
the reflection after a habit is answered on the phone, by Apple's own model.

**What it reached.**

| | |
| --- | --- |
| Downloads at first launch | over 300 |
| Of those, paid | 3% |
| Instagram impressions | 17 million |
| Dutch App Store, Productivity | number 5 |

**How it ended.** The team's direction and ambitions changed, and work on the app stopped in
March 2026. The running club around it carried on and passed 1,200 members.

The numbers, the research and the dates come from David's case study,
https://pukha.world/work/tunnelvision.

## The first run

The onboarding that shipped asked eight questions and for an account before a person had made
anything. The first run here is one sentence: "I will 📚 read for 20 minutes 🍽️ after dinner
🔁 every day". Each part opens a short list, or you type your own. One more screen offers a
reminder at that time, and that is the only moment the app asks for notifications. Two taps
reach Today with the habit on it and no account. Today then carries a quiet "Save your habits"
row that opens the sign-up.

<table>
  <tr>
    <td><img src="Docs/screenshots/first-run/firstrun-01-sentence.png" width="180" alt="The sentence, with each part tappable"></td>
    <td><img src="Docs/screenshots/first-run/firstrun-02-when-picker.png" width="180" alt="Choosing when the habit happens"></td>
    <td><img src="Docs/screenshots/first-run/firstrun-04-reminder.png" width="180" alt="The reminder step"></td>
    <td><img src="Docs/screenshots/first-run/firstrun-05-today.png" width="180" alt="Today with the new habit"></td>
    <td><img src="Docs/screenshots/first-run/firstrun-07-save-habits.png" width="180" alt="The sign-up, opened from Save your habits"></td>
    <td><img src="Docs/screenshots/first-run/firstrun-11-large-text-sentence.png" width="180" alt="The sentence at the largest text size"></td>
  </tr>
</table>

It was picked on 07-12-2026 from three that were built and compared. The other two, a wall of
habits to pick from and two questions that made a plan, are in the history at commit `1422407`,
and all three are recorded in `exports/`. The old onboarding is still what a plain
`-demoOnboarding` launch shows.

## How it is built

SwiftUI on iOS 18.4 and up, in Swift 5, about 730 Swift files.

- **Layers.** `Domain` holds models and rules with no SwiftUI in them. `Data` holds the
  repositories and system services that implement Domain's protocols. `Presentation` holds a
  folder per feature with views and `@Observable` view models; views only lay out, and never
  call a repository. `App/CompositionRoot/AppContainer` wires every dependency in one place.
- **Storage.** Supabase is the backend: Postgres tables, auth and eight edge functions for
  pushes, the RevenueCat webhook and account deletion. Each repository pairs a local store
  with the remote one, so the app reads from the phone first and syncs after.
- **Blocking.** Four extensions carry the limits: `TunnelVisionMonitor` watches schedules and
  thresholds, `TunnelVisionShield` draws the block screen, `TunnelVisionShieldAction` answers
  its buttons, and `TunnelVisionNotificationService` applies a friend's approval when the push
  arrives.
- **Ask a friend.** Apple's block screen cannot open the app behind it. So the Ask a friend
  button schedules a local notification one second later, and tapping that opens the request.
  The approval comes back as a push, and the notification extension unlocks the app before the
  banner shows. When the granted minutes run out, the block returns.
- **A model that knows your habits.** Reflections, insights and habit ideas run on Apple's
  on-device model (Foundation Models, iOS 26), with a fixed reply where the phone has none. For
  habit ideas the model gets a tool, `UserHabitContextTool`, that reads the person's current
  habits, which is why a suggestion fits what they already do. The simulator has no model, so
  these stay off in the demo.
- **Money and motion.** RevenueCat sells the subscription. Rive plays the character animations,
  and system springs (`.snappy`, `.smooth`) move the interface.
- **Demo mode.** A debug launch argument swaps the backend for an in-memory one and refuses
  every network request on the device, which is how the app runs here with no account. The
  tests use the same switch, so none of them reach the production backend.

`agents.md` and `Docs/Architecture.md` have the rules in full.

## Show it to someone

```bash
scripts/showcase.sh first-run   # the first run, from its first screen
scripts/showcase.sh demo        # the seeded app, signed in
```

The script builds, boots the iPhone 17e simulator if it has to, installs and launches with the
right arguments. `SHOWCASE_DEVICE="iPhone 17 Pro"` picks another simulator. In Xcode, the
schemes `TunnelVision First Run` and `TunnelVision Demo` do the same: pick one and press Run.

Notifications land in the simulator's own centre, not on a phone.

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
| `-demoOnboarding -firstRun` | The first run: one habit as a sentence, then Today |
| `-demoOnboarding` | The old onboarding with nobody signed in, network still cut |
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

`TunnelVisionWalkthrough` runs seven UI tests in demo mode. `DemoWalkthroughTests` keeps a
screenshot of every screen: the seeded app (Today, logging progress, a habit's detail,
Leaderboard, Profile, Limits) and the old onboarding from the first screen to sign-up.
`FirstRunUITests` walks the first run to Today three ways: with the reminder, without it and on
to the sign-up, and at the largest text size. Its screens are saved as `firstrun-<nn>-<slug>`.
`PerformanceTests` measures launch time over five launches, and the CPU and wall-clock time of a
fixed script on Today (ten seconds idle, then four scrolls). Run those alone with
`-only-testing:TunnelVisionUITests/PerformanceTests` to compare a change against `main`.

The unit tests, 122 of them in `TunnelVisionTests`, run with the `TunnelVision` scheme:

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
