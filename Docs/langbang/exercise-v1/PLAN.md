# LangBang exercise v1: build plan

Written 09-12-2026 by the planning thread. This is a POC: it rebuilds the feed around the study
flow from Jannik's design exercise. Deadline: Sunday 13-12-2026 if possible, Wednesday 16-12-2026
at the latest. Everything here stays in this private repo and on the devbox.

## What Andreas picked

On 09-12-2026, word for word: "Let's do B, but with more dopamine like the cards they shown so it
feels like each words is Pokémon collectibale in some sorts. And let's go for the icons in D, I
like it." and "The top bar I would keep as we have just tweak slightly to include the exp part
there". He also asked for more clips and for the flow to follow the study video.

The pick is drawn as option F in `Docs/langbang/exercise-v1/proposals.html`. Open that file in a
browser: its seven steps (New word, Portrait clip, Landscape clip, Test, Round end, Your words,
Dictionary) are the look the build has to match. Tabs D and E hold the icon set and the subtitle
rules. Where this plan and the page disagree on a size or a colour, the page wins. Where they
disagree on behaviour, this plan wins.

## Rules that hold for every PR

- Native SwiftUI only, no packages, no backend. Storage stays local (`learner.json`, `events.jsonl`).
- Leave TunnelVision alone: its folders, its Supabase project and its bundle IDs. Wire nothing to a
  server.
- Never force-push, never skip hooks, never commit keys or `.env` files.
- Each PR branches from a fresh `origin/main`. No PR sits on top of another unmerged branch.
- Plain words in copy, docs and PR text. No em dashes, no " · " separator, no monospace accents, no
  tracked capitals, no "it's not X, it's Y" phrasing.
- No sound effects. A word spoken aloud is content and stays.
- Light paper (`#F6F4EF`) for every card and sheet, black for the feed, one red accent.
- Do not invent facts about Migaku or the exercise. Where the brief is unclear, this plan says so
  under "Read this way".
- Previews go over `tailscale serve` only.
- Done means a pushed PR, screenshots or a recording, and a short note of what was checked and what
  was not.

## How the study flow works

### Words and levels

- A word the learner has never met has no record. That is an unknown word.
- Levels 1 to 3 are a word being learned. Level 4 is the top level: known.
- The placement test sets which words start at level 4.
- A new-word card puts its word at level 1 and gives it a number, the order it was collected in.
- A right answer in a test moves the word up one level. A wrong answer leaves it where it is and puts
  it first in line for the next round's tests. A wrong answer on a level 4 word drops it to level 2,
  because the placement test gave it too much credit.
- "I know this word" in the dictionary sets level 4.
- Words seen is the count of different words in clips that counted as watched.

### One round

1. **Opening clip.** Take the unwatched clip with exactly one unknown word. Ties go to the commonest
   unknown word (lowest `band`), then to clip order. If no clip has exactly one, take the clip with
   the fewest unknown words. If no clip has any, the round opens without a card.
2. **New-word card.** One card per unknown word in the opening clip, one after another. A countdown
   hairline runs across the top of the card (5 seconds). The word is spoken once as the card lands,
   cut from the clip's own audio between the token's start and end. The hear button says it again
   and restarts the countdown. At zero the next card comes, or the clip starts.
3. **The opening clip plays**, then **ten clips with no unknown word**. Pick them in this order:
   clips that hold the round's new word, clips that hold other words being learned (lowest level
   first), clips never watched before ones already watched, then clip order. A clip plays once in a
   round.
4. **Five tests.** Each replays a clip that counted this round, then asks what one of its words
   means, with four answers. Words are picked in this order: the round's new word, words answered
   wrong last round, words being learned (lowest level first), then level 4 words from the round's
   clips. No word twice in a round. The three wrong answers are meanings of other words with the same
   part of speech, falling back to any word, and never a meaning that matches the right one.
5. **Round end.** Score, the words that moved up, one cheeky line, a countdown hairline, then the
   next round starts by itself.

