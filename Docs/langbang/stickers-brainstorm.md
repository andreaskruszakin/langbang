# Stickers and awards

Status: built 08-12-2026 in direction A (die-cut vinyl), see "What got built" at the end.

Andreas, about the "¡5! clips in a row" stamp: "make couple custom stickers for each stuff in the row so
dopamine its going high ... maybe like some awards". The old stamp was a dark translucent box with
white text over the video. It read like a system alert, and every milestone looked the same.

## What other apps do

- **Duolingo** sizes the celebration to the moment: a small cheer for a right answer, a full screen
  for a finished lesson or a streak milestone. The big ones are rare, so they still land.
- **Apple Fitness awards** give every award its own shape and its own colour, so the collection is
  worth looking at. Locked awards show as flat outlines of the same shape, which tells you what is
  coming without spoiling it.
- **AllTrails park stamps** (Mobbin): each park is a different silhouette. Earned ones are in full
  colour, the rest are faded versions of the same shape. A stranger reads "1 of 63" at a glance.
- **Cal AI, Discord, Stoic** (Mobbin) stop everything with a full-screen badge modal and a Share
  button. That works in a habit app between tasks. In a feed it would stop the clip, so LangBang
  slaps the sticker on the video and lets it leave on its own.
- **BeReal** shows a small "On time" style mark on the post itself: a reward that lives on the
  thing you made, which is where a sticker belongs too.
- **TunnelVision** (vendored) has `StreakBadge` and `RankBadgeView`: plain capsules. Nothing to
  borrow for the look, but it confirms the quiet ground the stickers sit on.

What we take: one shape per moment, size matched to the moment, outlines for what is locked, and
no modal.

## The stickers

Every sticker is a die-cut shape with a thick white border and a small tilt of its own, drawn in code
so it stays sharp at any size. The material is glossy red vinyl with one shine sweep, or white paper
with a red mark for the two "stamp" moments.

LangBang teaches more than Japanese (Andreas, 08-12-2026: "this app is not only for japense btw"),
so the marks are numbers, the ¡! bang and drawn symbols. No kanji, no words in one language. The
first round used 連続, 済, 初 and friends; they are gone.

| Moment | Name | Line under it | Shape and mark | How it lands |
|---|---|---|---|---|
| 5 clips in a row | Warmed up | 5 clips in a row | Red bang burst, ¡5! | Slaps down from 1.5x on the picked spring, one shine sweep, a small burst, the save thump |
| 10 clips in a row | On a roll | 10 clips without stopping | Red rounded tab, ¡10! | Same slap from the other side |
| 25 clips in a row | Can't stop | 25 in a row. Your thumb is fine, right? | Wide red starburst, ¡25! | From 1.8x with a bigger overshoot, the edge flush, the catch buzz |
| Daily goal | Today's done | Goal reached. The rest is extra | White paper square, a red finish flag | Drops like a stamp and squashes once |
| First save | First bang | Your first saved word. It comes back later | The icon itself: ¡ and ! cut as one piece | Peels on from its top corner |
| First catch | Caught one | You knew it without help | White paper circle, a stamped ring and check | Slap, the catch buzz |
| 3 days in a row | Not a quitter | 3 days in a row. This is where it sticks | Red luggage tag with an eyelet, 3 over "days" | Slap after the day banner, the streak buzz |
| 7 days in a row | A whole week | 7 days in a row | Red seven-point star, 7 | Big slap after the day banner, edge flush, streak buzz |
| First word said out loud | First words | You said a word out loud to Bang | Red speech bubble, a waveform | Slap, the save thump |

Clips in a row past 25 keep landing every fifth clip in the 25 design with the real count (¡30!,
¡35!), so the feed keeps paying out. Clips in a row and the daily goal land every time; the rest
land once, ever. Each one goes on the shelf the first time.

## The shelf

On the Saved tab, under the stats: "Your stickers, 3 of 9". A row you can scroll sideways, each
sticker at 72pt with its name under it.

- Earned: full colour, its own tilt, the date you got it for VoiceOver.
- Locked: the same silhouette as a dashed outline in the second gray, name shown, so you know what
  to go for. No question marks; the name is the hint.

Red rule: red is for reward moments. The shelf is the one surface at rest where red stays, because
each red piece on it is a reward already earned. Everything locked is gray.

## Three directions (the live picker)

- **A: Die-cut vinyl.** Glossy red, thick white border, a shine band, a soft contact shadow.
- **B: Hanko on paper.** White paper, red ink seal, no gloss. Calm; on a bright clip it reads as a label.
- **C: Puffy.** Inflated, big highlight, deep shadow. Drifts toward a kids' app.

Andreas picked A and tuned it: size 153, tilt 1, border 5, gloss 0.8, spring stiffness 280 and
damping 19. Those values are in `Sticker` and `CelebrationStamp.Arrival`. B lives on as the white
paper stickers for the goal and the catch.

## What got built

All nine stickers, the shelf, launch flags for stills (`-sticker`, `-count`, `-seedAwards`) and a UI
test. First words is drawn and sits on the shelf, but nothing earns it yet: the Talk tab belongs to
another session, and it needs one call, `app.earn(.firstWords)`, when the first user transcript
arrives.
