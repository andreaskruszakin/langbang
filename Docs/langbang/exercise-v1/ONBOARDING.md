# LangBang onboarding v2: build plan

Written 09-12-2026 by the planning thread. It adds to `PLAN.md` in this folder; the rules there hold
here too.

## What Andreas asked for

On 09-12-2026, word for word: "redo the onboarding from the original repo of tunnel vision because
there was more stuff like user testimonials etc. Also it should be more on the nose the onboarding
like:"Ready to bang?" Or like "language learning with benefits""

The answer is drawn in `Docs/langbang/exercise-v1/onboarding.html`. Open it in a browser: thirteen
screens, two voices. Build the voice called "On the nose" on the paper ground at the page's default
sizes (headline 34, button 56, option corner 16) unless Andreas has sent a different config. The
page is the look the build has to match.

## The flow

A short splash (the ¡! mark, as today), then thirteen screens. The back button and progress bar show
on every screen but the first. Progress runs from 12% on Language to 100% on Ready, in equal steps.

| # | Screen | What it does | Taken from TunnelVision |
| --- | --- | --- | --- |
| 1 | Hello | Seven rows of word pills drift behind the headline, every seventh one red. One button. | `ScrollingHabitPillsView` |
| 2 | Language | One choice. Japanese is live, the rest say "Soon" and cannot be picked. | `SelectionStepView` |
| 3 | Level | One choice of four. | `SelectionStepView` |
| 4 | Check | The placement test from `PLAN.md`: six words, easiest first, stops at the first miss. | New |
| 5 | Why | Pick any. | `MultiSelectionStepView` |
| 6 | Good news | A small card settles behind a big one, then two reviews slide in. | `StackingResultsView`, the review card in `RoutineSatisfactionInsightView` |
| 7 | Topics | Pick one or two. Topics with no clips say "soon". | `MultiSelectionStepView` |
| 8 | Daily | One choice of three: 1, 3 or 6 rounds a day. | `SelectionStepView` |
| 9 | Building | Four lines roll past, a bar fills, and it moves on by itself after about 3.6 seconds. | `PersonalizationSetupView` |
| 10 | Result | Two curves draw themselves under a headline worked out from the Daily answer. | `CompoundGrowthView` |
| 11 | Reviews | A rating, a head count and two reviews. | `AuthPaywallSocialProofSection` |
| 12 | Reminder | A lock screen with the reminder on it, shown before the phone asks. | `AuthNotificationView` |
| 13 | Ready | The plan read back, and the first word as a face-down card. | New |

What goes: the Try it step, and the Plan step (Ready reads the plan back). What stays out: accounts,
the paywall, friends, app limits and the founders' note. Nothing in LangBang stands behind them.

"Taken from" means the idea and the motion. Write each one new in `LangBang/Presentation/Onboarding`
on `LBColor`, `LBFont` and `LBMotion`. Do not edit, move or import anything under `TunnelVision/`,
and bring none of its packages (no FluidGradient, no Rive).

## Copy

One file, `OnboardingCopy.swift`, holds every line, so a change of voice is one edit. The lines:

| Screen | Headline | Under it | Button and options |
| --- | --- | --- | --- |
| Hello | Language learning with benefits | Real people, real sentences, one new word at a time. No drills. No strings. | Let's bang |
| Language | Who do you want to get to know? | Japanese is ready now. The others are still getting dressed. | Continue |
| Level | How far have you two gone? | No judgement. We check in a second. | We just met / A few words in / We can hold a conversation / It's getting serious |
| Check | Prove it | Six words, easiest first. We stop at your first miss. | Skip, we just met |
| Why | What's it for? | Pick any. Your first clips follow. | A trip / Anime with no subtitles / Someone special / Work / The thrill of it |
| Good news | Small card: You're not bad at languages. Big card: Good news. Drills are boring. Here you only watch. | | Continue |
| Topics | What are you into? | Pick one or two. We won't tell. | Continue |
| Daily | How long can you last? | Short and every day beats long and once a week. | A quickie, 1 round, about 2 minutes / A proper session, 3 rounds, about 6 minutes / All night, 6 rounds, about 12 minutes |
| Building | Sizing you up, Picking your first word, Lining up your clips, Getting you in the mood | | |
| Result | {rounds} rounds a day is {rounds x 30} new words a month | Each one comes back in ten more clips, so it stays. | I can do that |
| Reviews | Everyone's doing it | | Continue |
| Reminder | Want us to text you? | One message a day, at the time you pick. Your phone asks first. | Text me at {time} / Not now |
| Ready | Ready to bang? | Your first word is face down. Flip it. | Bang |

