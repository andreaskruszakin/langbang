# LangBang v0

A vertical feed of short Japanese clips, one spoken sentence each, played as rounds. A round opens
on a clip with a word you don't know yet: a trading card shows that word first, then the clip
plays, then ten clips built from words you are learning, then five quick checks on what they
meant. Every word has a level from 1 to 4, and a right answer moves it up one. Clips, right
answers and finished rounds earn EXP toward the level in the top bar.

The guiding note behind it lives in agent-config: `work/job-search/migaku/2026-12-08-langbang-guiding-note.md`.

![The v0 loop, before rounds. A new recording waits for a Mac.](core-loop.gif)

## What's in it

- **Onboarding.** Thirteen steps on paper, in the cheeky voice of `exercise-v1/ONBOARDING.md`:
  Hello ("Language learning with benefits", real words drifting behind it), language (Japanese
  live, the rest "Soon"), level, Check (up to six words, stopping at the first miss), why, good
  news with two reviews, topics, how many rounds a day, a short build-up, the curve of what that
  adds up to, reviews, a reminder shown on a lock screen before the phone asks, and Ready, which
  turns your first word's card over and opens the feed on it. The reviews, rating and learner count
  are made up for the demo, and Sources says so.
- **Feed.** Paging clips, portrait full screen and landscape at 16:9 in the upper half. The top bar
  has the topic, your level with its EXP ring, and words seen. Each word in the subtitle line is a
  column: romaji, the word, its level mark, its meaning, with the English line under them. Below
  sit the speaker, the topic, Banger (the like button) and More. Hands-free is on by default: a
  clip plays once and the next comes by itself.
- **New-word card.** A trading card over the opening clip, frozen where the word is said: its
  number, kind, reading, meaning, form, three facts and its level. It says the word once and
  counts down five seconds.
- **Tests.** Five per round, on a paper sheet under the clip's sentence with the tested word lit.
  Four answers, green for right, red for a wrong pick, and the word's new level.
- **Round end.** The score, the words that moved up fanned out as cards, and a countdown to the
  next round.
- **Dictionary.** Tap any word. A paper sheet with the clip's line on top and four tabs: Meaning,
  日本語, Kanji and Grammar, and "I know this word".
- **More.** Hands-free, subtitles (all rows, Japanese only, off), replay, slower, share, report.
- **Your words.** Every word met, as cards in a grid with filters New, Learning and Top level.
  Opens from the words seen pill. Talk and Settings are in its header.
- **Progress.** From the level pill or Settings: days in a row, today's rounds against the daily goal,
  words seen, and the sticker shelf.
- **Settings.** Language, level, topics, daily goal, a reminder, hands-free, subtitles and speed,
  haptics, your progress, Sources, reset progress, version.
- **Sources.** Credits, the round rules, what a model wrote, and the local event log.

## What is a placeholder

- The round's numbers (ten clips, five tests, four levels, the EXP amounts) are the plan's
  placeholders, not a tested scheduler. They live in `StudyRules` and `Exp` in
  `LangBang/Domain/StudyRound.swift`.
- The Banger count on a clip is made up from the clip's id. There is no backend to count likes.
- Frequency bands and dictionary entries are hand-written for the sample words. The Japanese
  definitions, kanji and grammar notes are written by a model.

## Build and run (Mac)

```sh
scripts/langbang-shots.sh                 # builds, installs on "LangBang iPhone 17 Pro", takes the stills into shots/
xcodebuild test -project LangBang.xcodeproj -scheme LangBang \
  -destination "platform=iOS Simulator,name=LangBang iPhone 17 Pro" CODE_SIGNING_ALLOWED=NO
```

Launch arguments (`LangBang/App/LaunchOptions.swift` lists them all): `-reset`, `-topics food,tokyo`,
`-seedWords`, `-words`, `-talk`, `-settings`, `-progress`, `-days`, `-jump clip|landscape|tests|end`,
`-dictionary`, `-seed 7`, `-freezeAt 2.05`, `-muted`, `-onboardingStep 0...12`,
`-seedDays 4`.

The round engine has its own tests that run without Xcode, on any machine with Swift:

```sh
swift test                                # LangBang/Domain and LangBang/Core/Models against LangBangTests/Fixtures
```

Bundle id `com.andreaskruszakin.LangBang`. It links no packages: no Supabase, no RevenueCat.
Everything is stored on the device in `Application Support/learner.json`, and events go to
`Documents/events.jsonl`.

## Content pipeline

1. Write sentences in `content/clips.source.json` (furigana markup `{漢字|かんじ}`, word id, sentence
   role, meaning here) and entries in `content/words.source.json`.
2. On a Mac: `swift scripts/content/tts.swift sentences.json out/` speaks each sentence with Apple's
   Kyoko voice and saves the voice's own word markers.
3. `python3 scripts/content/build_clips.py out/` turns markers into per-word timings and renders each
   clip with FFmpeg (gradient, grain, one kanji) into `LangBang/Resources/Content/`.

Real clips replace step 2 and 3 behind the same `clips.json` shape.
