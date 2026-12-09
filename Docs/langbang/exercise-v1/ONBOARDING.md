# LangBang onboarding v2: build plan

Written 09-12-2026 by the planning thread. It adds to `PLAN.md` in this folder; the rules there hold
here too.

## What Andreas asked for

On 09-12-2026, word for word: "redo the onboarding from the original repo of tunnel vision because
there was more stuff like user testimonials etc. Also it should be more on the nose the onboarding
like:"Ready to bang?" Or like "language learning with benefits""

The answer is drawn in `Docs/langbang/exercise-v1/onboarding.html`. Open it in a browser: fourteen
screens, two voices. Build the voice called "On the nose" on the paper ground at the page's default
sizes (headline 34, button 56, option corner 16) unless Andreas has sent a different config. The
page is the look the build has to match.

## The flow

A short splash (the ¡! mark, as today), then fourteen screens. The back button and progress bar show
on every screen but the first. Progress runs from 12% on Language to 100% on Ready, in equal steps.

| # | Screen | What it does | Taken from TunnelVision |
| --- | --- | --- | --- |
| 1 | Hello | Seven rows of word pills drift behind the headline, every seventh one red. One button. | `ScrollingHabitPillsView` |
| 2 | Language | One choice. Japanese is live, the rest say "Soon" and cannot be picked. | `SelectionStepView` |
| 3 | Level | One choice of four. | `SelectionStepView` |
| 4 | Check | The placement test from `PLAN.md`: six words, easiest first, stops at the first miss. | New |
| 5 | Why | Pick any. | `MultiSelectionStepView` |
| 6 | Good news | A small card settles behind a big one, then two reviews slide in. | `StackingResultsView`, the review card in `RoutineSatisfactionInsightView` |
| 7 | How it works | Three rows, each a small moving picture with two lines beside it: the card, the clip, the check. | New |
| 8 | Topics | Pick one or two. Topics with no clips say "soon". | `MultiSelectionStepView` |
| 9 | Daily | One choice of three: 1, 3 or 6 rounds a day. | `SelectionStepView` |
| 10 | Building | Four lines roll past, a bar fills, and it moves on by itself after about 3.6 seconds. | `PersonalizationSetupView` |
| 11 | Result | Two curves draw themselves under a headline worked out from the Daily answer. | `CompoundGrowthView` |
| 12 | Reviews | A rating, a head count and two reviews. | `AuthPaywallSocialProofSection` |
| 13 | Reminder | A lock screen with the reminder on it, shown before the phone asks. | `AuthNotificationView` |
| 14 | Ready | The plan read back, and the first word as a face-down card. | New |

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
| How it works | Here's how it goes down | Under the rows: That's one round. About two minutes. | Got it |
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

## How it works, the screen that explains the app

Added on 09-12-2026 after Andreas ran the first build on his phone: "also in onboarding, like
explanation of the UI a bit, like how does it work, what does it benefit the user. I think right now
this is not present at all and it's confusing me even more." The first version asked questions for
thirteen screens and never showed the loop.

It sits after Good news, which says why ("Here you only watch"), and before Daily, which asks for a
number of rounds, so a round is explained before it is counted. Three rows on one screen:

| Row | Title | Under it | The picture |
| --- | --- | --- | --- |
| 1 | Meet one new word | It lands on a card, and the card is yours to keep. | A small word card with its red frame drops in, tilted, and its first pip fills. |
| 2 | Watch it in action | Short clips you can follow, with your word in them. They repeat until you swipe on. | A subtitle word on black: reading, word, red bar, meaning. The word lights as if spoken. |
| 3 | Prove it stuck | Five quick checks. Get one right and that word moves up a level. | Four answer boxes; one tints green, then the second pip fills in red. |

The rows arrive one after another, 300 ms apart, and each picture plays once as its row lands, then
all three replay together every six seconds. Under reduced motion they stand in their end state. The
pictures are the app's own parts at small size (the small word card, the subtitle column, the pips),
so what the learner sees here is what they meet a minute later. No row tells the learner to tap
anything on this screen.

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

- The onboarding UI test walks all fourteen screens, asserts each headline, takes the Skip path on
  Check once and the six-word path once, and ends on the first new-word card in the feed.
- Screenshots of all fourteen screens in the simulator, set beside the mock's sheet.
- Looked at in the simulator: the smallest iPhone the app supports, Dynamic Type one step up,
  reduced motion, a three-line headline, notification permission refused.
- The same build rule as `PLAN.md`: no Swift merges without a build on the Mac.

## Craft pass: glass and the real Bang

Asked for by Andreas on 09-12-2026, word for word: "lets do on the nose version again highcraft using
the glass refractions on the icons and real icon of bang for the notifications etc", and then "I
meant dont redo these for now these are good". So the thirteen screens and the on the nose copy stay
exactly as drawn. This pass changes what they are made of. It is its own small PR, after the first
build of the study flow has merged.

The first build draws the mark as the text "¡!" in three places. That was a stand-in.

**The real Bang, everywhere the mark shows**

- The notification on the Reminder screen carries the real app icon, as the phone will show it: the
  oxblood ground with the two glossy bangs, cut to the app icon's corner. Add one image for it to
  the asset catalog, made from `Docs/langbang/icon/AppIcon-1024.png`.
- The LangBang line on Hello gets the same small icon in front of the name.
- The card backs on Ready are the icon's art: its ground and its two bangs, inside the thin inset
  frame, with one sheen pass when the screen arrives.
- No screen draws the mark in type any more. Delete the text mark and move every caller over.

**Glass that bends what is behind it**

- Hello: Bang himself, the glass bangs from the Talk screen (`TalkBang` and `TalkBang.metal`), about
  260 points tall, centred over the drifting word pills, so the words bend as they pass through
  him. This is the shader's refraction doing visible work for the first time, because here there is
  something behind the glass.
- Building: the same Bang, small, in his speaking pose, pulsing once with each line that rolls past.
- `TalkBang.metal` was tuned for black. On paper its glow adds light to a ground that is already
  light and disappears. Give the shader a light-ground path: outside the glass, tint the paper
  toward red where the glow was, and show the icon's full red inside (heat at 1). Make the bend
  strength and how much shows through two parameters with today's values as defaults (14 and 28%),
  so Talk looks exactly as it does now. Check Talk still matches `Docs/langbang/talk-bang/states.png`.
- Controls: the icon tiles on option rows and topic chips, the back button and the main button are
  glass through the existing `glassEffect` modifier (real Liquid Glass on iOS 26, the material
  fallback on iOS 18). A picked tile and the main button take the red tint. An unpicked tile stays
  clear. The Reminder banner is glass over the lock screen, as the system's own banners are.
- Reduced motion: Bang holds still and the pills stand still; the glass and its bend stay.
- One shader view per screen, drawn only while that screen is in front.

**How I read "glass refractions on the icons"**, since it could mean two things: Bang drawn as glass
that refracts, and the small icon tiles and controls in system glass. This pass does both. If it
meant redrawing the twenty feed icons as glass, that is a different piece of work and is not in here.

**Checks**

- A still of Hello where a word is visibly bent inside Bang, and one of the same frame under reduced
  motion.
- Stills of Reminder with the real icon, Ready with the icon-art card backs, and one option screen
  with a picked and an unpicked tile, on iOS 26 and on an iOS 18.4 simulator if one is installed.
- Talk before and after, side by side, unchanged.
- The build, `swift test` and the UI tests pass on the Mac before the merge.
