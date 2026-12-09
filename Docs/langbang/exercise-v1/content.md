# LangBang exercise v1: the content

What the clip bundle holds for the study flow in `PLAN.md`, how to add to it and how to check it.
The content half of the plan owns `content/`, `scripts/content/` and `LangBang/Resources/Content/`.

## The files

| File | Edited by | What it is |
| --- | --- | --- |
| `content/real.source.json` | hand | Every clip: where it is cut from, its credits, its tokens and timings |
| `content/words.source.json` | hand | The dictionary, one word per line |
| `content/kanji.source.json` | hand | One entry per kanji used in a lemma |
| `content/study.source.json` | hand | The placement test |
| `LangBang/Resources/Content/clips.json`, `words.json`, `study.json` | `build_real.py` | What the app reads. Never edit these by hand |
| `LangBang/Resources/Content/Clips/real-*.mp4` | `build_real.py --video` | The cut clips, H.264 at CRF 26, AAC 128k: 720 by 1280 cropped, or 1280 by 720 uncropped for a clip with `"landscape": true` |
| `content/contact-sheets/` | by hand | One frame per clip, for a PR to show what changed |

## The new keys

All of them are additions. Nothing the app on `main` already decodes was renamed, retyped or removed.

`clips.json`, per clip:

- `width`, `height`: the mp4's pixel size, read off the file by `ffprobe` when the bundle is built.
  Portrait is 720 by 1280, landscape 1280 by 720.
- `lines` (optional): `[{ "english": "...", "from": 0, "to": 8 }]`. Ranges into `tokens`, `to` not
  included, covering every token once, punctuation included. Left out, the clip is one line and
  `english` is its translation. When present, `english` still holds the whole clip's translation.

`clips.json`, per token with a `word`:

- `romaji`: the token as it is said, in Hepburn with macrons (`saikō ni`, `dekimashita`). Particles
  are written as said: は is `wa`, を is `o`.
- `gloss`: what the token means in this sentence, 14 characters at most. A particle gets its job in
  brackets: `(subject)`, `(topic)`, `(you know)`.
- `form` (optional): `{ "label": "polite past", "rule": "できる + ました" }`, on tokens that are a
  conjugated or built-up form of their word.

`words.json`, per word:

- `definitionJa`: one plain Japanese sentence, for the 日本語 tab.
- `kanji`: `[{ "char", "meaning", "on", "kun" }]`, one entry per kanji in the lemma, empty for a
  kana word. Built from `content/kanji.source.json`, so a kanji is written once however many words
  use it.
- `grammar` (optional): one or two sentences on how the word behaves. Written for particles, the
  copula, auxiliaries and a few verbs that do grammar work.
- `pos`: now from one list, one spelling per kind:

  noun, proper noun, pronoun, noun, suru verb, noun, adverb, suru verb, verb (godan),
  verb (ichidan), verb (irregular), i-adjective, na-adjective, adverb, pre-noun, particle, copula,
  auxiliary, conjunction, interjection.

  `noun (name)` became `proper noun`, `noun, suru-verb` became `noun, suru verb`, and
  `adverb, noun` became `noun, adverb`. `suru verb` stays for a verb whose lemma ends in する
  (覚醒する); `noun, suru verb` is a noun that takes する (収録).

- `cardKind` (on every word a card can show): `food`, `place`, `thing`, `feeling`, `doing`,
  `describing` or `time`. Set by `scripts/content/cards.py` on every build. Verbs are `doing`;
  adjectives, adverbs, pre-nouns and conjunctions are `describing`; interjections are `feeling`;
  nouns and pronouns are set by hand from their meaning. Particles, the copula, auxiliaries and
  names have no card and no kind.
- `art` (optional): the word's own drawing, an icon name without its `icon-` prefix (`w_oishii`).
  The drawings are pen code in `Docs/langbang/icons/picker.html`, exported by `build.mjs`. A word
  without one shows its kind's drawing.

- `pitch` (optional): `{ "morae": ["お","い","し","い"], "drop": 0 }`. `drop` is the mora the
  pitch falls after; 0 is flat. From Kanjium's `accents.txt`, on card words only. A word matches
  the line with its spelling and reading when there is exactly one; a kana-only word (かわいい,
  filed under 可愛い) matches by reading only when every line with that reading agrees. Where a line
  gives two accents, the first is kept. 30 card words have none: the list does not have them
  (できる, いただきます, 塩むすび) or their homophones disagree.
