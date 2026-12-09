# LangBang exercise v1: the app against the Study Flow Narrative

Read on 09-12-2026 against `main` at `1bdaba5`, by reading the code and measuring
`LangBang/Resources/Content/`. Nothing here was run on a phone: the Mac was asleep.

Andreas, 09-12-2026: "we have to follow this doc and check how close our app is right now to this
experience. Right now, the study flow narrative, I think, is not exactly there. So go through it,
check if we have it, and if not, we need to download more clips that would help with that flow
better and tweak it a little bit."

The doc is "3. Study Flow Narrative" from the exercise (three pages). Its text is the left column
below, shortened.

## The short answer

The order is right: one card, the opening clip, ten clips with no unknown word, five tests, again.
What is missing is the reason for that order. In the app today a round's new word is said in one
clip out of 50, so the ten clips after the card never say it again, and the test asks about a word
the learner heard once. Fixing that is content work, and it is the biggest gap. Six smaller gaps
sit in the app.

## Line by line

| The narrative says | The app today | Verdict |
| --- | --- | --- |
| A New-Word Card before the first video; the video plays when the timer runs out or the card is closed. The first video is 1T | `NewWordCard` over the opening clip, a countdown, a button | Has it |
| The next 10 videos are 0T | `RoundPlanner.followers` picks ten clips with no unknown word | Has it, see gap 1 |
| After the 10th video, 5 multiple-choice test videos | `RoundPlanner.tests`, five per round | Has it, see gap 4 |
| Repeat | The round end leads to the next card | Has it |
| Subtitles time-synced, each word lit as it is said | `tokens` carry `start` and `end`; the subtitle lights the word | Has it |
| Romaji above each word, its translation below, the sentence below that | All three | Has it. Long portrait sentences cover half the clip |
| Dictionary with 4 tabs: Bilingual, Monolingual, Kanji, Grammar | Meaning, 日本語, Kanji, Grammar | Has the tabs, see gap 5 |
| A scrollable view of the video's subtitle lines at the top of the dictionary, starting at the current line | The clip's lines, tappable | Has it |
| The card shows the word as it appears in the video, its translation, its dictionary form and its definition; one card per new word | All four | Has it |
| A timer at the top of the card; at zero the next card or the video | A hairline across the top of the card | Has it |
| The word's audio and its translation play automatically; a button replays | The button plays the word. Nothing plays when the card arrives | Gap 3 |
| Test: a watched video plays; once it finishes, pick the meaning of one of its words from four | The question sheet is up at once, over a dimmed replay | Gap 4 |
| Level bar: current level and how close the next is; EXP appears while watching | Level pill with a ring, "+10 EXP" under it | Has it |
| "Unique Words Seen" counter below the level bar, up by one on each first meeting | An eye and a number beside the level | Gap 6 |
| A subtle pop-up when a word reaches a new level | A row that names the word and its level | Has it |
| Portrait and landscape videos (the brief's hard requirement) | 23 portrait, 27 landscape | Has it |

## The gaps, biggest first

1. **The new word never comes back.** 85 of the 124 content words are in one clip only, and the
   words the planner opens rounds with (空間, 憧れ, レシピ, まだまだ, 収録) are each in 1 of 50.
   Ten clips with no unknown word are ten clips about something else. The fix is clips, and a
   planner rule that opens a round on the word the most later clips say.
2. **No easy start.** Clips run 2 to 5 seconds with a median of eight words. The default learner's
   first new word, 空間, sits in a ten-word sentence. A first round wants an opening clip of five
   words or fewer.
3. **The card is silent.** The narrative plays the word and its translation when the card arrives.
   Ours waits for a tap.
4. **The test asks before the clip plays.** The narrative plays the watched clip, then asks.
5. **The dictionary is thinner than the one described.** Missing: pitch accent on the Bilingual
   tab; stroke order, radical, frequency, example words and "used as a component in" on the Kanji
   tab; a Grammar tab that shows the sentence, a short summary, and an explanation for the part
   you tap. Ours gives one note per word.
6. **The counter has no name.** The narrative puts "Unique Words Seen" below the level bar.
7. **2T is never shown.** The narrative defines a 2T video and says one card per new word. The
   engine deals two cards, and no round in the content needs it. The general flow only asks for
   1T, so this is last.

## What happens next

| Gap | Who | State on 09-12-2026 |
| --- | --- | --- |
| 1, 2 | Content child, branch `feat/exercise-word-comes-back` | Running. Each of the first three rounds, for placement results 1 and 2, gets a new word said in the opening clip and in at least 4 of the ten clips after it. Result 1's first round opens on a clip of 5 words or fewer, with followers of 8 or fewer. `check_rounds.py` fails if a round breaks this |
| 1 | App child | Done. `RoundPlanner.opening` follows the rule in `content.md`, and the engine test checks the same counts `check_rounds.py` prints. A learner placed at 3 still gets a round whose word no later clip says |
| 3 | App child | On arrival the card plays the word from the clip, then says the meaning. The button replays both |
| 4 | App child | Done. The check plays its clip once with nothing over it, the sheet comes up when it ends, and "Play again" on the sheet replays it |
| 5 | App child | Done on 09-12-2026. Pitch on Meaning and 日本語, stroke order, radical, frequency, parts and example words on Kanji, and a Grammar tab of tappable parts under a summary. The line strip shows every line of the clip |
| 6 | App child | Done. "Unique words seen" sits under the level pill in the feed's top bar |
| 7 | Nobody yet | Wait for Andreas |

Gaps 1 and 2 are closed in the content (65 clips, the first three rounds teach 美味しい, 食べる and
うまい). Andreas picked how a card's status works (earned) and what a card shows (B, a big drawing)
on 09-12-2026, and the shader research is in. The app work goes out in the three pieces listed
under "The build" in `CARDS.md`: gap 3 with the card game, gaps 1, 4, 5 and 6 after it.

## Read this way

Two lines of the narrative can be read two ways. This is how the plan reads them.

- "the audio pronunciation of the word, along with the translation, is played automatically": both
  are spoken, the word in Japanese and then the meaning in English, both recorded in Fumi's voice
  from ElevenLabs (until 09-12-2026 the word came from the clip and the meaning from the system
  voice). It could also mean the translation is only shown.
- "a subtle on-screen pop-up" for a word level up: the pop stays small while a clip or a check is on
  screen. In `CARDS.md` that pop is the word's small card turning over once. The large turn-over
  with a burst plays only at the round end, and only when a card reached Legendary.

## Not checked

- Whether a clip's audio is clear enough for the word to be heard alone when the card plays it.
- The subtitle block on the smallest iPhone with a ten-word sentence.
- Anything on a device.