When the content runs short the round gets shorter. It never repeats a clip inside a round and never
stalls: fewer than ten clips without an unknown word means the round plays the ones there are.

### What counts, and EXP

- A clip counts when the learner stayed for 80% of its length. Swiped away sooner, it does not count,
  gives no EXP, shows "Too fast. That one didn't count." and comes back later in the round.
- EXP: a clip that counts 10, a right test answer 20, a finished round 50. A wrong answer gives none.
- Level n is reached at `100 * n * (n + 1) / 2` EXP in total (100, 300, 600, 1000). These numbers are
  the planner's placeholders. Keep them in one table so they are one edit to tune.
- A word moving up a level shows a small pop near the word for about a second: the pips with the new
  one filling in red, and the `levelup` icon. It never covers the subtitles.

### Hands-free

Changed on 09-12-2026 after Andreas ran the first build on his phone: "the clips are playing way too
fast. Like, they should repeat until I swipe further, not swipe by themselves."

A clip repeats until the learner swipes on. That is how the app starts. Hands-free is a switch in
the More sheet, off until the learner turns it on, and the exercise asks for it, so it stays easy to
find. With hands-free on, a clip plays once and the next one comes by itself, and the round end runs
on its countdown.

Whatever the switch says: the new-word card always runs its countdown, because the exercise asks for
a timer on the card, and a touch on the card holds the countdown until the finger lifts. A test
waits for an answer, then moves on after 1.5 seconds. With hands-free off the round end waits for
its button.

A clip that repeats counts as watched once, the first time it reaches 80% of its length.

### Placement test

One step in onboarding, after "how much you know". It uses the test screen: six words, commonest
first, "What does X mean?" with four answers. It stops at the first miss. The result is the band of
the last right answer (0 when the first one is wrong). Every word at or below that band starts at
level 4, and so does every particle, copula and auxiliary. "Skip, I'll start from the top" takes the
default result from `study.json`.

### Read this way (the brief leaves these open)

- "Audio + translation auto-play": read as the word's audio playing by itself while the translation
  shows. If the translation should be spoken too, that is one call to the system voice.
- Underline colours: the brief shows colours and does not explain them. Ours is one rule: a solid red
  bar is the round's new word, four pips show the level of a word being learned, a known word has no
  mark, and brightness only ever shows time.
- Portrait and landscape: read as clips of both shapes shown well while the phone stays upright.
  Turning the phone is out of scope.

## Screens

Sizes and colours come from option F in `proposals.html`. Notes that the page cannot show:

- **Top bar.** As today: the topic chip on the left, two glass pills on the right. The first pill is
  a ring that fills toward the next level and "Level 3". The second is the `seen` icon and the words
  seen count. "+10 EXP" pops under the level pill and fades. The today ring and the Caught pill go.
- **Tab bar.** Back, as it was before this work: Watch, Words, Talk, in the same glass bar with the
  same icons. Andreas, 09-12-2026: "I miss like this nice navigation we had before with the saved
  and stuff like that, that sort of made better sense." Words opens Your words. The bar hides on the
  new-word card, the tests and the round end, and comes back with the next clip.
- **Feed.** No right rail. Bottom row, sitting above the tab bar: source name and topic on the left,
  Banger with its count and More on the right. A thin line along the top edge of the tab bar shows
  the clip's progress.
- **Portrait clip** fills the screen (`resizeAspectFill`). **Landscape clip** sits in the upper middle
  at 16:9 on black (`resizeAspect`), with the subtitle block centred under it and the bottom row
  where it always is. Which one a clip is comes from `width` and `height`.
- **Subtitle line.** Each word is a column: reading in romaji, the word, the level mark, the word's
  meaning. The whole sentence in English sits under the columns. Spoken and speaking words are
  bright, upcoming words dim. The existing subtitle modes become: all rows, Japanese only, off.
- **New-word card.** The trading card: red frame, number, kind chip, the clip frame at the moment the
  word is said, hear button, romaji, word, translation, three facts (Dictionary form, Means, How
  common), pips with "Level 1 of 4", the "New word!" stamp, and one sheen pass when it lands. When
  the token has a `form`, the card shows it under the word ("polite past, できる + ました").