- On each `kanji` entry (optional each): `strokes` (a count) and `frequency` (newspaper rank, 1 is
  commonest) from KANJIDIC2; `radical` (`{ "char", "meaning" }`), the classical radical from
  KANJIDIC2 with its character and English name from the Unicode Kangxi Radicals block;
  `strokePaths`, SVG path data per stroke in order on KanjiVG's 109 grid; `examples`, up to three
  `{ "word", "reading", "meaning" }`, first other words in `words.json` that use the kanji, then the
  commonest JMdict words (by their newspaper band) written with it; `partOf`, up to six kanji whose
  KRADFILE components include this one, commonest first, leaving out kanji with no frequency rank.

`clips.json`, per line:

- `grammar` (optional): `{ "summary", "parts": [{ "from", "to", "label", "note" }] }`. `from` and
  `to` are token indexes into the clip's `tokens`, `to` not included, inside the line, in order,
  covering each token of the line once, punctuation included. Summary 120 characters at most, note
  140, label two to four words. Written by hand in `scripts/content/grammar.json`.
- A clip that had no `lines` now has one, from 0 to its token count, with the clip's own `english`,
  so its `grammar` has somewhere to live. `Clip.sentenceLines` already gives exactly that line for
  such a clip, so nothing on screen changes.

`study.json` (new):

```json
{ "placement": { "questions": ["gohan", "karaage", "reshipi", "shuuroku", "shikou", "shiomusubi"], "defaultResult": 2 } }
```

One word per band, 1 to 6, commonest first. 食べる and 美味しい used to be the first two; they moved
to band 3 with うまい (see "How a round picks its new word"), so ご飯 and 唐揚げ took their place.

Some romaji in `words.json` were changed to match the Hepburn-with-macrons style the rest already
used: kyou is now kyō, and so on for kankō, hanbāgu, mō, shikō, ningyōyaki, kono yō ni. Names are
capitalised (Sonikku, Emī, Teirusu, Biggu za Kyatto, Eguzopuraimaru). These are values, not keys.

## How to add a clip

1. Find a Japanese video on Wikimedia Commons under CC BY, CC BY-SA or CC0, with a person speaking.
   Copy its file page URL (`sourceURL`) and the URL of a transcode (`derivativeURL`, the
   `.../transcoded/...webm.1080p.vp9.webm` or `720p` one).
2. Find a stretch of 2 to 9 seconds with one to three short spoken lines. Draft the words and their
   times with a speech-to-text tool if you like, installed in a virtual environment outside the
   repo.
3. Add the clip to `content/real.source.json`: id, topic, `en`, `target` (the word the clip
   teaches), glyph, speaker, author, licence, licenceURL, sourceURL, derivativeURL, `start` (seconds
   into the Commons video), `duration`, `crop` (a 9:16 box for portrait, or `null`), optional
   `landscape: true` for a 1280 by 720 cut, optional `lines`, and `tokens`. A token is
   `[text, word id or null, role or null, start, end, optional meaningHere, {romaji, gloss, form}]`.
   `python3 scripts/content/kana.py "{思|おも}います"` drafts the romaji.
4. Add any new word to `content/words.source.json`, with `definitionJa`, and any new kanji to
   `content/kanji.source.json`.
5. `python3 scripts/content/build_real.py --video` cuts every clip again, one Commons request at a
   time. Without `--video` it only rebuilds the JSON from the mp4s already there.
6. Look at the cut: frames at each token's start, and the speech against the timings.
7. Run the checks below.

## How to run the checks

```sh
python3 scripts/content/fetch_dictionaries.py  # only when the dictionaries should be refreshed
python3 scripts/content/build_real.py      # rebuild clips.json, words.json, study.json
python3 scripts/content/check_content.py   # the bundle against the plan's data rules
python3 scripts/content/check_rounds.py    # plays study rounds on the bundle (--verbose lists the clips)
```

