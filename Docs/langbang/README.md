# LangBang v0

A vertical feed of short Japanese clips, one spoken sentence each. Watching is the lesson: the clip
plays, loops once and waits. One word per clip is new to you and carries a red underline. Tap any
word and the clip pauses under a word card. Save the word, and it comes back inside a later clip.
Let it pass that time and it counts as caught.

The guiding note behind it lives in agent-config: `work/job-search/migaku/2026-12-08-langbang-guiding-note.md`.

![Core loop](core-loop.gif)

## What's in it

- **Onboarding.** Welcome, language (Japanese live, nine more marked "Soon"), how much you know,
  why you're learning, topics, a daily goal, your plan read back, a reminder offer, and a try-it
  step where the first tap on a word happens on a real clip.
- **Progress.** Top of Saved: days in a row with this week as a strip, today against the daily
  goal, and words you know, words saved and minutes listened. Tap it for every day on a calendar.
  The first clip of a new day drops a banner that stamps today red. A missed day starts a new
  count; nothing threatens it.
- **Settings.** The gear on Saved: language, level, topics, daily goal, a daily reminder,
  subtitles and speed a clip starts with, haptics, Sources, reset progress, version.
- **Feed.** Paging clips, timed subtitles with the spoken word lit, furigana, the new-word underline,
  a ring on a word you saved earlier, and the right rail: topic, replay, 0.75x, subtitles
  (JP, JP+EN, off), save the line, share.
- **Word card.** Reading, play the word, play it in the clip, meaning in this sentence, dictionary
  meaning and part of speech, how common it is, the line it came from, one more example, the
  sentence's shape, Save and "I know this".
- **Saved.** Caught, words and lines up top, every word with its sentence and status, tap to replay.
- **Sources.** Credits, the placeholder rule, and the local event log.

## What is a placeholder

- `LangBang/Domain/ReturnRule.swift`: a saved word comes back two clips later, a tap means still
  learning, no tap means caught. Lucas's mechanics replace it.
- `SentenceShapeStrip`: the sentence as coloured blocks. Labelled "Placeholder" on the card.
- Frequency bands and dictionary entries are hand-written for the 59 sample words.

## Build and run (Mac)

```sh
scripts/langbang-shots.sh                 # builds, installs on "LangBang iPhone 17 Pro", takes the stills into shots/
xcodebuild test -project LangBang.xcodeproj -scheme LangBang \
  -destination "platform=iOS Simulator,name=LangBang iPhone 17 Pro" CODE_SIGNING_ALLOWED=NO
```

Launch arguments (`LangBang/App/LaunchOptions.swift`): `-reset`, `-topics food,tokyo`, `-seedSaved`,
`-tab saved`, `-openCard`, `-freezeAt 2.05`, `-muted`, `-onboardingStep 0...8`, `-triedWord`,
`-seedDays 4`, `-settings`, `-days`.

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
