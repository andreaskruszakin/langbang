# LangBang

Learn a language by watching. LangBang teaches Japanese through short clips of real people saying
real sentences, in rounds: you meet one new word on a card, hear it again and again in the clips
that follow, then prove you know it. Every word you meet is a card you collect, and a card moves
up from Common to Rare, Epic and Legendary as you get its word right.

## LangBang 0.2.0

[First word to first quiz, 0:47](exports/langbang-first-word-iphone.mp4) | [Widescreen](exports/langbang-first-word.mp4)

The preview starts as onboarding ends. The です card turns over, eleven clips play
and the first speaker returns for the quiz.

[Full walkthrough](exports/langbang-0.2.0.mp4) | [iPhone recording](exports/langbang-0.2.0-iphone.mp4) | [Screenshots and slow motion](Docs/langbang/0.2.0/README.md)

In the first round you learn です. In the second you learn 美味しい. Then a cook says
美味しいです and the two cards meet above the line. “It's delicious.”

<p>
  <img src="Docs/langbang/0.2.0/comeback.gif" width="48%" alt="Both cards appear as the cook speaks and the two subtitles join">
  <img src="Docs/langbang/0.2.0/dot.gif" width="48%" alt="A dot jumps from the subtitle into the row on the word card">
</p>

<p>
  <img src="Docs/langbang/0.2.0/welcome.jpg" width="19%" alt="Welcome with words passing through the glass logo">
  <img src="Docs/langbang/0.2.0/desu.jpg" width="19%" alt="The first word card, です">
  <img src="Docs/langbang/0.2.0/watch.jpg" width="19%" alt="A speaker with Japanese subtitles in Watch">
  <img src="Docs/langbang/0.2.0/question.jpg" width="19%" alt="Four possible answers below a clip">
  <img src="Docs/langbang/0.2.0/cards.jpg" width="19%" alt="Your cards over the paused clip">
</p>

[What I missed in the hiring assignment](Docs/langbang/hiring-retrospective.md):
why the team asked for a second pass on the feed and how I'd spend the same four days now.

## Why it exists

