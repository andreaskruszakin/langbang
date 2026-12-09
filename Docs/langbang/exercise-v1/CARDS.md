# LangBang exercise v1: word cards as a card game

The plan for the cards, drawn first as a mock that plays. Open `cards.html` in this folder in a
browser: it is version 4. `cards-v3.html`, `cards-v2.html` and `cards-v1.html` are the versions before it.
Everything is picked, and "The build" below says who builds what.

![The four moments](cards-moments.jpg)

## What Andreas asked for, word for word

09-12-2026, the ask: "And the cards that appear should like fly, you know, fly in, rotate, kind of
like a cards game vibe. So it's really gamified and sort of like a Cards Against Humanity. Maybe
each card has like a certain icon to it for specific words and a dictionary. It's like a fun
collection of these cards. And maybe there could be different statuses of these, like a legendary
card. A common card, rare, things like this. So you feel like it's very fun and again rewarding,
because that's what it should be, not boring as shit. So do research if you need to how to gamify
it well, and yeah."

09-12-2026, after version 1, which offered three ways a status could work: "Lets do B but research
how to refine this better, especially the shaders and make new icons for those card levels also I
dont think cards should have images from the clips, come up with some icons for those or
illustrations so they are fun but we dont need necceatily pictures of peoples connected to the
words as that looks quite cheap"

And: "and also instead flat black overlay use nice blur overlay so it feels more premium remeber it
has to be fun and premium feeling"

09-12-2026, after version 2: "I would refine cars urther, I dont think they do look as polished as
they could and alos make the stroke on edges smaller tbh"

09-12-2026, after version 3: "the flip animation still sucks and I think the icons could be embossed
on the cards so it looks liek real cards. you know?"

Then, on the sticker and the red line of a card going Legendary: "remove these they are not
neccessary in the experience tbh". And: "generally dont put stickers and this red text thereo n the
cards"

09-12-2026, on version 4, picking what a card shows in place of a photo: "I think B is great, lets
continue"

09-12-2026, on the card in the app: "allow to move the card around with my finger on the screen so I
can preview it nicely". The card now follows a finger and leans the way it is pulled, then springs
home.

![The card at rest, carried up and to the right by a finger, and home again](stills/card-carried.jpg)

## Decided

- **B: you earn the status.** A card starts Common and moves up as its word is answered right.
- **No clip photos on cards.** A drawing takes the photo's place.
- **B: a big drawing, no panel.** The drawing sits bare on the paper and the rest is type. A and C
  stay in the mock's tabs as the record of what it was picked over.
- **Blur, never a flat dark layer,** behind a card that has the stage.
- **Thin edges.** The frame is 2px on a large card and 1.5px on a small one.
- **A card turns like a card.** It lands face down, lifts, turns and settles, with a shadow under
  it and an edge you can see.
- **Drawings are stamped.** Each stands off the paper in its status's material.
- **No stickers and no red lines.** Nothing is stuck on a card and no line of red text sits under
  one. The card's own face says what happened.

## What the card shows in place of a photo

Three ways were drawn, tabs in the mock. Andreas picked B.

![A, B and C on a new card and in the collection](cards-art-directions.jpg)

| | A: A drawing on a tinted panel | B: A big drawing, no panel | C: The word is the picture |
| --- | --- | --- | --- |
| The card | A drawing on a panel in the status colour | A drawing bare on the paper, the rest type | No drawing. The word as large as it fits, and the line it was said in |
| Reads as | A trading card | A party-game card | Cards Against Humanity |
| Risk | The panel is a box inside a box and costs the word a size | The status shows only in the frame, the chip and the foil | Cards look alike in the collection |
| Drawings needed | 207 in the end | 207 in the end | None |

## How a card earns its status

Version 1's research (`Docs/langbang/research/card-game-feel.md`) found two holes in "status follows
the word's level". The placement check sets many words to the top level at once, so a new learner
would open the app to a deck of Legendaries. And a wrong answer drops a level 4 word to 2, which
would take a Legendary away. These rules keep B and close both:

1. Every card starts Common. That includes words the placement check says you know.
2. Each right answer about the word in a check moves its card up one status: Rare, Epic, then
   Legendary after three.
3. A card never moves down. A wrong answer leaves the status alone and marks the card "Needs a
   refresh" until the next right answer.
4. Nothing is random and nothing is bought.

For a word learned from its card, status and level are the same number. They part only for words
placed at level 4 and for words that slipped. So the app stores one new number per word: right
answers, capped at 3.

