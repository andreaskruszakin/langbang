# Card game feel for words: rarity, the reveal, the deal and the collection

Research, 09-12-2026, for making new-word cards and Your words play like a card game. It builds on
`swiftui-craft.md` (springs, the sheen, the tilt foil, custom transitions, the round-end fan) and
reads with `exercise-v1/PLAN.md` (levels, EXP, the round) and the "Fun pass" in
`exercise-v1/ONBOARDING.md` (Bang's voice, the seven haptics, the burst of small bangs).

Every claim carries its source; a number marked **(mine)** is my proposal or count, with no source.

## What I would do

### Rarity: two things on every card

1. **Rarity is fixed and true.** It comes from how common the word is in real Japanese, the
   `band` already in `words.json`. Three tiers: Common, Rare, Legendary. It never changes once a
   card exists, the way a printed card's rarity never changes.
2. **The finish is earned.** A card turns foil when a right test answer carries the word to level 4.
   That is the only way to get it. Placement and "I know this word" set level 4 without foil; those
   words earn it the first time a test asks them and the answer is right.
3. **Names sit outside rarity.** Proper nouns (`Word.kind` is name) get a plain Name card. Band 6
   today is mostly Sonic characters, a game title and a fan nickname, and "Legendary: Big the Cat"
   would teach the wrong thing about what is worth learning.

Shares from today's `words.json` **(mine, counted 09-12-2026)**: 207 words, 11 of them names.
Of the 196 others:

| Tier | Bands | Words | Share | Today's examples |
| --- | --- | --- | --- | --- |
| Common | 1 and 2 | 159 | 81% | かわいい, すごい, 大丈夫 |
| Rare | 3 and 4 | 29 | 15% | 混む, めちゃくちゃ, ついに, and also ラーメン and 寿司 |
| Legendary | 5 and 6 | 8 | 4% | 終電, 主人公, 卵かけご飯, 至高, 人形焼き, 覚醒する, 塩むすび, 一狩り |

Aim for legendary at 3 to 5% and rare at 15 to 20% of a deck of about 200 **(mine)**. At three rounds
a day (90 new words a month, the onboarding's own sum) that is three or four legendaries a month. A
Pocket set is stingier, with 6 crown and three-star cards in 286 (section 1), but nobody pays here.
The bands are hand estimates (`exercise-v1/content.md`, "A real frequency list should replace them"),
and ラーメン and 寿司 sitting in band 3 shows why rarity cannot ship on them. When a real list arrives, set
the thresholds once so the deck lands near those shares, then freeze them.

The round picks new words lowest band first (`PLAN.md`, "One round"), so legendary cards arrive
late, after the commons, the way a chase card turns up after a lot of packs. Nothing in code is
random; the surprise comes from which clip brings which word.

The best card in the game is a Legendary in foil. Rarity marks are one, two and three small bangs in
the corner (the `lv1` to `lv3` glyphs already drawn for onboarding), so a tier reads by shape as well
as by colour.

### The reveal, beat by beat (all values mine)

No source gives beat durations for a card reveal, and I could not time footage here (see "Could not
open"). These values start from Apple's spring guidance and the onboarding's existing motion, and
belong on dials in the mock before anything is built.

| Beat | Common | Rare | Legendary |
| --- | --- | --- | --- |
| 1. Arrive face down | Drops in on an arc from the top right, 6° turn settling to 0; spring 0.35 s, bounce 0.15 | Same | Same |
| 2. Anticipation | None | Back face shows an edge glow in the rare tint for 250 ms | Back glows, card trembles ±1.5° at about 10 Hz and breathes 1.00 to 1.03; waits for a tap or a swipe, flips by itself after 3 s |
| 3. The turn | 180° on Y in 260 ms, ease in and out, face swaps at 90° | 300 ms | 220 ms: fast, because the wait was the build-up |
| 4. The flash | None | One sheen pass, 450 ms (the planned sheen) | White wash on the card, 60 ms in, 250 ms out; 24 small bangs thrown (the onboarding burst); foil comes on and follows tilt |
| 5. Settle | 1.02 to 1.00, spring 0.3 s, bounce 0.15 | 1.05 to 1.00, spring 0.35 s, bounce 0.25 | 1.12 to 1.00, spring 0.5 s, bounce 0.3 |
| 6. Words | Stamp "New word!" | Stamp "Rare word", line "Rare in real Japanese" | Stamp "Legendary" 120 ms after the settle; Bang says one line |
| Haptics | Tick at the face swap | Thud at the face swap | Rise while it waits (0.2 to 0.8), Thud at the swap, Yes 80 ms later |
| Total, to the countdown | about 0.7 s | about 1.1 s | about 1.9 s plus the wait |

The card's 5-second countdown starts after the settle. The level-4 foil upgrade, shown on the round
end, is the same shape as a Rare reveal on a card already face up: it lifts, trembles 300 ms, and the
foil sweeps across in 600 ms with a Thud. One loud moment per round: if a round has a legendary,
nothing else in it gets the burst.

With no sound, four things carry the reveal: time (the wait before the turn), the hand (a haptic
that climbs, then lands), light (the glow before and the flash after), and words (the stamp and Bang's
line). Under reduced motion the face cross-fades, nothing trembles or flies, and the haptics and the
stamp stay.

### Five rules that keep it honest

1. **Rarity tells the truth about the word.** It comes from frequency, never from luck, money or
   time in the app.
2. **Rewards come from recall.** Foil, EXP and the loud moments follow a right answer or a counted
   clip, never opening the app, a streak or a timer.
3. **Nothing is taken away.** A card and its foil stay once earned, even when a wrong answer drops the
   word from level 4 to 2. The card shows it needs a refresh; it never loses its finish.
4. **Every reward says what you did.** "Right again after 9 days" beats a bare "+20". Feedback that
   informs raises interest; rewards that feel like payment for showing up lower it (section 5).
5. **No chance, no purchase, no pressure.** No random drops, no packs, nothing sold that changes a
   card, no countdown that threatens a loss, no leaderboard.

## 1. What rarity should mean

### Four models

**Rarity fixed per card (Pokemon TCG, Pokemon TCG Pocket).** Pocket has diamond tiers one to four,
stars one to three and a crown; Dexerto lists a one-star card at 12.6% per standard pack and a
crown at 0.2%, though the same page also quotes 0.053% for the crown's last slot, so read the
numbers as orders of magnitude
(https://dexerto.com/pokemon/pokemon-tcg-pocket-card-rarities-explained-2976533). Genetic Apex, the
first set, has 286 cards (226 numbered, 60 secret), three crown and three three-star cards, 2% of
the set **(my division)**, read through search excerpts of
https://bulbapedia.bulbagarden.net/wiki/Genetic_Apex_(TCG_Pocket), which blocked a direct fetch. The
same Pokemon is printed at several rarities (Charizard ex at four diamonds, 036/226, and as a crown
card, 284/226, same source). The company's own line: "We want them to think of these cards as their
personal treasures" (https://corporate.pokemon.co.jp/en/topics/detail/133.html).
- What the player feels: a rare card is rare for everyone, so it means something to show it.
- What breaks when copied badly: tie rarity to a random drop and sell the drops, and you have a loot
  box (section 6). In a learning app, a random rarity attaches the thrill to luck instead of to the
  word.

**Rarity as an upgrade the player earns (Marvel Snap).** Seven tiers from Common to Infinity.
Each costs card-specific Boosters and shared Credits, from 5 and 25 for Uncommon to 50 and 500 for
Infinity, and adds to Collection Level (+1 for Uncommon up to +8 for Ultra), which unlocks new cards
(https://marvelsnap.com/?p=90082). The look changes in steps: "the character frame break, parallax,
start animating and have extra visual effects, have a shiny logo, and animated Border"
(https://marvelsnap.helpshift.com/hc/en/3-marvel-snap/faq/34-what-does-upgrading-a-card-do). It is
cosmetic only. Splitting an Infinity card earns a finish and a flare from a pool, and Mastery
caches hand out finishes with published odds per Mastery level (same official page), so chance
comes back in at the top.
- What the player feels: every card has a path, so a card you own keeps paying out.
- What breaks when copied badly: every card can reach the top tier, so the top tier stops being
  special; the climb becomes a currency grind. Copied onto words it fails twice. Placement puts many
  words at level 4 in one go, so "legendary by mastery" would flood the deck on day one. And a wrong
  answer drops level 4 to level 2, so a legendary could be taken away, which is loss framing.

**Editions layered on a card (Balatro).** Foil adds +50 chips, Holographic +10 Mult, Polychrome
x1.5 Mult, Negative one more Joker slot
(https://gameranx.com/features/id/495237/article/balatro-complete-card-modifier-guide/). Shop odds
from the modding API's defaults: a 4% base chance of an edition, weighted foil 20, holographic 14,
polychrome 3, negative 3; treat as approximate
(https://github-wiki-see.page/m/Breezebuilder/Steamodded-Wiki/wiki/SMODS.Edition).
- What the player feels: the same joker can be ordinary or special, and the special one looks it.
- What breaks when copied badly: an edition rolled at random is a slot machine. Copied well, it is a
  second axis that sits on top of the card's identity, which is the finish above.

**A look tied to a real property (CapWords, WaniKani).** CapWords turns a photo of a real object
into a sticker. It won the 2025 Apple Design Award for Delight and Fun "due in large part to the
moment when a photo becomes a sticker"; behind it, the steps are capture, remove background, confirm,
display, and a micro-animation hides the wait for the API
(https://developer.apple.com/articles/capwords). WaniKani names nine review stages in five groups,
Apprentice, Guru, Master, Enlightened and Burned, with four months from Enlightened to Burned
(https://knowledge.wanikani.com/wanikani/srs-stages/). A wrong answer rolls an item back, and
learners call it harsh ("Isn't it a bit cruel to go from Guru to Apprentice as soon as you get wrong
a single time?", https://community.wanikani.com/t/from-guru-to-apprentice/18461).
- What the player feels: the card is about the thing itself, so collecting it is learning it.
- What breaks when copied badly: a status that drops on one miss feels like a punishment, so status
  that can fall needs softer copy than status that only rises.

### Why frequency for words

It is true, it is fixed, and it needs no randomness from the app: the clip decides which word turns
up. Mastery is already shown by the four pips and "Level 3 of 4", so a mastery rarity would say the
same thing twice. The risk is that legendary comes to mean obscure. Three guards: names stay out,
the reveal line says what the tier means ("Rare in real Japanese"), and the order rule means
legendaries come after the commons that make up most of real speech.

## 2. The reveal

What the sources say, and what each reveal does with no sound:

- **Pokemon TCG Pocket, opening a pack.** You swipe a finger across the top of the pack and "the
  sensation of opening the physical package is realistically re-created in sound and vibration"
  (https://corporate.pokemon.co.jp/en/topics/detail/133.html). Players read cues before the cards
  show: light from the pack and a cracking sound on a guaranteed animation, and a glowing frame
  that may mean a rare card (https://gamewith.net/pokemon-tcg-pocket/49002, read through search
  excerpts). Cards come one at a
  time and the opening can't be skipped, which a reviewer credits for "more memorable and fulfilling
  moments" (https://gamesradar.com/games/pokemon/pokemon-tcg-pocket-understands-the-fun-of-collecting-cards-more-than-any-other-digital-card-game).
  Muted, the swipe and the vibration remain; GameWith notes the cracking sound is easy to miss on a
  muted phone.
- **Hearthstone, turning cards.** Face-down cards above common glow on hover before you turn them:
  blue for rare, purple for epic, orange for legendary, nothing for common. Each card is turned on
  its own, and a card you did not own gets a blue border and "NEW!" (https://hearthstone.wiki.gg/wiki/Card_pack,
  read through search excerpts). The glow is anticipation you can see: you know a legendary is coming
  before the turn, and the turn becomes the payoff.
- **Marvel Snap, an upgrade.** The upgrade happens on a card you already hold, and each tier adds a
  visible layer (frame break, then 3D, then animation, then a shiny logo). I found no official timing.
- **Duolingo, a streak celebration.** A new animation after extending a streak raised the share of
  new learners still active seven days later by 1.7%
  (https://blog.duolingo.com/how-duolingo-streak-builds-habit/). That is evidence that a celebration
  changes behaviour. What it measures is who came back a week later.

Taken together **(mine)**: tell the player the tier before the turn, make the player do the turn on
the rare ones, keep commons short enough that nobody wants to skip them, and pay off with light and a
haptic at the moment the face shows. The beat table at the top follows that.

For the spring values: Apple says a bounce around 15% "doesn't feel very bouncy" and around 30% is
noticeably bouncy, and demonstrates a 0.6 s, 0.2 bounce spring
(https://developer.apple.com/videos/play/wwdc2023/10158/). The table uses 0.15 for commons and 0.3
only for the legendary settle.

## 3. The deal

The clearest open source on physical-feeling cards is Mix and Jam's Balatro-Feel, MIT, 740 stars,
last pushed 10-04-2025 (https://github.com/mixandjam/Balatro-Feel). Its values, from
`Assets/Scripts/CardVisual.cs`:

- The visual card trails the card's real position (follow speed 30) and leans into its own movement:
  rotation is the velocity times 20, smoothed, clamped to ±60°. A card that moves fast tips.
- At rest every card sways on a sine with an offset per card index (auto tilt 30 at full, 0.2 of it
  while hovered), so a hand never sits dead still.
- Hover scales to 1.15, a press to 1.25, both in 0.15 s with an ease that overshoots (`OutBack`).
  Hover adds a 5° punch rotation; a swap punches 30° with 5 wobbles.
- On press the shadow moves 20 units further away, so the card reads as lifted.
- The hand's curve: cards rotate by their place in the hand (rotation influence 10), and rise along
  a curve only once there are five or more.

Pocket's battle hand is "fanned out in front of you as if in your hand" and a card is "pulled out
and upwards to be placed" (https://ixd.prattsi.org/2025/09/design-critique-pokemon-tcg-pocket-android-app/).

For us **(mine)**: a new-word card enters on an arc, x on a straight line and y easing out to a peak
40 pt above the rest point, turning from -12° to 0. Several cards (the round-end fan) deal 70 ms apart,
each landing with bounce 0.2. The fan spreads 4° per card, at most 15° either side, from a hinge well
below the cards. A moving card wears Cheval's float shadow and drops to the card shadow on landing.
Drag tips the card toward the motion, capped at 8°: the Balatro lean, sized for a phone.

## 4. The collection

What pulls people back:

- **Sets small enough to finish.** Pocket's first set had 294 cards with variants, and "each time a
  new card is collected a spot on the total card list for a set is filled out"; splitting the pool
  into sets "makes the task of collecting each of the cards more palatable and achievable" (GamesRadar,
  above). Cards can be organised "into collection files"
  (https://corporate.pokemon.co.jp/en/topics/detail/133.html).
- **A head start.** In a car wash field test, cards needing eight stamps were redeemed 19% of the
  time; cards with ten spaces and two pre-stamped were redeemed 34% of the time, same eight purchases
  (Nunes and Drèze 2006, https://doi.org/10.1086/500480, figures from
  https://www.changingminds.org/explanations/theories/endowed_progress.htm; the paper is paywalled).
- **New is marked.** Hearthstone flags cards you did not own with a border and "NEW!" (above).
- **The collection itself grows a level.** Snap's upgrades raise Collection Level, which unlocks new
  cards (official FAQ, above).

For us **(mine)**:

- **A set is a clip.** Finishing "Every word in this clip" means you can follow that clip, so
  completing a set is learning. Topic sets (Food, City, Travel) come second. Sets closest to done
  show first, so the head start works for the learner.
- **Silhouettes are the words a set still lacks**, face down with their rarity marks and the frame
  of the clip that holds them, so an empty slot points at something to watch.
- **Counts name what they count**: "7 of 9 words in this clip", never a bare "7/9".
- **A showcase** of three pinned cards on top, Legendary foil by default, and sorting by newest,
  rarity, level and clip beside the filters that exist.

It turns into a spreadsheet when every card has the same size and weight, the filters come before the
cards, counts have no goal, the art is gone, and two hundred grey slots show up front. The grid of
three columns with real card faces is the right base; rarity, foil and sets break up the sameness.

## 5. Reward that helps learning

The evidence:

- **Recall is what builds memory.** In a Swahili vocabulary study, once a word had been recalled,
  more study did nothing for recall a week later, and more testing helped a lot; learners' own
  predictions did not track their results (Karpicke and Roediger 2008,
  https://pubmed.ncbi.nlm.nih.gov/18276894/).
- **Rewards can undermine interest, and feedback can raise it.** Across 128 studies,
  engagement-contingent rewards cut later free-choice interest (d = -0.40), completion-contingent
  (d = -0.36) and performance-contingent (d = -0.28); positive feedback raised free-choice behaviour
  (d = 0.33) and self-reported interest (d = 0.31) (Deci, Koestner and Ryan 1999,
  https://pubmed.ncbi.nlm.nih.gov/10589297/).
- **Gamification helps a little, and design decides which way.** A meta-analysis found small positive
  effects on cognitive (g = .49), motivational (g = .36) and behavioural (g = .25) outcomes; only the
  cognitive effect held up in the more rigorous studies (Sailer and Homner 2020,
  https://doi.org/10.1007/s10648-019-09498-w). A semester with badges, a leaderboard and coins left
  students less motivated and with lower final exam scores, through lower intrinsic motivation
  (Hanus and Fox 2015, https://doi.org/10.1016/j.compedu.2014.08.019).
- **Reward helps memory most where the material is dull.** Money improved recall only after a delay,
  and only for questions people found uninteresting (Murayama and Kuhbandner 2011,
  https://centaur.reading.ac.uk/34337/).
- **Uncertain rewards: promising in the lab, flat in the classroom.** A reward-based model predicted
  recall in a learning game (Howard-Jones and others 2011,
  https://www.bndu.ox.ac.uk/papers/toward-science-learning-games), but the Sci-napse school trial of
  uncertain rewards found pupils made slightly less progress than comparison classes, not
  statistically significant (https://www.york.ac.uk/healthsciences/research/trials/ytutrialsandstudies/archive/sci-napse).
- **What Duolingo publishes is about coming back.** A 7-day streak makes a learner 2.4 times more
  likely to use the app the next day (https://blog.duolingo.com/how-duolingo-streak-builds-habit/);
  separating the streak from the daily XP goal raised day-14 retention 3.3%
  (https://blog.duolingo.com/improving-the-streak/). None of it measures words remembered.
- **Where it goes wrong.** A study of Duolingo's forums describes "gamification misuse": learners
  fixed on leagues and XP lose focus on learning (https://doi.org/10.1145/3491140.3528274). Players
  repeat easy lessons to farm XP, and Duolingo says it takes "steps to reduce XP exploitation"
  (https://kotaku.com/duolingo-app-cheats-hacks-leagues-xp-why-duohacker-1850506482, read through
  search excerpts).

The rules that keep the reward on the act of learning **(mine, from the above)**:

1. The big moments follow a right answer in a test: the foil, the level-up pop, the burst. A first
   sight of a word gets the reveal, and the reveal is tied to the word, not to the session.
2. Nothing pays for time in the app, for opening it, or for a streak.
3. The reward names the act ("Right again after 9 days") so it reads as feedback on what you did.
4. A word that is easy to farm pays less: a word already at level 4 gives its test EXP, never a
   second foil or another loud moment.
5. No ranking against other people. Progress compares you with yourself.
6. The surprise lives in the content (which word, which clip). Odds never decide what you earn.

## 6. What to stay away from

- **Streak guilt.** Mobbin's study of 859 streak designs describes the late-night owl with "13
  minutes before your streak resets", and argues that streaks run on loss aversion
  (https://mobbin.com/blog/streaks-are-about-losing-a-study-of-859-streak-designs). Habit research
  says the fear is misplaced: among 96 people building a daily habit, missing one day did not
  significantly set back forming it (Lally and others, https://doi.org/10.1002/ejsp.674, through the
  UCL press release's search excerpts). If the flame stays, a missed day costs nothing visible.
- **Loss framing.** Copy and motion that show something being taken: a card fading, a foil peeling,
  a level shown in red as it falls. Rule 3 above covers it.
- **Fake scarcity and fake urgency.** "Only 2 left", "Ends in 10:00" when nothing ends
  (https://www.deceptive.design/types; FTC staff report, September 2022,
  https://www.ftc.gov/system/files/ftc_gov/pdf/P214800%20Dark%20Patterns%20Report%209.14.2022%20-%20FINAL.pdf).
  A limited-time card would be exactly this. Every card stays catchable forever.
- **Confirmshaming and nagging.** Guilt in a "No thanks" button, repeated asks after a no (same
  source). Bang can tease, never shame.
- **Apple's rules.** 3.1.1: "Apps offering 'loot boxes' or other mechanisms that provide randomized
  virtual items for purchase must disclose the odds of receiving each type of item to customers prior
  to purchase." 5.6: apps "should never prey on users or attempt to rip off customers, trick them
  into making unwanted purchases ... or engage in any other manipulative practices"
  (https://developer.apple.com/app-store/review/guidelines/). The age rating questionnaire's
  Chance-Based Activities step rates loot boxes, "Virtual containers that provide players with
  randomized virtual items for purchase", at 13+
  (https://developer.apple.com/help/app-store-connect/reference/age-ratings). With no purchase and no
  randomness, the answers are No for loot boxes and None for simulated gambling. Contests covers
  competing "with one another for rankings, rewards, or the achievement of personal goals"; with no
  ranking, None fits, but reread it before submitting. Never sell or roll anything that changes a card.

## 7. SwiftUI: what the first research did not cover

**A turn with a correct back face.** SwiftUI has no back-face hiding, so build two faces in a
`ZStack`, pre-rotate the back by 180° so its text does not read mirrored, and swap which one shows
when the animated angle crosses 90°. The swap has to read the animated value, so drive it from an
`Animatable` modifier or a `GeometryEffect` whose `animatableData` is the angle; a swap on the state
flag happens at the start or end of the turn, never at 90°
(https://swiftui-lab.com/?p=834, https://developer.apple.com/forums/thread/697845). The hidden face
can still take taps (https://developer.apple.com/forums/thread/708512), so give the face that is not
showing `.allowsHitTesting(false)`. A sketch **(mine)**:

```swift
struct CardTurn: ViewModifier, Animatable {
    var angle: Double // 0 shows the back, 180 the face
    var animatableData: Double { get { angle } set { angle = newValue } }
    func body(content: Content) -> some View {
        content
            .environment(\.cardFaceUp, angle >= 90)
            .rotation3DEffect(.degrees(angle), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
    }
}
// The card shows its back while !cardFaceUp, and its face (pre-rotated 180° on Y) while cardFaceUp.
```

**Dealing with `matchedGeometryEffect`.** It links "Both the `position` and `size` properties" and
nothing else (https://developer.apple.com/documentation/swiftui/matchedgeometryproperties): rotation,
shadow and opacity are yours to animate. Only one view in a group may be the source at a time; with
more, "results are undefined", and the modifier "only arranges for the geometry of the views to be
linked, not their rendering"
(https://developer.apple.com/documentation/swiftui/view/matchedgeometryeffect(id:in:properties:anchor:issource:)).
Insert the destination and remove the origin in the same transaction. For a card going into Your
words, use it, or the zoom transition the first research covered. For a fan, a custom `Layout`
animates by itself when its inputs change and is simpler **(mine)**.

**A fanned hand.** `rotationEffect(_:anchor:)` with an anchor well below the card, such as
`UnitPoint(x: 0.5, y: 3)`, makes every card pivot on one hinge **(mine)**. Apply the rotation before
the offset, or the card travels a different path
(https://www.hackingwithswift.com/forums/100-days-of-swiftui/project-17-can-t-wrap-my-head-around-the-order-of-rotationeffect-and-offset/28330/28332).
A `Fan` layout that derives the arc radius from the width and the spread is in a gist with no licence,
so learn from it and write our own (https://gist.github.com/ryangittings/adea88a16e7bbecf1ad616adf0e7cfca).

**Drag to throw.** `DragGesture.Value.velocity` gives the current speed in points per second, and
`predictedEndTranslation` says where the drag would end (https://developer.apple.com/documentation/swiftui/draggesture/value/velocity,
https://developer.apple.com/documentation/swiftui/draggesture/value/predictedendtranslation). Decide
the destination from the prediction, then hand the speed to the spring.
`interpolatingSpring(duration:bounce:initialVelocity:)` takes the velocity as a fraction of the
distance to travel, so divide the finger's speed by the distance first
(https://developer.apple.com/documentation/swiftui/animation/interpolatingspring(duration:bounce:initialvelocity:)).
A forum report found that `.speed(_:)` on a spring broke when a new drag began mid-flight
(https://developer.apple.com/forums/thread/734469), so leave `.speed` off springs driven by a finger.

**A finish per rarity, and the licences.** Common: no finish. Rare: the sheen pass. Legendary and
any foil card: the tilt foil from the first research **(mine)**. New licence checks, 09-12-2026:
Sticker's two shaders (`FoilShader.metal`, `ReflectionShader.metal`) carry their author's own header
("Created by Benjamin Pisano on 31/10/2024") and no "Based on" line, under MIT
(https://github.com/bpisano/Sticker), so it does not share ShaderKit's GPL question. Metallurgy is MIT
but last pushed 22-07-2023 and has no foil (https://github.com/raphaelsalaja/metallurgy). Balatro-Feel
is MIT (above), so its motion values can be borrowed with the notice; its shaders are written for
Unity and need porting anyway.

## Could not open

- "Choreographed Emotion: how to create a legendary card pack opening" (N3TWORK), the one article
  that promised reveal beats: Medium blocked the fetch
  (https://medium.com/n3twork/choreographed-emotion-6-steps-to-a-great-card-reveal-ux-a6e6bb8487dd).
- Footage of reveals: no video tool here, so I timed nothing, and the beat table is my proposal.
  Timing Pocket, Snap and Clash Royale frame by frame is the next step. No source describes Clash
  Royale's chest reveal at all, so it is missing from section 2.
- GDC talks, video only, not watched: "Hearthstone: How to Create an Immersive User Interface"
  (Derek Sakamoto, 2015, https://gdcvault.com/play/1022036/Hearthstone-How-to-Create-an) and "Juice
  It or Lose It" (Jonasson and Purho, 2012, https://gdcvault.com/play/1016487/).
- Bulbapedia's Genetic Apex list and hearthstone.wiki.gg returned a Cloudflare challenge; the set
  size, the crown count and Hearthstone's glow colours come from search excerpts of those pages.
- Empty or blocked fetches: the Gamerbraves interview with the Pocket developers, Attack of the
  Fanboy's Snap tiers, Kotaku's Pocket and Duolingo pieces (used only through search excerpts),
  Aftermath's Duolingo piece (paywall), the Duolingo fandom wiki on Legendary levels.
- Full texts behind paywalls: Nunes and Drèze 2006, Hanus and Fox 2015, Lally and others 2010.
  Their numbers come from abstracts, press releases or summaries, each linked where used.
- No posts on X were needed or opened.