- **Test.** The clip freezes on its last frame with the sentence showing and the tested word lit. A
  paper sheet holds "Check 2 of 5", the question and four answers in a 2 by 2 grid. After the answer:
  the right one tints green, a wrong pick tints red, and a result row shows the word, its pips and
  "Now level 2" with "+20 EXP".
- **Round end.** "Round done", "5 of 5 right", the cards that moved up fanned out, a cheeky line, the
  countdown and "Next word".
- **Your words.** Replaces Saved. Every word met, as a three-column grid of small cards, with filters
  All, New, Learning, Top level. Settings is the one button in its header, as it was on Saved; Talk
  is a tab again. A tap on a card opens the dictionary. It is the Words tab, and the words seen pill
  opens the same tab.
- **Dictionary.** A paper sheet over the paused clip. On top a strip of the clip's lines that scrolls
  sideways: the current line first, the tapped word tinted, a tap on another word swaps the entry.
  Four tabs: Meaning, 日本語, Kanji, Grammar. "I know this word" at the bottom. "Save word" goes,
  because every word met is already in Your words.
- **More sheet.** Autoplay, Slow, Subtitles, Replay, Share, Report. Report asks what is wrong (Wrong
  subtitle, Wrong translation, Bad clip, Something else) and writes one line to the local event log.
- **Banger.** The like button. Pressed, it turns red and the count goes up by one. It is the only
  icon that changes colour.

### Copy

Written as the learner would say it. Use these and write the rest in the same voice.

| Where | Line |
| --- | --- |
| First card ever | Wow, your first word! |
| Later cards | New word. Bang. |
| Right answer | Nice, repetition is the key to banging. |
| Wrong answer | Not that one. It'll be back. |
| Round end, all right | Clean round. That banged. |
| Round end, some wrong | Good round. The ones you missed come back. |
| Skipped too fast | Too fast. That one didn't count. |
| Level up pop | Level 2 |

### Edge cases to look at in the simulator

A word of twelve characters on the card, a sentence that wraps to three rows of columns, a meaning of
forty characters in an answer button, a clip with three lines, Your words with nothing, one, twenty
and two hundred cards, a five-digit EXP total, the smallest iPhone the app supports, reduced motion
(no sheen, no pop movement, countdowns still run), and Dynamic Type one step up.

## Data

All additions are extra keys, so the app on `main` keeps decoding the files while the two halves of
the work land in either order. The Swift models read every new key as optional until both are in.

`clips.json`, per clip:

- `width`, `height`: the mp4's pixel size. Portrait is 720 by 1280, landscape 1280 by 720.
- `lines` (optional): `[{ "english": "...", "from": 0, "to": 4 }]`, ranges into `tokens`, `to` not
  included. Left out, the clip is one line. `tokens` stays the only place token data lives.
- per token with a `word`: `romaji` (the token as said), `gloss` (the meaning shown under the word,
  14 characters at most, a particle gets a tag in brackets such as "(who)"), and optional
  `form`: `{ "label": "polite past", "rule": "できる + ました" }`.

`words.json`, per word:

- `definitionJa`: one plain Japanese sentence, for the 日本語 tab.
- `kanji`: `[{ "char": "塩", "meaning": "salt", "on": ["エン"], "kun": ["しお"] }]`, empty for a kana word.
- `grammar` (optional): one or two sentences on how the word behaves.
- `pos` cleaned to one spelling per kind (today "noun, suru verb", "noun, suru-verb" and "suru verb"
  are three).

`study.json` (new, beside the other two):

```json
{ "placement": { "questions": ["six word ids, commonest first"], "defaultResult": 2 } }
```

The Japanese definitions, kanji readings and grammar notes are written by the model, not taken from
a licensed dictionary. Sources says so, the way it already does for frequency bands.

## The work, in two halves

Two children build this at the same time, each on Opus 5.5 at medium effort, each in its own
worktree. They own different folders, so neither edits a file the other owns.