| Status | Icon | Earned by | Card | Line on the card |
| --- | --- | --- | --- | --- |
| Common | token (`st1`) | Meeting the word | Warm white paper, 2px ink frame, drawing in raised black ink | New |
| Rare | gem (`st2`) | 1 right answer | 2px red frame, sheen, drawing in red foil | Right once |
| Epic | star (`st3`) | 2 right answers | 2.5px rainbow frame, a band of shifting colour across the paper, drawing in holo foil | Right twice |
| Legendary | crown (`st4`) | 3 right answers | Black card, 2px gold frame with a gold hairline inside it, everything printed in gold, glitter, drawing in gold foil | Right 3 times |

The four icons sit in a row at the bottom of every card, the earned ones solid, so a card shows
what comes next.

![Rare, Epic, Legendary and the back](cards-statuses.jpg)

## The card

- Top row: an icon for the kind of word, the kind, and the status with its icon.
- The drawing (under A and B), with the hear button beside it. The drawing is stamped: it stands
  off the paper with a rim of light on its upper left and a small shadow on its lower right, and a
  streak of shine crosses it as the card tilts. Common is raised black ink, the glossy kind on a
  good business card. Rare is red foil, Epic holo foil, Legendary gold foil.
- The reading, the word as it was said, the meaning in bold.
- A hairline, then two rows: dictionary form, and what it means.
- Bottom row: the ladder of four status icons, the line that says what earned it, and the card's
  number in the corner.
- One small text size, 13.5pt, for everything that is not the word or the meaning. Labels are the
  second gray, values are ink.
- Padding is 18pt, the corner 22pt. The paper is a warm white (`#FCFBF8`) with a little grain.
- The card is 3pt thick, with a cream edge. Its shadow lies on the table: it stays put
  while the card turns and spreads when the card lifts.
- The back is red with the white mark, raised like the drawings, and a 1px line inside its edge.

![The four materials: raised ink, red foil, holo foil, gold foil](cards-stamped.jpg)

Kinds, from `words.json`. `pos` gives Doing and Describing; the noun kinds are set by hand, so the
content half adds a `kind` key per word.

| Kind | Icon |
| --- | --- |
| Food | bowl (`food`) |
| Place | pin (`place`) |
| Thing | gem block (`thing`), to be redrawn so it is not mistaken for Rare |
| Feeling | heart (`crush`) |
| Doing | bolt (`quick`) |
| Describing | sparkle (`anime`) |
| Time | clock (`session`) |

Drawings. Eight are drawn, as pen code in `Docs/langbang/icons/picker.html`, and exported with the
suits and the status icons into the app's assets as `icon-w_<word id>`, `icon-food`, `icon-place`,
`icon-thing` and `icon-st1` to `icon-st4`: `w_oishii` (a face licking its lips),
`w_saikou` (a peak with a flag), `w_karaage` (a drumstick with a bite out), `w_kuukan` (a cube),
`w_taberu` (a mouth and a morsel), `w_shiomusubi` (a rice ball with salt), `w_akogare` (a heart on
a string), `w_gohan` (a steaming bowl). The order for the rest: every word shows its kind's drawing
from day one; the words that open rounds get their own first, about 30; then the rest by how often
they are said.

## What moves

Values are the mock's defaults, on its dials. Copy config gives them as JSON.

| Moment | What happens | Values |
| --- | --- | --- |
| New word | The card flies in from a deck off the bottom right, face down, spinning once, and lands still face down. A beat later it turns over. The clip behind it is blurred | Flight 560ms, 1 spin, turn starts at flight + 90ms and takes 620ms, blur 24px |
| Countdown | Starts once the card is face up. The hairline along the card's top fills. At zero, or on "Play the clip", the card shrinks and flies into the words counter, which pops and counts up. The blur clears and the clip plays | 5s, flight out 500ms, blur out 500ms |
| Right answer | The word's small card pops out of the answer, turns over once into its next status with a few bangs, a pill names it ("美味しい is Rare now. Right once"), and it flies into the level pill as "+20 EXP" | In 500ms, turn 800ms, leaves at 3.1s |
| Round end | "5 of 5 right", the round's cards dealt into a hand. If one reached Legendary this round it comes forward over a blur and changes status in three beats: over onto its back, a charged tremble with a gold line lit on the back, round again as the gold card with a flash and a burst of gold bangs | 110ms apart, fan 24°, back at 0, tremble at 640ms, turn at 1080ms, burst at 1720ms, burst of 28 |
| Your words | The collection deals itself into rows of three. Words not met yet lie face down in gray. A card that is touched is dealt up large over a blur of the grid | 45ms apart |
| At rest | A large card sways a few degrees, as a phone does in a hand, and the foil slides with it. A tap turns it over, the same turn as above | Up to 8° |

The turn, the same wherever a large card turns over. Version 3 spun and turned in one move and
bounced on the way out, so the eye never saw a card land.

![The turn, frame by frame: face down, lifted, on its edge, round, settled](cards-flip.jpg)