`check_content.py` prints the clip count and one line per problem, and exits 1 when there is any.
It checks the keys the app already decodes, romaji and gloss on every word token (gloss 14
characters at most), every form, `definitionJa` and a kanji entry for every kanji in every lemma,
`width` and `height` against `ffprobe`, sound in every mp4, durations, line ranges, `pos` against
the list above, credits and licences, the placement words, a `cardKind` from the seven on every
card word, an imageset in `Assets.xcassets/Icons` for every `art`, every `pitch` against the word's
reading, `strokePaths` against `strokes`, and every line's `grammar` against its tokens and the
length limits. It ends with the coverage of the dictionary keys and the size of `words.json` and
`clips.json` on `origin/main` and now.

## How the dictionary data is made

`fetch_dictionaries.py` downloads the datasets below into `scripts/content/cache/` (git ignores it)
and writes the facts the app needs to `scripts/content/dictionary.json`, which is committed.
`build_real.py` merges that file and `grammar.json` into the bundle through `dictionary.py`, so a
rebuild needs no network. Run the fetch again with `--refresh` to take newer data; KanjiVG and
Kanjium are pinned to one commit each in the script.

## How to add a word's drawing

1. Draw it as `ICONS.w_<word id>` in the `<script id="glyphs">` block of
   `Docs/langbang/icons/picker.html`, in the hand of `w_oishii`, `w_karaage` and `w_gohan`: one bold
   filled shape with one or two cut-outs, to the edge of the 24 grid, no text, no faces of real
   people.
2. `node Docs/langbang/icons/build.mjs` exports it. `git status` should show only the new files and
   `picker.html`.
3. `PLAYWRIGHT=<path to node_modules/playwright> node Docs/langbang/icons/sheet.mjs` redraws
   `cards-sheet.png`. Look at the 46pt column: a drawing that does not read there is left out.
4. Add the word id to `ART` in `scripts/content/cards.py`, rebuild and run the checks.

`check_rounds.py` follows "How the study flow works" in PLAN.md, with the opening rule below in
place of the plan's, and a learner who stays for every clip and answers every test right. For the
default placement result (2) and for result 1 it plays three rounds and fails unless each is full (an
opening clip, ten clips with no unknown word, five tests) with no clip used twice; each round's new
word is one noun, verb or adjective, said in the opening clip and in at least 4 of the ten clips
after it; result 1's first opening clip has 5 word tokens or fewer and every clip after it 8 or fewer;
and the default's round one holds two landscape clips or more. Result 3 must give one full round. It
prints, per round, the new word, how many clips after the opener hold it, and the median clip length
in word tokens. It leaves particles, the copula and auxiliaries out of tests, a choice the plan
does not make; the app's engine should decide it on purpose.

## How a round picks its new word

The opening rule, for the app to port. A clip's unknown words are the words in its tokens the learner
has no level for. Among the clips the learner has not watched that have exactly one unknown word, and
where that word is a noun, verb or adjective (its `pos` starts with `noun`, `verb`, `i-adjective` or
`na-adjective`, but not `pronoun` or `proper noun`), count for each clip how many other unwatched
clips have that same word as their only unknown word: those are the clips the word opens up once it
is learned. Keep the clips whose count is 4 or more, and open on the one with the highest count; on a
tie, the word with the lower `band`, then the clip with fewer word tokens (tokens that carry a `word`),
then clip order in `clips.json`. If no clip has a count of 4, fall back to the plan's rule: among
clips with exactly one unknown word, the lowest band, then clip order; else the clip with the fewest
unknown words. The ten clips after the opener keep the plan's order, which already puts the clips that
hold the new word first, so a word that opens up four clips is heard at least five times in its round.

The bands moved to make the rule bite. 美味しい (oishii), うまい (umai) and 食べる (taberu) are in
band 3 now, though they are among the commonest words in the bundle: band is the order a learner meets
words in, and these three are the ones the clips say over and over, so a learner placed at 1 or 2
should learn them from the clips rather than skip them at placement. めっちゃ (meccha) moved from 2 to 1,
which frees real-44 for a beginner. The other bands are the hand estimates they were.

## Which clips are landscape

real-11, real-14 to real-18, real-19 and real-20 are 1280 by 720 and uncropped. In the Tokyo walks
(14 to 18) the wide frame shows the street, the station and the buildings the crop cut away; in
the i☆Ris clips (19, 20) it shows all three members; in real-11 it shows Ryuji's whole kitchen. The
Sonic and Capcom interviews stay portrait because their wide frame has English or French subtitles
burned in, which would sit under ours and give the answer away. real-1 was a vertical short to begin
with.