### Content child (runs fully on the devbox)

Owns `content/`, `scripts/content/`, `LangBang/Resources/Content/` and
`Docs/langbang/exercise-v1/content.md`.

| PR | Branch | What | Checks before merge |
| --- | --- | --- | --- |
| C1 | `feat/exercise-content-schema` | The new keys on the 23 clips and their words, `study.json`, and `scripts/content/check_content.py` | The check passes: every token with a word has `romaji` and `gloss`, every gloss fits 14 characters, every word has `definitionJa` and `kanji`, every kanji in a lemma has an entry, `width` and `height` match `ffprobe`, line ranges cover every token once, `pos` comes from one list |
| C2 | `feat/exercise-landscape-clips` | At least 6 of the cropped clips cut again from their Commons original at 1280 by 720, uncropped | `ffprobe` shows 1280 by 720 with sound, token timings unchanged, a contact sheet of one frame per clip is in the PR |
| C3 | `feat/exercise-more-clips` | At least 20 new clips (43 or more in all), at least 8 of them with two or three lines, cut from the same Commons sources or new ones under CC BY, CC BY-SA or CC0, each credited | `check_content.py` passes, and `scripts/content/check_rounds.py` passes: from the default placement result three rounds run in full (1 opening clip, 10 clips with no unknown word, 5 tests) with no clip used twice across them, round one holds at least 2 landscape clips, and results 1 and 3 each give at least one full round |

`check_rounds.py` follows "One round" above, rule for rule. The child merges each PR once its checks
pass. Token timings are checked by ear and eye against the cut, as in v0; a speech-to-text tool may
draft them, in a virtual environment outside the repo.

### App child (writes on the devbox, builds on the Mac)

Owns `LangBang/App`, `LangBang/Core`, `LangBang/Domain`, `LangBang/Presentation`,
`LangBang/DesignSystem`, `LangBang/Resources/Assets.xcassets`, `LangBangUITests`,
`Docs/langbang/icons/` and `Docs/langbang/README.md`.

The Xcode project uses folder-synced groups, so a new file under `LangBang/` joins the target with no
edit to `project.pbxproj`.

Steps, in order. Each is one commit at least:

1. **Icons.** The eight new glyphs (banger, report, auto, level, seen, test, levelup, more) go into
   the pen in `Docs/langbang/icons/picker.html`, `build.mjs` exports them, and `LBIcon` gets the
   cases. The pen code is in "New icon pen code" below.
2. **Round engine.** `LangBang/Domain/StudyRound.swift` and friends, Foundation only: word levels,
   the round, tests, EXP, words seen, what counts. `LearnerState` gets the new fields with a
   migration from saved words (a saved word becomes level 1, a caught one level 4). `ReturnRule`,
   `FeedOrder` and `WordStatus` are deleted in the same step, with every caller moved over.
3. **Feed.** Top bar, bottom row, More sheet, the player for both shapes, the subtitle line, autoplay,
   skipped too fast. The right rail goes. The tab bar stays (see Screens).
4. **Cards and tests.** New-word card, test, round end, level-up pop.
5. **Dictionary.** The four tabs and the line strip, replacing the word card.
6. **Your words.** Replaces Saved as the middle tab, with Settings in its header.
7. **Placement test** in onboarding, and Sources updated.

Checks:

- Engine: unit tests in `LangBangTests/` that run with `swift test` through a small `Package.swift`
  at the repo root covering `LangBang/Domain` and `LangBang/Core/Models` only. They cover: the
  opening clip rule and its two fallbacks, ten clips with no unknown word in the stated order, a
  short round when content runs out, five tests with no word twice, wrong answers never matching
  the right meaning, level changes for right and wrong answers, EXP and level thresholds, the 80%
  rule, and three full rounds on the real `clips.json`. If a Swift toolchain can be installed on the
  devbox without sudo, run them there. Otherwise they run on the Mac.