| Beat | At | What the card does |
| --- | --- | --- |
| Lift | 0 to 18% | Rises to 1.07 and leans 2°, still face down. Its shadow slides 14pt down, spreads and fades to 60% |
| Turn | 18 to 70% | Goes round to 9° past flat, at 1.09. The face is dimmed up to 28% while it faces away from the light, and the cream edge shows for the frames it is side-on |
| Settle | 70 to 100% | Comes back through 3° the other way at 0.985, then rests flat at 1 |

620ms on `cubic-bezier(.45, 0, .2, 1)`. In SwiftUI this is a keyframe animation on `rotation3DEffect`
and `scaleEffect`, with the two faces swapped at 90°.

The right answer stays small because the narrative asks for "a subtle on-screen pop-up" and the
check moves on by itself. The round end is the one loud moment of a round, and only when a card
reached Legendary.

Reduced motion: no flight, no spin, no sway, no burst. A card fades in where it rests, a status
change swaps the face, and the haptics stay.

## Foil and blur

In the mock the foil is two CSS layers that slide with the tilt. In the app each is a Metal shader
through SwiftUI's `Shader`: `sheen`, `holo` and `goldFoil` in
`Docs/langbang/research/card-foil-shaders.md`, with a `TiltSource` that reads gravity. That code
has never been compiled. Where the research and the mock differed, version 3 took the research:

- Epic colours the paper only. Version 2 also coloured the ink of the drawing and the word, and a
  green word is harder to read than a black one.
- A resting card sways 8°. The research's example turns 6°; the mock keeps a dial for it.
- Blur is 24 over a clip and 14 over the collection. Over video the app blurs a still of the paused
  frame, because a shader cannot read the player.
- A small card shows its finish as a still picture. Motion at that size is wasted.

| Status | Layer 1 | Layer 2 |
| --- | --- | --- |
| Rare | A faint red and blue-gray band on the paper | A white band across the ink and the frame |
| Epic | One band of pastel rainbow that crosses the paper as the card tilts | A white band across the ink and the frame |
| Legendary | A gold gradient that every white mark prints through | Scattered glitter and a soft glare |

A lesson from the mock that the build should keep: the foil has to blend inside a flat layer. On
the 3D-turned card itself the blend modes switched off and the foil covered the card.

Blur: a card that has the stage sits on a blur of what is behind it, with the colour pushed up a
little: 24px under a 28% dark tint on a clip, 14px under a 50% paper tint on the collection. It
fades in with the card and out as the card leaves.

## Haptics

| Name | When | iOS |
| --- | --- | --- |
| Whoosh | A card flies in: a short buzz that fades over the flight | `CHHapticEngine`, continuous, intensity 0.5 to 0 |
| Thud | A card's face comes round | `UIImpactFeedbackGenerator` `.heavy` |
| Rise | A card charges up, face down, before it changes status: a buzz that climbs | `CHHapticEngine`, continuous, intensity 0.2 to 0.8 |
| Tick | A card going onto its back, a card leaving, each card of the hand | `UISelectionFeedbackGenerator` |
| Yes | A right answer, and a card going Legendary | `UINotificationFeedbackGenerator` `.success` |

## Copy

| Where | Line |
| --- | --- |
| Button under a new card | Play the clip |
| After a right answer | 美味しい is Rare now. Right once |
| Round end | Round done. 5 of 5 right. Five cards moved up. |
| A card goes Legendary | Keep going |
| A card that slipped | Needs a refresh |
| Your words | 8 of 207 collected. 1 Legendary. |

## Awkward cases

Looked at in the mock: 塩むすび (four characters, a two-line definition) fits the large card, and
"Needs a refresh" fits the bottom line. Owed before the build is called done:

- A word of six characters or more: the word steps down from its size until it fits one line.
- A meaning of three words or more: wraps to two lines, and the rows below move down.
- A round with two new words: the second card flies in as the first leaves.
- A round where two cards reach Legendary: one showcase, then the other, never both at once.
- A round where nothing moved up: the hand is dealt and nothing comes forward.
- Your words with nothing collected, and with all 207.
- Dynamic Type one step up, and the smallest iPhone.
- Low Power Mode and Reduce Transparency: the foil and the blur have a still version.

## Checks for the build

- `swift test`: status is right answers plus one, capped at Legendary; a wrong answer never lowers
  it; a placed word starts Common.
- UI test: the card reaches rest and the words counter goes up by one after "Play the clip".
- UI test: a right answer shows the status pill and the EXP.
- UI test with reduced motion on: the card is on screen with no flight.
- UI test: a new card is face down when it lands and face up 700ms later.
- No view in the card moments is a sticker or a line of red text. The mock's replay counts both on
  every still and fails above zero.
- Stills of all four moments beside `cards-moments.jpg`, in light, at the same size.
- A recording of one round on a phone, with the haptics felt by hand, since no test can feel them.

