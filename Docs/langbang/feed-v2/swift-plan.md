# Study feed B v4 in SwiftUI: the build plan

Size: POC. It replaces how the feed looks and moves; the round's rules (`RoundPlanner`,
`FeedViewModel`'s pages, tests, round end) stay. Two children build it in parallel, each in its own
worktree and PR, with no file shared between them.

The look to match is `picker.html?v=b5` (merged; stills in `variant-b-v5.jpg`). Its defaults are the
values Andreas picked by hand on 14-12-2026, plus what he asked for after:

- No flat red fills on buttons or highlights. Buttons and the new word's block are glass: a blur of what
  is behind, faint vertical ribs, a red edge on the left and a blue edge on the right, white type with
  a sub-pixel red and blue split.
- Red and blue stay subtle everywhere, text included: one strength, `tint` 0.5, scales every red and
  blue edge, glow and streak.
- Keep the app's word card with its drawing (`WordCardFace`, `StampedDrawing`), in the dark, and add the
  spill to it. Do not invent a new card.
- The words-seen count sits at the end of the level row, not under it, so it never crowds the card's timer.
- Banger is a double tap on the clip by default.

B v4 values it started from:

```json
{ "accent": "#e60f1f", "red": "#ff4a1c", "blue": "#2f7dff", "spillLen": 70, "spillMs": 900,
  "split": 0, "glow": 10, "drip": 0.5, "hollow": false, "spillWord": true, "smear": 420,
  "spillCut": true, "cutPx": 40, "shimmer": true, "cardFace": "black", "face": "expanded",
  "caps": true, "subStyle": "chips", "tilt": 0, "selblock": true, "inset": 10, "cardR": 28,
  "depth": 2, "banger": 64, "sub": 21, "study": true, "countdown": 5, "plays": 1 }
```

## Part 1: the feed's structure (child A)

Owns `LangBang/Presentation/Feed/*`, `LangBang/Presentation/Cards/NewWordCard.swift`,
`StageCard.swift`, `WordCard.swift`, and `LangBang/DesignSystem/Tokens/*`. Touches nothing in
`DesignSystem/Effects/`.

1. **The round is a deck.** The clip is a card inset 10pt from the sides, corner 28, between the
   top bar (104pt from the top of the screen) and the bottom row (150pt from the bottom). Up to
   two cards show behind it, each 9pt lower and 4% smaller, fading. Swipe up throws the card off
   the top: it follows the finger and flies past a threshold, or springs back. Keep the page logic
   in `FeedViewModel`; replace only the paging container. A thrown card calls the same advance
   the paging did.
2. **Bottom row.** Left: your word's card in hand, 172 by 62pt: the word plus ten pips that fill
   one each time the word is heard. Tap opens the dictionary on the word. Right: a tools button
   (replay, slower, romaji and meanings, report) and Banger. Put Banger's placement behind one enum,
   `BangerPlacement { case button, doubleTap }`, default `.doubleTap`: a double tap on the clip turns
   Banger on (never off), the Bang mark (`BangArt`) pops white under the finger with a faint red and
   blue split, and a 44pt icon stays where the button was, white, with the split once on. One tap
   still pauses. `.button` is a 64pt glass circle (see "Glass" below). The clip page already tells a
   double tap from two taps.
3. **Subtitles: chips.** Each word is a chip on dark glass; the word being said turns into a white
   chip and grows 6%. The round's new word sits on a red chip. Romaji over and meaning under each
   word stay, as today. Karaoke timing as today.
4. **The dot.** When the new word is said, a red dot leaves it and flies on an arc into the next
   empty pip on your card, 680ms, leaving two trails, red (`#ff4a1c`) on one side of the path and
   blue (`#2f7dff`) on the other, each fading over 420ms. Draw it in a `Canvas` over the feed.