- App: `xcodebuild` builds with no warnings the change added, the UI tests pass (old ones updated to
  the new flow, plus one that walks a whole round: card, opening clip, clips, five tests, round end),
  and screenshots of all seven steps in `proposals.html` are taken in the simulator at the same
  states, set beside the mock, plus a portrait and a landscape clip side by side.
- A screen recording of one full round goes in `exports/` (the repo already tracks it with Git LFS).

**No Swift merges without a build.** The devbox cannot compile iOS code, and on 09-12-2026 the
tunnel to the Mac was down (`ssh mac`: connection refused on port 2222). So:

- While the Mac is unreachable, the app work goes on one branch, `feat/exercise-study-flow`, as one
  POC PR, opened early and pushed after every step. It stays open. Try `ssh mac` again before each
  step.
- Once the Mac answers: build, fix, run the tests, take the screenshots, then merge. If the Mac is
  up from the start, ship the steps as separate PRs in the order above, each merged after its build
  and tests pass.
- Nothing reaches Andreas's phone from either machine. The Mac cannot see his iPhone, so a build on
  the phone is a step he runs from Xcode. Say so in every report.

### After both halves are in

The planning thread reviews what merged against this plan in the simulator, checks the copy with the
`ux-copy` pass, and cuts what is left into small follow-up PRs.

## Out of scope for v1

Turning the phone, a backend, accounts, more languages, pitch accent, search, games, a profile page,
and the Talk screen's own design (it only moves behind Your words).

## New icon pen code

For `ICONS` in `Docs/langbang/icons/picker.html`. `polar(cx, cy, r, a)` is
`[cx + r * sin(a), cy - r * cos(a)]` with `a` in degrees; `line` and `cubic` are the pen's helpers.

```js
banger: (p) => { for (let k = 0; k < 8; k++) { const a = k * 45 + 22.5, long = k % 2 === 0;
    p.stroke(line(polar(12, 12, long ? 10.4 : 8.8, a), polar(12, 12, 5.6, a)), { taper: [long ? 1.25 : 1.0, 0.4], caps: [1, 1] }); }
  p.dot([12, 12], 1.25); },
report: (p) => { p.stroke(line([6, 3.4], [6, 20.8]), { taper: [1.15, 0.5], caps: [1, 1] });
  p.shape([[7.6, 4], [19.6, 4], [16.6, 8.5], [19.6, 13], [7.6, 13]], { rk: 0.8 }); },
auto: (p) => { p.stroke(line([2.8, 12], [9.6, 12]), { taper: [4.3, 1.1], caps: [0.32, 1] });
  p.stroke(line([10.6, 12], [16.6, 12]), { taper: [3.9, 1.1], caps: [0.32, 1] }); p.dot([20.4, 12], 0.85); },
level: (p) => { p.shape([[13.8, 2.4], [5.2, 13.4], [10.6, 13.4], [9.4, 21.6], [18.8, 10], [12.9, 10]], { rk: 0.7 }); },
seen: (p) => { const lid = (t) => 0.3 + 0.95 * Math.sin(Math.PI * t);
  p.stroke(cubic([2.4, 12.2], [6.4, 4.6], [17.6, 4.6], [21.6, 12.2], 40), { shape: lid });
  p.stroke(cubic([2.4, 12.2], [6.4, 19], [17.6, 19], [21.6, 12.2], 40), { shape: (t) => 0.3 + 0.55 * Math.sin(Math.PI * t) });
  p.dot([12, 11.8], 1.45); },
test: (p) => { p.dot([7.2, 7.2], 0.9); p.dot([16.4, 7.6], 1.75); p.dot([7.2, 16.8], 0.9); p.dot([16.8, 16.8], 0.9); },
more: (p) => { p.dot([5, 12], 1.2); p.dot([12.2, 12], 0.98); p.dot([18.8, 12], 0.76); },
levelup: (p) => { p.stroke(line([12, 4.6], [5, 12.2]), { taper: [1.35, 0.4], caps: [0.7, 1] });
  p.stroke(line([12, 4.6], [19, 12.2]), { taper: [1.35, 0.4], caps: [0.7, 1] }); p.dot([12, 17.8], 1.0); },
```