## The build

Three pieces. The first two run at the same time, the third starts when the second has merged,
because the Mac builds one branch at a time.

| Piece | Runs on | Owns | Branch |
| --- | --- | --- | --- |
| 1. Card data and dictionary data | The devbox | `scripts/content/`, `LangBang/Resources/Content/`, `content.md`, `Docs/langbang/icons/`, the icon assets | `feat/cards-and-dictionary-data` |
| 2. The card game | The Mac | Every Swift file and test | `feat/word-cards-game` |
| 3. The narrative gaps | The Mac | Every Swift file and test | `feat/study-flow-gaps` |

Piece 2 is this document in SwiftUI: the status rules, the card (B), the four moments, the turn,
the stamped drawings, the foil shaders, the blur and the haptics. It also makes the card speak on
arrival (gap 3 in `STUDY-FLOW-AUDIT.md`), since that is the card's own behaviour. Piece 3 is the
rest of the audit: the test plays its clip before it asks, "Unique words seen" sits under the
level bar, the planner's opening rule is ported from `content.md`, and the dictionary gets pitch
accent, kanji details and a grammar breakdown.

New keys, all optional, so the app decodes the files before and after piece 1 merges:

| File | Key | Shape | For |
| --- | --- | --- | --- |
| `words.json`, a word | `cardKind` | `food`, `place`, `thing`, `feeling`, `doing`, `describing` or `time` | The card's top row and its drawing when the word has none of its own |
| `words.json`, a word | `art` | An icon name without its prefix, such as `w_oishii` | The word's own drawing |
| `words.json`, a word | `pitch` | `{ "morae": ["お","い","し","い"], "drop": 0 }`, where `drop` is the mora the pitch falls after and 0 is flat | The pitch accent line in the dictionary |
| `words.json`, a kanji | `strokes`, `radical`, `frequency`, `examples`, `partOf`, `strokePaths` | A count; `{ "char", "meaning" }`; a rank; `[{ "word", "reading", "meaning" }]`; a list of kanji; SVG path data on a 109 grid, in stroke order | The Kanji tab |
| `clips.json`, a line | `grammar` | `{ "summary": "…", "parts": [{ "from": 0, "to": 2, "label": "…", "note": "…" }] }`, `from` and `to` being token indexes in the clip | The Grammar tab |

A word with no `cardKind` falls back to Doing or Describing from its `pos`, and to Thing.

## Checked in the mock, and not

Played in headless Chromium at 1180 wide and 390 wide: all three art directions through all four
moments, the countdown ending by itself, the status pill and EXP after a right answer, the
Legendary showcase and its close, four cards opened from the collection and one turned over, a dial
by keyboard, Copy config. No page errors, no sideways scroll at 390, no sticker or red line on any
still. The turn was read frame by frame, with every animation paused and set to one time, at twelve
points from 120ms to 1270ms. Not checked: Safari, a real phone's tilt and haptics, how the turn
feels at full speed on a 120Hz screen, and any of it in SwiftUI.

## Versions, for the record

![Version 3 beside version 4: a new card, an Epic card, a card going Legendary](cards-v3-v4.jpg)

Version 4 (`cards.html`) answers "the flip animation still sucks" and "the icons could be embossed":
the card lands face down and then turns, with a lift, a shadow that stays on the table, a dimmed
face and a visible edge; a status change is three beats; the drawings are stamped in ink or foil;
the paper is warm with a little grain. It also drops the stickers and the red lines: "New word!",
"Legendary!", "Ooh, a tasty one.", "Clean round. That banged." and "Legendary. Look at you."

One thing the mock taught that the build should keep: the shadow cannot sit just behind the card
in the same 3D space. A card on its edge is 150pt deep, so it cut through a shadow 2pt behind it
and half the face went gray. The shadow sits 200pt back, scaled up to cancel the perspective.

![Version 2 beside version 3: a new card, an Epic card, the collection](cards-v2-v3.jpg)

Version 3 (`cards-v3.html`) is the polish pass asked for after version 2: the frame went from 4 to 5px
down to 2px, the small text became one size, a hairline splits the word from its facts, the card's
number moved to the bottom corner, the stamp became a solid sticker beside the drawing, Epic kept
its ink black, Legendary got a second gold hairline, and the shadows and the sway got smaller.

Version 2 (`cards-v2.html`) brought the earned status, the status icons, the drawings in place of
clip photos, the layered foil and the blur.

Version 1: `cards-v1.html` set three status rules side by side on cards that carried a frame from the clip:
A, status from how rare the word is; B, status earned; C, frame from the word and finish from you.
Andreas picked B. The research would have picked a form of C, for the two holes named above; the
rules in "How a card earns its status" answer them inside B.