5. **Top bar.** One row: "Lv 4", the level bar, then "128 words seen" at the row's end. EXP
   shows as it lands (keep `LevelPill`'s behaviour, restyled flat). The count bumps when a new
   word is seen for the first time.
6. **Word card.** Keep `StageCard`, `WordCardFace` and `StampedDrawing` and how they move (dealt
   face down, lands, turns over, flies to the counter). Add a dark face (`#141415`, hairline edge,
   the drawing stamped in light ink) and make it the feed's default. Same rows as today: kind and
   status, the drawing with the hear button, reading, the word, its meaning, the facts, the status
   ladder, the timer along the top edge. The word gets the spill (part 2). The meaning sets in SF
   Expanded capitals. The blurred first clip waits behind it, as today.
7. **Glass.** One `ViewModifier`, `.spillGlass()`, for the feed's buttons (Play the clip, the check
   answers, Banger as a button, the tools button) and the new word's chip: `.ultraThinMaterial`, a
   faint rib pattern, a 1pt inner edge red on the left and blue on the right at `tint`, a top
   highlight, white label with a 0.75pt red and blue split. Pressed or on: the edges widen to 3pt.
   No red fill anywhere in the feed.
8. **Type.** Headlines, the translation on the card, the check question and the round end set in
   SF Expanded (`.fontWidth(.expanded)`), heavy, in capitals. Body text stays SF regular width.
9. Every screen stays dark.

## Part 2: the glass smear (child B)

Owns new files only: `LangBang/DesignSystem/Effects/Spill.metal`, `Spill.swift`,
`FrameGrab.swift`, and one preview screen behind a launch argument (`-spillLab`). Child A wires
it into the feed after both merge, or the parent does.

SwiftUI shaders can't sample an `AVPlayerLayer`, so the cut between clips grabs the outgoing frame
as an image first (`AVPlayerItemVideoOutput`, `copyPixelBuffer`, to a `CGImage`) and runs the
shader on that image while the next clip comes in under it.

The smear is light seen through reeded glass while it moves, not a vector streak:

- **Ribs.** The width is cut into vertical ribs (about 30 across the card). Each rib is a small
  cylindrical lens: the sample's x moves by `(fract(x * ribs) - 0.5) * refraction * p`, so the
  picture breaks into slices that each bend a little.
- **Vertical motion blur.** 24 samples along y, spread over `cutPx * p` (40pt at full), weighted
  in a triangle so the middle sample counts most.
- **Dispersion.** Red is sampled a little further down the blur and blue a little further up,
  and each rib bends red and blue by slightly different amounts, so edges split into red and blue
  the way the SPILL frame does.
- **Highlight.** A faint light line at each rib edge, scaled by `p`.
- `p` runs 0 to 1 as the outgoing card leaves (200ms) and 1 to 0 as the next one arrives (360ms).

Everything red and blue in it is scaled by `tint` (0.5). The same shader, run on `Text`, gives the word its spill: below the glyphs, each column samples
the row 78% of the way down the word and stretches it down 70pt, fading, with the ribs and
dispersion making the streaks soft and red and blue at their edges. `layerEffect` with a
`maxSampleOffset` equal to the stretch.

Reduce Motion: no smear, a cross-fade.

## Checks

- `swift test` passes (content and round engine untouched).
- `xcodebuild` builds for the simulator on the Mac's test account (`ssh mac-agent`).
- The existing feed UI tests pass, updated where the structure moved on purpose.
- Before and after stills of: word card, a clip with the new word said, a check, round end
  (`scripts/langbang-shots.sh`). Child B adds stills of the lab: the smear at `p` = 0, 0.5, 1.
- Frame rate: the smear runs at 60fps or better on the iPhone, read off Instruments or the
  `-fps` overlay if there is one. Say if it was not measured.
- Each child opens a real PR, logs it in `Docs/CHANGELOG.md`, and squash-merges once its checks
  pass on the Mac. The repo is public: no client names, no team ids, no confidential notes.
