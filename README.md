# LangBang

Learn a language by scrolling. LangBang is a vertical feed of short clips of real people saying
real sentences in Japanese. Each clip carries one word you don't know yet, underlined in red. Tap
it, save it, keep scrolling, and the word comes back later inside a different clip. If you catch
it without help, it's yours.

<table>
  <tr>
    <td><img src="Docs/langbang/screens/01-welcome.png" width="160" alt="Welcome: learn any language by scrolling"></td>
    <td><img src="Docs/langbang/screens/02-feed.png" width="160" alt="The feed: a real person, the sentence in Japanese with English under each word"></td>
    <td><img src="Docs/langbang/screens/03-word-card.png" width="160" alt="The word card floating over the clip, with Save word"></td>
    <td><img src="Docs/langbang/screens/07-sticker.png" width="160" alt="A sticker landing: ten clips in a row"></td>
    <td><img src="Docs/langbang/screens/04-saved.png" width="160" alt="Saved: days in a row, today's goal and saved words with their status"></td>
    <td><img src="Docs/langbang/screens/06-talk.png" width="160" alt="Talk: say it out loud with Bang, using the words you saved"></td>
  </tr>
</table>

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

1. **Onboarding.** Pick a language (Japanese is live; the rest say "Soon"), how much you know, why
   you're learning, what you like watching, and a daily goal. The app reads your plan back and
   offers a reminder. The last step is a real clip, so your first tap on a word happens before the
   feed opens.
2. **The feed.** One clip, one spoken sentence. Subtitles light each word as it's said, with
   furigana above the kanji and English under every word. One new word per clip is underlined in
   red. The rail on the right has the topic, Replay, 0.75× speed, subtitles (Japanese, Japanese
   plus English, or off), save the line, and Share.
3. **The word card.** Tap any word and the clip pauses. A small card floats just above the tab bar
   with the word, its meaning in this sentence and a button to hear it, then Save word or "I know
   this" under your thumb. The subtitle line stays in view above it. On the Saved tab the full card
   opens instead: the dictionary meaning, how common the word is, the line it came from and one more
   example.
4. **The return.** A saved word comes back inside a later clip. If you don't tap it that time, it
   counts as caught. The rule in this build, "two clips later", is a placeholder until Lucas's
   real rule replaces it.
5. **Saved and progress.** Words you saved and where each one stands (Coming back, Caught), days
   in a row with a flame that lights once today counts, a calendar of every day you watched, today
   against your goal, minutes listened, and a shelf of the stickers you've earned. A missed day
   starts a new run, and nothing threatens you about it.
6. **Talk.** A voice call with Bang, an AI voice agent. It asks short questions in Japanese built
   from the words you saved. You answer out loud, in Japanese, or in English when you get stuck.
   This is the part where vocabulary turns into sentences you can actually say.

Reward moments are the only place red shows up. Nine die-cut stickers land on the screen for
milestones: 5, 10 and 25 clips in a row, the daily goal, the first save, the first catch, 3 and 7
days in a row. Each one slaps down with a burst and a haptic you feel at the moment you see it,
then goes on the shelf. The app opens with the two glass bangs from
the icon flying in from the sides and slamming together over the feed.

<table>
  <tr>
    <td><img src="Docs/langbang/screens/01e-topics.png" width="160" alt="Onboarding: what do you like watching"></td>
    <td><img src="Docs/langbang/screens/01i-try-it.png" width="160" alt="Onboarding: one new word per clip, on a real clip"></td>
    <td><img src="Docs/langbang/screens/02b-new-day.png" width="160" alt="The first clip of a new day stamps the streak"></td>
    <td><img src="Docs/langbang/screens/04b-days.png" width="160" alt="Every day watched on a calendar"></td>
    <td><img src="Docs/langbang/screens/05-settings.png" width="160" alt="Settings"></td>
  </tr>
</table>

![The opening: the bangs fly in and slam together](Docs/langbang/screens/preloader-frames.png)

## What's real and what's a stand-in

- **Clips.** Real people talking, cut from freely licensed videos on Wikimedia Commons and credited
  one by one in the app under Sources.
  There are 23 clips across Food, Tokyo life and Anime and games, with 154 words in the dictionary,
  and 17 words come back in two or more clips.
  `scripts/content/build_real.py` builds them.
- **Talk.** A live ElevenLabs conversational agent with Fumi's voice, over a WebSocket, with audio
  streamed both ways. It needs a network connection and a microphone, and nothing is kept in the app.
- **Placeholders.** The return rule (`LangBang/Domain/ReturnRule.swift`), the sentence-shape strip
  on the word card, and the hand-written frequency bands and dictionary entries.
- **Storage.** Everything stays on the phone: progress in `Application Support/learner.json`,
  events in `Documents/events.jsonl`. No account and no backend.

## Run it

You need a Mac with Xcode. The project is `LangBang.xcodeproj`, bundle id
`com.andreaskruszakin.LangBang`, for iOS 18.4 and up, built in SwiftUI with no packages.

```sh
scripts/langbang-shots.sh        # builds, installs on a simulator, takes every screenshot above
xcodebuild test -project LangBang.xcodeproj -scheme LangBang \
  -destination "platform=iOS Simulator,name=LangBang iPhone 17 Pro" CODE_SIGNING_ALLOWED=NO
```

Launch arguments live in `LangBang/App/LaunchOptions.swift`. Useful ones:

- `-reset` starts from onboarding, and `-onboardingStep 0...8` jumps to a step.
- `-topics food,anime` skips onboarding with those topics.
- `-seedSaved` and `-seedDays 4` add saved words and four days of history.
- `-tab saved` or `-tab talk` opens on that tab.
- `-openCard` opens a word card.
- `-freezeAt 2.05` holds the feed on one frame for screenshots.
- `-muted` turns off sound and haptics.

The UI tests walk onboarding into the feed, save a word and catch it when it comes back, cycle the
subtitle modes, and check that settings and the plan survive a relaunch.

## Where things are

- `LangBang/`: the app, split into `App`, `Core`, `Domain`, `Presentation` (one folder per
  screen) and `DesignSystem`.
- `LangBangUITests/`: the UI tests and the scripted walkthrough recording.
- `content/` and `scripts/content/`: the sentence and word sources and the clip builders.
- `Docs/langbang/`: the deeper guide, the brand brainstorm, the icon source and the screenshots.
- `exports/`: recorded walkthroughs and clips, stored in Git LFS.
- `Docs/CHANGELOG.md`: what changed, newest first.

The app is built on top of TunnelVision, a habit tracker I designed in a team of three, so its project still
sits beside LangBang (`TunnelVision.xcodeproj`, `TunnelVision*/`). Its own README is
[Docs/TunnelVision.md](Docs/TunnelVision.md).
