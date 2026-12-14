# LangBang

Learn a language by watching. LangBang teaches Japanese through short clips of real people saying
real sentences, in rounds: you meet one new word on a card, hear it again and again in the clips
that follow, then prove you know it. Every word you meet is a card you collect, and a card moves
up from Common to Rare, Epic and Legendary as you get its word right.

<table>
  <tr>
    <td><img src="Docs/langbang/exercise-v1/stills/after-hear-first-card.jpg" width="160" alt="A new word arrives as a card over a blur of its clip"></td>
    <td><img src="Docs/langbang/exercise-v1/stills/after-flow-4-level-and-counter.jpg" width="160" alt="A clip with its sentence, a reading above each word and its meaning under it"></td>
    <td><img src="Docs/langbang/exercise-v1/stills/after-flow-3-check-asking.jpg" width="160" alt="A check: the clip has played and four meanings come up"></td>
    <td><img src="Docs/langbang/exercise-v1/stills/after-cards-2-right-answer.jpg" width="160" alt="A right answer: the word's card moves up to Rare"></td>
    <td><img src="Docs/langbang/exercise-v1/stills/after-cards-3-round-end-legendary.jpg" width="160" alt="A card that reached Legendary, in gold"></td>
    <td><img src="Docs/langbang/exercise-v1/stills/after-cards-4-your-words.jpg" width="160" alt="Your words: the collection of cards"></td>
  </tr>
</table>

Two recordings from the simulator, both without sound:

- `exports/langbang-full-run-210s.mp4`: the whole app in one take. Onboarding from its first
  screen, the round it leads into, Your words, then a call with Bang.
- `exports/langbang-study-round-141s.mp4`: one round alone.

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
   brand brief names it, and the bangs play hands-free: each plays once and the next comes by
   itself, so you can watch without touching the phone. The round is a deck: the bang in front is a
   card, swipe it up and it flies off and the next comes forward. More, in the tools under the
   dots, turns hands-free off, and then a bang repeats until you throw it. A double tap on a bang
   makes it a Banger. Everything in the feed is dark.
   - **The card.** The new word is dealt in face down, turns over and says itself: the word as it
     was said in its clip, then its meaning. A line along the card's top counts five seconds, and
     then the card flies into the words counter and its clip plays. In the feed the card is the
     dark one, its drawing stamped in light ink.
   - **The clips.** The first clip has the one new word in it. The ten after it are made of words
     you already know, and they keep saying the new one: in round 1, 美味しい is in all ten.
     Subtitles are chips: the word being said turns white, with the reading above it and its
     meaning under it, and the English sentence below. Each time the new word is said a red dot
     flies from it into your card in hand, under the clip, and fills one of its ten pips.
   - **The checks.** Five clips you have just watched come back. Each plays once with nothing over
     it, and when it ends four meanings come up. A right answer moves the word's card up one
     status and gives 20 EXP.
   - **The round end.** The score, and the round's cards dealt into a hand. A card that reached
     Legendary this round comes forward and turns to gold.
3. **The dictionary.** Tap any word in a subtitle and the clip pauses under a sheet with every line
   of the clip along the top, the current one in ink, and four tabs. Meaning has the reading, the
   kind of word, how common it is, where its pitch falls, the senses and a hear button. 日本語 has
   the same rows with a Japanese definition. Kanji has each kanji's strokes in order, its radical,
   how common it is, the kanji it is part of and words written with it. Grammar cuts the line into
   parts: tap one for its note, under a short summary of how the line is built.
4. **Your words.** The collection: every word you have met as a card, the ones you have not as
   face-down backs. A card starts Common and never moves down. A word you get wrong is marked
   "Needs a refresh" until you get it right again.
5. **Level and progress.** A level with EXP (10 for a clip, 20 for a right answer, 50 for a round),
   "Unique words seen" under it, days in a row, a calendar of every day you watched, and a shelf
   of stickers for milestones.
6. **Talk.** A voice call with Bang, an AI voice agent, that asks short questions built from your
   words. You answer out loud.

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
- **Storage.** Everything stays on the phone. No account and no backend.

## What is cut or rough in this build

- 88 of the 224 words have no pitch accent in Kanjium, so their dictionary entry has no pitch row.
- A learner placed at the top level gets a first round whose new word no later clip says. The
  first three rounds are tuned for the two lower placements.
- While a check's clip plays, the lower half of the screen is plain black until the answers come up.
- From round 2 on, the ten clips after a card can include one you have already watched.
- On an iPhone 17e, a landscape clip's bottom edge touches the top button of the side rail.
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
LANGBANG_TAKE=FullRun scripts/langbang-walkthrough.sh # onboarding, the round, then a live call with Bang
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
- `-seedWords` fills Your words, and `-words` opens on it.
- `-dictionary` opens the dictionary on the first clip's first word. `-dictionaryAt real-12:4` opens
  it on that clip's fifth token, and `-dictionaryTab kanji` on that tab.
- `-reduceMotion` plays the cards the way Reduce Motion does.
- `-muted` turns off sound.

The UI tests walk onboarding into the feed, play the card moments, check that a check plays its
clip before it asks, and check that settings and the plan survive a relaunch.

## Where things are

- `LangBang/`: the app, split into `App`, `Core`, `Domain`, `Presentation` (one folder per
  screen) and `DesignSystem`.
- `LangBangUITests/`: the UI tests and the scripted walkthrough recording.
- `content/` and `scripts/content/`: the sentence and word sources and the clip builders.
- `Docs/langbang/`: the deeper guide, the brand brainstorm, the icon source and the screenshots.
- `exports/`: recorded walkthroughs and clips, stored in Git LFS.
- `Docs/CHANGELOG.md`: what changed, newest first.
