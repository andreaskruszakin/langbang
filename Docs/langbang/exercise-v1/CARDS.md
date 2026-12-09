# LangBang exercise v1: word cards as a card game

The plan for the cards, drawn first as a mock that plays. Open `cards.html` in this folder in a
browser: it is version 3. `cards-v2.html` and `cards-v1.html` are the versions before it. Nothing
here is built in Swift yet.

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

## Decided

- **B: you earn the status.** A card starts Common and moves up as its word is answered right.
- **No clip photos on cards.** A drawing or type takes the photo's place.
- **Blur, never a flat dark layer,** behind a card that has the stage.
- **Thin edges.** The frame is 2px on a large card and 1.5px on a small one.

## Waiting on Andreas

**What the card shows in place of a photo.** Three ways, tabs in the mock. Recommended: B, a big
drawing with no panel.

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
| Common | token (`st1`) | Meeting the word | White, 2px ink frame | New |
| Rare | gem (`st2`) | 1 right answer | 2px red frame, sheen | Right once |
| Epic | star (`st3`) | 2 right answers | 2.5px rainbow frame, a band of shifting colour across the paper | Right twice |
| Legendary | crown (`st4`) | 3 right answers | Black card, 2px gold frame with a gold hairline inside it, everything printed in gold, glitter | Right 3 times |

The four icons sit in a row at the bottom of every card, the earned ones solid, so a card shows
what comes next.

![Rare, Epic, Legendary and the back](cards-statuses.jpg)

## The card

- Top row: an icon for the kind of word, the kind, and the status with its icon.
- The drawing (under A and B), with the hear button beside it. A new card's stamp is a red sticker
  in the empty corner above the hear button, clear of the text.
- The reading, the word as it was said, the meaning in bold.
- A hairline, then two rows: dictionary form, and what it means.
- Bottom row: the ladder of four status icons, the line that says what earned it, and the card's
  number in the corner.
- One small text size, 13.5pt, for everything that is not the word or the meaning. Labels are the
  second gray, values are ink.
- Padding is 18pt, the corner 22pt, the shadow one soft drop under a hairline ring.
- The back is red with the white mark and a 1px line inside its edge.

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

Drawings. Eight are drawn, as pen code in `cards-icons.js`: `w_oishii` (a face licking its lips),
`w_saikou` (a peak with a flag), `w_karaage` (a drumstick with a bite out), `w_kuukan` (a cube),
`w_taberu` (a mouth and a morsel), `w_shiomusubi` (a rice ball with salt), `w_akogare` (a heart on
a string), `w_gohan` (a steaming bowl). The order for the rest: every word shows its kind's drawing
from day one; the words that open rounds get their own first, about 30; then the rest by how often
they are said.

## What moves

Values are the mock's defaults, on its dials. Copy config gives them as JSON.

| Moment | What happens | Values |
| --- | --- | --- |
| New word | The card flies in from a deck off the bottom right, face down, spins and turns over in flight, lands with an overshoot. The stamp slams on a beat later. The clip behind it is blurred | Flight 720ms, 1 spin, stamp at flight + 140ms, blur 24px |
| Countdown | The hairline along the card's top fills. At zero, or on "Play the clip", the card shrinks and flies into the words counter, which pops and counts up. The blur clears and the clip plays | 5s, flight out 500ms, blur out 500ms |
| Right answer | The word's small card pops out of the answer, turns over once into its next status with a few bangs, a pill names it ("美味しい is Rare now. Right once"), and it flies into the level pill as "+20 EXP" | In 500ms, turn 800ms, leaves at 3.1s |
| Round end | "5 of 5 right", the round's cards dealt into a hand. If one reached Legendary this round it comes forward over a blur, turns over with a flash and a burst of gold bangs, and is stamped | 110ms apart, fan 24°, turn 900ms, burst of 28 |
| Your words | The collection deals itself into rows of three. Words not met yet lie face down in gray. A card that is touched is dealt up large over a blur of the grid | 45ms apart |
| At rest | A large card sways a few degrees, as a phone does in a hand, and the foil slides with it. A tap turns it over | Up to 8° |

The right answer stays small because the narrative asks for "a subtle on-screen pop-up" and the
check moves on by itself. The round end is the one loud moment of a round, and only when a card
reached Legendary.

Reduced motion: no flight, no spin, no sway, no burst. A card fades in where it rests, a status
change swaps the face, and the haptics and the stamp stay.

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
| Whoosh | A card flies in: a short buzz that fades over the flight, then a tap as it lands | `CHHapticEngine`, continuous, intensity 0.5 to 0 |
| Thud | A card turns over into its next status | `UIImpactFeedbackGenerator` `.heavy` |
| Tick | The stamp, a card leaving, each card of the hand | `UISelectionFeedbackGenerator` |
| Yes | A right answer, and a card going Legendary | `UINotificationFeedbackGenerator` `.success` |

## Copy

| Where | Line |
| --- | --- |
| Stamp on a new card | New word! |
| Under a new card | Ooh, a tasty one. |
| Button | Play the clip |
| After a right answer | 美味しい is Rare now. Right once |
| Round end | Round done. 5 of 5 right. Five cards moved up. Clean round. That banged. |
| A card goes Legendary | Legendary! Legendary. Look at you. Keep going |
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
- Stills of all four moments beside `cards-moments.jpg`, in light, at the same size.
- A recording of one round on a phone, with the haptics felt by hand, since no test can feel them.

## Checked in the mock, and not

Played in headless Chromium at 1180 wide and 390 wide: all three art directions through all four
moments, the countdown ending by itself, the status pill and EXP after a right answer, the
Legendary showcase and its close, four cards opened from the collection and one turned over, a dial
by keyboard, Copy config. No page errors, no sideways scroll at 390. Not checked: Safari, a real
phone's tilt and haptics, and any of it in SwiftUI.

## Versions, for the record

![Version 2 beside version 3: a new card, an Epic card, the collection](cards-v2-v3.jpg)

Version 3 (`cards.html`) is the polish pass asked for after version 2: the frame went from 4 to 5px
down to 2px, the small text became one size, a hairline splits the word from its facts, the card's
number moved to the bottom corner, the stamp became a solid sticker beside the drawing, Epic kept
its ink black, Legendary got a second gold hairline, and the shadows and the sway got smaller.

Version 2 (`cards-v2.html`) brought the earned status, the status icons, the drawings in place of
clip photos, the layered foil and the blur.

Version 1: `cards-v1.html` set three status rules side by side on cards that carried a frame from the clip:
A, status from how rare the word is; B, status earned; C, frame from the word and finish from you.
Andreas picked B. The research would have picked a form of C, for the two holes named above; the
rules in "How a card earns its status" answer them inside B.