## Sources and licences

Every clip is cut from a video on Wikimedia Commons. Each clip's own credit (speaker, author,
licence, licence URL, Commons file page) is in `content/real.source.json`, and the app shows it on
Sources.

| Clips | Speaker | Author on Commons | Licence |
| --- | --- | --- | --- |
| real-1, real-2, real-9 to real-13 | Ryuji (cooking YouTuber) | 料理研究家リュウジのバズレシピ (Ryuji) | CC BY 4.0 |
| real-3, real-5 | Aoi Yuki (voice actor) | SEGA | CC BY 3.0 |
| real-4, real-6 to real-8, real-21, real-22 | Jun'ichi Kanemaru (voice of Sonic) | SEGA | CC BY 3.0 |
| real-14 to real-18 | Suit (travel YouTuber) | Suit Travel | CC BY 3.0 |
| real-19, real-20 | A member of i☆Ris (voice actor) | i☆Ris 公式チャンネル | CC BY 3.0 |
| real-23 | Ryozo Tsujimoto (Monster Hunter producer) | Capcom France | CC BY 3.0 |
| real-24 to real-29, real-41 to real-46, real-51, real-52, real-54, real-57 to real-62, real-65 | Ryuji (cooking YouTuber) | 料理研究家リュウジのバズレシピ (Ryuji) | CC BY 4.0 |
| real-30 to real-40, real-47 to real-50, real-53, real-55, real-56, real-63, real-64 | Suit (travel YouTuber) | Suit Travel | CC BY 3.0 |

real-24 to real-65 come from nine more Commons videos: Ryuji's 至高のカレー, 至高の生姜焼き,
至高のオムライス and 至高のフレンチトースト, and Suit Travel's trips to Nara park, Ōkunoshima (the
rabbit island), Jigokudani's monkey hot spring, and Sendai and Morioka on the Tohoku Shinkansen.
Each clip's file page is its `sourceURL`.

### The dictionary data

The app's Sources screen should show each line below, as the licences ask. All of them allow the
data to ship inside the app, as long as it is credited and the derived data stays under the same
licence (share-alike).