LangBang is a new product from the team behind [Migaku](https://migaku.com). Migaku is a toolset
for learning through immersion. You watch Netflix or YouTube in the language you're learning, and
Migaku gives you subtitles, context and a flashcard for any word you don't know. It works, and
people get fluent with it, but it asks for effort, and effort is the wall that keeps it small.
Most people who download a language app want to feel they're learning without spending much
energy. Duolingo gives them that and doesn't teach them the language.

LangBang aims to be as easy as Duolingo and still actually teach you the language. The brand is
built to travel the way Liquid Death's does: a cheeky name, a gritty and energetic character, and
a product that is clean and calm underneath. The learning mechanics come from Migaku's CEO, Lucas.
This repo is a design take on the core study loop. The visual direction is my own, because the
brand agency's system doesn't exist yet.

## How it works

1. **Onboarding.** Bang, the mark with a face, hosts it: a language (Japanese is live; the rest say
   "Soon"), how much you know, a six-word check that places you, why you are learning, what you
   like watching and a daily goal. Every tap answers back, and the plan is read back at the end.
2. **A round.** One new word, eleven clips, five checks. In the app a clip is called a bang, as the
   brand brief names it, and the bangs play hands-free: each plays twice and the next comes by
   itself, so you can watch without touching the phone. The round is a deck: the bang in front is a
   card, swipe it up and it flies off and the next comes forward. The [dots under the clip](Docs/langbang/feed-v2/clip-controls/README.md)
   pause it and open one menu for Hands-free, Replay, Slower, Subtitles, Like, Share and Report.
   Turn Hands-free off to repeat the clip until you swipe. Change topics in Settings.
   The menu and the word preview sit just inside the front card, following its corners.
   Double tap the picture or choose Like in the menu. A star flashes once, splitting the
   light at its tips. Tap Liked in the menu to undo it. A white ticket marks the current
   tab in Watch, Talk and Settings. The bar steps aside for the opening card, checks and score.
   - **The card.** The new word is dealt in face down, turns over and says itself: the word as it
     was said in its clip, then its meaning. A line along the card's top counts five seconds, and
     then the card settles below the clip. Its drawing and Japanese word stay there as the
     speakers change.
   - **The clips.** "We just met" starts with です in eleven short introductions and everyday
     phrases. The next round teaches 美味しい. Learners at placement 1 or 2 start there directly.
     After the introduction, the ten follow-ups alternate examples of the new word with review
     when the catalogue allows. Missed words and cards you haven't heard lately come first.
     In [the comeback](Docs/langbang/feed-v2/comeback/README.md), a speaker says 美味しいです.
     Both drawings appear as the words are spoken. The two subtitles join into one sentence.
     Pull a clip up and the picture, subtitles and scrubber frost together. The next video
     waits on its first frame, already fitted to the card. A still sits one place further back.
     Let go early and the same speaker comes back into focus. Pull down to bring an earlier
     speaker back through the glass. These replays leave your score and place in the round alone.
     Subtitles are chips: the word being said turns white, with the reading above it and its
     meaning under it, and the English sentence below. The new word's dot turns black on
     white so you can still spot it as you hear it. Watch 80% of a clip containing the word
     and a dot flies from the subtitle into the card, catching the same light as the Like star.
     Replays and repeated mentions count once per clip per round.
     The card shows the first ten dots. Tap it for the exact count, the remaining clips, the
     upcoming quiz and the dictionary. Swipe too soon and the clip comes back once if there's
     still room before the checks. The quiz starts when the deck ends, even with empty dots.
   - **The checks.** Five clips you have watched come back, one at a time. Japanese subtitles
     follow the speaker. The card waits face down. When the clip ends, the tested word stays lit
     and the card turns over to show four meanings below the video. Its drawing stays hidden until
     you answer. You can play the clip again. A right answer earns 20 EXP and moves the
     card up one status until it reaches Legendary. The card flies back to the mini deck
     without adding to the word count. A word from an earlier round can return in a different
     speaker's clip. The app waits for your answer before pointing out that you remembered it.
   - **The round end.** The score, and the round's cards dealt into a hand. A card that reached
     Legendary this round comes forward and turns to gold.
3. **The dictionary.** Tap a subtitle to pause the clip. The [word as spoken](Docs/langbang/feed-v2/spoken-words/README.md)
   opens into a card with its pronunciation and meaning in that sentence. Swipe sideways or tap
   an arrow for the next word. Swipe down, tap the picture or tap Done to return to the clip.
   Full dictionary expands the card inside the clip. Back returns to the spoken word. Done folds
   the card into the subtitle before the speaker continues. The entry shows the headword, the
   clip's lines and four tabs. Meaning has the reading, the
   kind of word, how common it is, where its pitch falls, the senses and a hear button. 日本語 has
   the same rows with a Japanese definition. Kanji has each kanji's strokes in order, its radical,
   how common it is, the kanji it is part of and words written with it. Grammar cuts the line into
   parts: tap one for its note, under a short summary of how the line is built.
4. **Your cards.** Tap the word count or open Your cards from Your progress. The collection
   opens over the paused clip. Close it to return to the same place, still paused if you
   paused it yourself. A card starts Common and never moves down. A word you get wrong is marked
   "Needs a refresh" until you get it right again.
5. **Level and progress.** The flame beside the word count shows your streak. Tap it or the level
   bar for your calendar, daily goal, EXP to the next level and stickers. The clip pauses behind
   the glass. [Your progress](Docs/langbang/feed-v2/refracted-light/README.md#one-bar-for-exp)
   shows a count for today's rounds and a check when you meet your goal. The level bar
   lights up only as far as the EXP you earned (10 for a clip, 20 for a right answer,
   50 for a round). Words seen counts distinct words, excluding names. Words recalled counts
   each word you answered correctly at least once. Placement never earns recall credit.
   The app also tracks days in a row, a calendar of every day you
   watched, and a shelf of frosted stickers for milestones. Reset progress at the bottom of
   Settings returns you to the welcome screen and keeps your playback preferences.
6. **Talk.** A voice call with Bang, an AI voice agent, that asks short questions built from your
   words. You answer out loud. Bang uses the [same glass as the welcome screen](Docs/langbang/feed-v2/frost-theme/README.md).
   A reflection bends around the two strokes and brightens as you speak. The
   [swipe study](Docs/langbang/feed-v2/refracted-light/README.md) shows how the light
   carries through to the progress bars, app icon and pieces of glass around a sticker.

Portrait and landscape clips both play: 45 of the 77 clips are landscape.

## What's real and what's a stand-in

- **Clips.** Real people talking, cut from freely licensed videos on Wikimedia Commons and credited
  one by one in the app under Sources. There are 77 clips and 224 words.
  `scripts/content/build_real.py` builds them, and `scripts/content/check_content.py` and
  `check_rounds.py` check them.
- **Dictionary data.** Pitch accent from Kanjium; stroke counts, radicals and frequency from
  KANJIDIC2; example words from JMdict; components from KRADFILE; stroke order from KanjiVG. All
  credited under Sources.
- **Written by a model, read by nobody yet.** The word timings of the newer clips, the English
  glosses and the grammar notes. `Docs/langbang/exercise-v1/content.md` lists them.
- **Word voice.** The new-word card and the dictionary say the word in Japanese, then its meaning
  in English, in Fumi's voice from ElevenLabs, the voice Bang talks in. The 511 lines were recorded
  once by `scripts/content/voice_words.py` and ship in the app, so hearing a word needs no network
  and no key.
- **Talk.** A live ElevenLabs conversational agent over a WebSocket. It needs a network connection
  and a microphone, and nothing is kept in the app.
- **Storage.** Study progress, Bangers and reports stay on the phone. Likes and reports have
  no effect on what other people see.

## What is cut or rough in this build

- 88 of the 224 words have no pitch accent in Kanjium, so their dictionary entry has no pitch row.
- A learner placed at the top level gets a first round whose new word no later clip says. The
  first three rounds are tuned for the two lower placements.
- The content check flags 28 missing recordings. The system voice reads those lines.
- The planner reuses clips when it runs out of unseen examples. With fewer than five
  eligible examples, review fills the remaining places.
- Haptics and the card's tilt have not been felt on a phone. On the simulator the cards sway on a
  slow loop, since it has no motion sensor.
- No VoiceOver pass on the new card moments.
- In the full recording nobody answers Bang. The call is real and he asks his first question, but
  no answer reached him while the take ran, so the film shows one side of the call.
- A first round cannot end on a Legendary card, since a card needs three right answers. `-jump
  legendary` shows that moment.

## Run it

You need a Mac with Xcode. The project is `LangBang.xcodeproj`, scheme `LangBang`, bundle id
`com.andreaskruszakin.LangBang`, for iOS 18.4 and up, built in SwiftUI with no packages. Open the
project, pick an iPhone simulator and run. Or, from a shell:

```sh
swift test                       # the round engine and the card status rules, no simulator needed
xcodebuild test -project LangBang.xcodeproj -scheme LangBang \
  -destination "platform=iOS Simulator,name=iPhone 17 Pro" CODE_SIGNING_ALLOWED=NO
LANGBANG_TAKE=Round scripts/langbang-walkthrough.sh   # records one whole round
LANGBANG_TAKE=FirstWord scripts/langbang-walkthrough.sh # records through the first quiz answer
LANGBANG_TAKE=FullRun scripts/langbang-walkthrough.sh # onboarding, two rounds, progress, a live call and reset
```

To put it on an iPhone that is paired with the Mac:

```sh
scripts/langbang-install.sh   # builds, installs and opens the app on the phone
```

It asks for no password. Signing needs the Mac's login keychain, so over ssh the script runs the
build inside the logged-in desktop session, where the keychain is already open. Someone has to be
logged in on the Mac, and the phone has to be unlocked and near it.

Launch arguments are listed at the top of `LangBang/App/LaunchOptions.swift`. Useful ones:

- `-reset` starts from onboarding, and `-onboardingStep 0...13` opens it on a step.
- `-topics food` skips onboarding with that topic.
- `-jump clip`, `tests`, `end` or `legendary` starts the feed at that point of a round. `legendary`
  ends a round with a card going gold.
- `-jump landscape -clipID real-15 -freezeAt 2.05` shows a long English translation under a wide clip.
- `-manual` starts with hands-free off.
- `-seedWords` fills Your cards, `-words` opens the drawer and `-settings` opens Settings.
- `-reset -topics food -afterIntro` starts the second beginner round with です already introduced.
- `-dictionary` previews the first word of the active clip. `-dictionaryAt real-12:4` opens
  the full entry on that clip's fifth token, and `-dictionaryTab kanji` opens that tab.
  Combine `-dictionary` and `-dictionaryAt` to preview that token when its clip is playing.
- `-reduceMotion` plays the cards the way Reduce Motion does.
- `-muted` turns off sound.

The UI tests walk onboarding into the feed, play the card moments, check that a check plays its
clip before it asks, and check that settings and the plan survive a relaunch.

## Where things are

- `LangBang/`: the app, split into `App`, `Core`, `Domain`, `Presentation` (one folder per
  screen) and `DesignSystem`.
- `LangBangUITests/`: the UI tests and the scripted walkthrough recording.
- `content/` and `scripts/content/`: the sentence and word sources and the clip builders.
- `bash scripts/render-icon.sh` draws the frosted Bangs from the original SVG. It rebuilds
  the Icon Composer layers, [1024px preview](Docs/langbang/icon/AppIcon-1024.png), launch
  mark and reminder thumbnail together.
- `Docs/langbang/`: the deeper guide, the brand brainstorm, the icon source and the screenshots.
- `exports/`: recorded walkthroughs and clips, stored in Git LFS.
- `Docs/CHANGELOG.md`: what changed, newest first.