- On Good news, a learner who picked "It's getting serious" gets a different small card: "You
  already know the hard part."
- With one round a day the Result headline reads "1 round a day is 30 new words a month".
- The reminder itself reads "{the learner's newest word} misses you. Got two minutes?", and before
  there is a word, "Your first word misses you. Got two minutes?"
- The curve's labels: "Words that stay", "30 days", "Meeting a word again in clips", "Cramming".
  Under it: "One new word a round, {rounds} rounds a day."

## Sample content, said plainly

LangBang has no users. The four reviews, the 4.9 rating and "12,000 people learning this week" are
written for this demo. They live in one file, `OnboardingSamples.swift`, and Sources gets one line
under the placeholder rule: "The reviews, the rating and the learner count in onboarding are made up
for this demo." They have to go before anything public. The curve is a sketch of the method with no
numbers on its axes; the headline number is arithmetic (one new word a round).

The reviews, as in the mock:

- Good news: "Finally stuck", Nov 3, mika_learns: "Three apps and two textbooks before this. Turns
  out I just needed to watch people talk about food." and "Dangerously watchable", Oct 21,
  tomdoesjapan: "Opened it for five minutes on the train. Missed my stop. Learned 塩むすび."
- Reviews: "The only app I open on purpose", Hana K.: "I have quit every language app I ever paid
  for. This one I just kept scrolling, and one day I understood a whole ramen review without looking
  anything up." and "My commute is in Japanese now", Sep 12, devon.w: "Ten clips, one new word, a
  little test. It never feels like studying."

## Behaviour the mock cannot show

- **Daily goal counts rounds.** `DailyGoal` becomes 1, 3 or 6 rounds a day, and everything that reads
  it (today's progress, the calendar, Settings, the reminder copy) counts finished rounds. One unit
  everywhere; do not keep clips beside it. A saved goal from before maps to the nearest of the three.
- **Hello.** The pills are real words from `words.json` with their first meaning. They drift at a
  slow, even speed, alternate rows in opposite directions. Under reduced motion they stand still.
- **Good news.** The small card lands first, then shrinks to 0.9 and fades to half as the big one
  lands. The reviews come in 80 ms apart on a spring (response 0.6, damping 0.82) from a small
  offset, a tilt and a blur of 8 that clears to 0. They rest tilted at -3 and 2 degrees. Under
  reduced motion everything fades in where it rests.
- **Building.** Each line holds for 900 ms and rolls up into the next, and the bar fills in step.
  Under reduced motion the lines cross-fade. The back button works here and goes to Daily.
- **Result.** The gray curve draws first, then the red one, each over 1.3 seconds with ease-out, and
  the dot lands at the end of the red one.
- **Reminder.** The banner springs onto the lock screen half a second after the screen arrives
  (response 0.5, damping 0.7). The main button asks for notification permission and schedules the
  reminder exactly as the app does today. "Not now" moves on and asks for nothing.
- **Ready.** Two red card backs with the ¡! mark, the top one tilted -6 degrees. "Bang" turns the top
  card over to the first word's small card, then the feed opens on that word's new-word card. Under
  reduced motion the card cross-fades.
- **Moving between screens.** Forward pushes in from the right and back from the left, with the
  heading and the options rising in 40 ms apart. Entrances ease out; exits are quicker than
  entrances. Transform and opacity only.
- **Haptics.** A selection tick on an option, a medium impact on the main button, success on a right
  answer in Check. All of it respects the existing haptics setting. No sound.
- **Layout.** Heading at the top, options under it, the main button pinned above the home indicator.
  When the options do not fit (the smallest iPhone, larger text) they scroll under the button, and
  the button stays put.

## Checks

- The onboarding UI test walks all thirteen screens, asserts each headline, takes the Skip path on
  Check once and the six-word path once, and ends on the first new-word card in the feed.
- Screenshots of all thirteen screens in the simulator, set beside the mock's sheet.
- Looked at in the simulator: the smallest iPhone the app supports, Dynamic Type one step up,
  reduced motion, a three-line headline, notification permission refused.
- The same build rule as `PLAN.md`: no Swift merges without a build on the Mac.