| Dataset | Version | Licence | Gives | Attribution line |
| --- | --- | --- | --- | --- |
| Kanjium `accents.txt`, by Uros O. | commit `9ebca45` (https://github.com/mifunetoshiro/kanjium) | CC BY-SA 4.0 | `pitch` | The pitch accent notation was provided by Uros O. through his free database, Kanjium. |
| KANJIDIC2, EDRDG | database version 2026-343, made 09-12-2026 | CC BY-SA 4.0 (EDRDG licence) | `strokes`, `radical` number, `frequency` | This app uses the KANJIDIC2 file, the property of the Electronic Dictionary Research and Development Group, used in conformance with the Group's licence (https://www.edrdg.org/edrdg/licence.html). |
| JMdict (English), EDRDG | made 09-12-2026 | CC BY-SA 4.0 (EDRDG licence) | JMdict `examples` | This app uses the JMdict dictionary file, the property of the Electronic Dictionary Research and Development Group, used in conformance with the Group's licence (https://www.edrdg.org/edrdg/licence.html). |
| KRADFILE and KRADFILE2, Michael Raine, James Breen and EDRDG | `kradzip.zip`, fetched 09-12-2026 | CC BY-SA 4.0 (EDRDG licence) | `partOf` | This app uses the KRADFILE files, copyright Michael Raine, James Breen and the Electronic Dictionary Research and Development Group, used in conformance with the Group's licence. |
| KanjiVG, by Ulrich Apel | commit `9b39713` (https://github.com/KanjiVG/kanjivg) | CC BY-SA 3.0 | `strokePaths` | Stroke order data from KanjiVG (https://kanjivg.tagaini.net), copyright Ulrich Apel, CC BY-SA 3.0. |
| Unicode Character Database, through Python's `unicodedata` | Python 3's built-in copy | Unicode licence | the radical's character and English name | none needed |

## How the new clips were timed (real-24 to real-65)

Nobody listened to these clips. The child that cut them is a model and cannot hear. Each one was
transcribed three times with faster-whisper (small over the whole video, then large-v3 and medium
on the clip's own window), and the words were kept only where the models agreed or a caption burned
into the video says the same thing (real-25, real-26, real-43, real-44). Token times come from the
models' word timestamps, moved to the edges of voiced stretches measured from the audio's loudness.
Expect them to be off by up to about 0.2 seconds; a person should listen to each clip before the
timings are called checked. Lines the models disagreed on were dropped, not guessed.

real-45 to real-50 are short lines made only of everyday words (とにかく美味しい, かわいいね,
実際美味しいですからね). They exist so the third round, and a learner placed at band 1, still find
ten clips with no new word in them. All six are kept whole at 1280 by 720.

real-51 to real-65 are the same kind, cut so the round's new word comes back: eight say 美味しい,
three say うまい and four say 食べる, each next to words a beginner knows (ほんとに, これが, です, ね).
They are kept whole at 1280 by 720. Several run under two seconds (real-52 is 1.16) because the
speaker carries straight on into the next sentence; the cut ends before the next word starts.
A caption burned into the video says the same words in real-51, real-58, real-60 and real-61
(where it also settles ここもね over the そこもね one model heard). Frames are in
`content/contact-sheets/word-comes-back.jpg`.

The topic list in `clips.json` gained `travel` (Travel, 旅, たび) for the clips outside Tokyo:
deer in Nara, rabbits on Ōkunoshima, and Sendai station. `build_real.py` keeps the topics already in
`clips.json`, so that entry was added there once.

## What is written by a model, and what nobody has checked

The Japanese definitions (`definitionJa`), the kanji meanings and readings, the grammar notes, the
glosses, the forms and the romaji were written by a model (Claude), with no licensed dictionary
behind them. The frequency bands were already estimates by hand. None of it has been checked by a
native speaker. Entries a native speaker should look at first:

- `definitionJa` for `tte`, `no-thing`, `to-when`, `mitaina` and `youna`: grammar words are hard to
  define in one plain sentence, and these may read stiff or slightly off.
- `sakisama`: the definition says Saki-sama is the fan name for i☆Ris member Saki Yamakita, which
  repeats what v0 assumed and was not checked.
- Kanji readings: only the common on and kun readings are listed, not every reading. 渋 (ジュウ),
  憧 (ショウ, ドウ) and 狩 (シュ) are the ones most worth a second look.
- `form` rules are written as a learner's shorthand (`思う + ます` for 思います, `言う + われる + て`
  for 言われて), not as a linguist's stem analysis.
- real-39: two models heard 盛岡ラーメン and one heard レーメン. The video is about Morioka's cold
  noodles, so the clip says 冷麺. A listener should confirm.
- real-49: the speaker may say ほんとに rather than ほんとうに; the clip writes 本当に and the
  romaji `hontō ni`.
- real-45: the cut ends on 大丈夫, before a word the models disagreed on (だと思います or not).
- real-53 and real-55: the two models put the first word up to 0.6 seconds apart. The cut sits
  between their guesses and the token times are the middle; these two need an ear most of all.
- real-59: written ほんとに (`hontouni`, romaji `honto ni`, form casual) because all three models
  heard the short form.
- real-42: いや before こんなにうまい was heard by two models of three.
- real-30: ちっちゃい is written `chitchai` (Hepburn for っち), which reads oddly to some learners.
- Frequency bands for the new words are estimates, made so that everyday words (かわいい, すごい,
  大丈夫, だめ, いただきます) sit in band 1. A real frequency list should replace them.
- Every line's `grammar` (summary, labels and notes in `scripts/content/grammar.json`) was written
  by a model for beginners. It explains the line the way a learner's guide would, and a native
  speaker or teacher should read it before it is called right. The ones worth a second look: the
  role of って in real-2 and real-39, ちゃう in real-30 and real-40, and real-63, where the question
  is carried only by the voice.
- A radical's meaning is its Unicode name (`cave` for 穴, `hand` for 手), which is short and
  sometimes not the meaning a learner's book gives.
- `cardKind` on nouns and pronouns was set by hand by a model. A few are judgment calls: 夢 and
  雰囲気 are `feeling`, 終電 and お兄ちゃん are `thing`, 一番 and 至高 are `describing`.
- Glosses for fillers and sentence-end particles (`(you know)`, `(you see)`, `(right?)`) are one
  reading among several.
