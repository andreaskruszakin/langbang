# Changelog

## 16-12-2026

- Re-recorded the [first です round](../exports/langbang-first-word-iphone.mp4).
  `WalkthroughRecording.testFirstWord` gives the deck time to play without repeated
  accessibility queries. `scripts/check-preview.sh` detected 33 holds of at least
  250 ms during playback in the old edit and none in the new phone and widescreen cuts.
- The README and [gallery](langbang/0.2.0/README.md) now lead with the
  [first word through the first quiz](../exports/langbang-first-word-73s-iphone.mp4).
  The 73-second take keeps every clip in order so the viewer can follow です from the
  first card to the answer. The shorter edit stays in the gallery.
- The README opens with a [23-second feed preview](../exports/langbang-feed-23s-iphone.mp4)
  and a [widescreen copy](../exports/langbang-feed-23s.mp4). Both start in Watch and
  follow です into the quiz so reviewers can see the new feed without installing the beta.

## 15-12-2026

- [What I missed in the hiring assignment](langbang/hiring-retrospective.md) links
  Jannik's feedback to the decisions behind the feed. The README points to the four-day plan
  I'd use next time to keep the exercise focused.
- [LangBang 0.2.0 walkthrough](langbang/0.2.0/README.md). The README now links to both
  chaptered recordings in `exports/`, 36 screenshots and nine slow-motion GIFs.
  `WalkthroughRecording.testFullRun` follows です into the second round, visits the cards
  through progress and ends with Reset. `scripts/langbang-walkthrough.sh` stops on failed
  takes and uses the simulator's presentation timestamps so Welcome stays in the film.
- [Reset progress starts at Welcome](langbang/feed-v2/recall/README.md#reset-progress).
  `AppModel` and `OnboardingView` drop the shortcut to the level picker.
  `ProgressSettingsUITests` now checks Settings → Reset → Welcome → language → level.
- [The comeback](langbang/feed-v2/comeback/README.md). `RoundPlanner` mixes five examples with five
  reviews when possible. `SubtitleLine` brings two cards together as the speaker says both
  words. `TestPage` waits until the answer to acknowledge a familiar word.
- `LearnerState` counts a word as recalled after a correct answer. Placement and names no
  longer inflate the totals. `FeedView` and `ProgressSheet` open Your cards over the paused
  clip. `RootView` puts Watch, Talk and Settings along the bottom.
- [One bar for EXP](langbang/feed-v2/refracted-light/README.md#one-bar-for-exp).
  `DailyRounds` in `ProgressViews.swift` replaces the second bar with a count and a check
  when you meet your goal. `FrostTrack` and `railLight` blend the sticker colours across
  one lens. `scripts/check-frost.py` catches hard stripes and light beyond the earned fill.
- [A v2: one button beside the word](langbang/feed-v2/clip-controls/README.md#one-button-beside-the-word).
  `HandRow` gives the dots both old tap areas and the gap between them. `ClipTools` now
  shows Like beside Share and Report. Double-tapping still likes a clip. `StudyBar` moves
  the ticket cuts with the selected tab. `CoreLoopUITests` taps both ends of the button,
  undoes a like and checks playback after switching tabs.
- [B: streak beside the word count](langbang/feed-v2/refracted-light/README.md#b-streak-beside-the-word-count).
  `FeedTopBar` puts a day count and flame beside Words. `Deck` holds the paused clip in
  the swipe glass while `ProgressSheet` opens. `KnowStats` shows the EXP left to the next level.
  `ProgressSettingsUITests` checks the trip through the calendar and back to the clip.
- `OnboardingTopBar` fills the gap between Back and the flame again. `BuildingStep` returns
  to 198 points. Both keep the feed's three-point thickness. `frostRail` and `frostFragments`
  share the dot's warm and cool edges. `scripts/check-frost.py` checks their order and the track sizes.
- `LangBang.xcodeproj` sets the app and test targets to 0.2.0 for the revised study feed.
- `OnboardingTopBar`, `BuildingStep` and `FeedTopBar` share `LBLayout` measurements.
  `frostRail` in `Refraction.metal` bends the light across the fill as each step lands.
  The [two headers](langbang/feed-v2/refracted-light/README.md#progress-in-020) now show the same size bar.
- `SubtitleLine` inverts `RefractedDot` on the white chip so the new word stays marked
  while the speaker says it. `scripts/check-frost.py progress` checks both inks and bar sizes.
- `DotFlightLayer` in `DotFlight.swift` sends one tapered trail through the flying dot's
  `refractedMark` shader. The light fades along the arc without the bright joins between
  the old red and blue strokes. `scripts/check-frost.py trail` checks the
  [white centre and both edges](langbang/feed-v2/spoken-words/README.md#the-dot-leaves-a-trail-of-light).
- `WordPanel` in `SpokenWordPreview.swift` expands `DictionaryEntry` inside the paused
  clip. `ClipPage` waits for the paper to reach the subtitle before resuming playback.
  `scripts/check-word-return.py` catches the [blank white chip](langbang/feed-v2/spoken-words/README.md#b-v2-the-dictionary-stays-inside-the-clip) in the old close.
  `DictionarySheet` and `DictionaryFigures` keep the dark palette outside the feed.
  `AppModel` and `DayStartBanner` keep the header clear. `DictionaryUITests` taps
  both ends of a three-line entry and `WalkthroughRecording` closes it with Done.
- `Deck` in `FeedView.swift` brings the previous speaker back through the glass.
  `FeedViewModel` keeps the learner's place so a replay can't add a dot, EXP or a view,
  or put another copy of a skipped clip in the queue. `CoreLoopUITests` covers the return.
- `RefractedDot` in `DotFlight.swift` gives `SubtitleLine`, the flying dot and each earned
  slot in `HandCard` the Like star's split light. `LBFeed.dotTrail` shortens the streak behind it.
- `FeedView`, `ClipTools`, `ClipPage` and `WordExpansion` use `LBFeed.panelInset` and
  `panelShape` so the menu, Report and word preview [fit inside the front card](langbang/feed-v2/clip-controls/README.md#panels-inside-the-front-card).
  `scripts/check-clip-panels.py` checks the gaps and curves on simulator stills.
- `BangPopView` now shows the Like button's star. `refractedMark` in `Bang.swift` scales
  the light split in `Refraction.metal` so the small star stays legible on both button colours.
- `ClipTools` replaces `ToolsMenu` and `MoreSheet` with [one menu under the dots](langbang/feed-v2/clip-controls/README.md).
  `FeedViewModel` pauses the clip while the controls are open. `ClipPlayer` keeps
  the playhead when speed changes. Topics stays in Settings.
- `ClipPage` and `FrostBurst` use `refractedMark` in `Bang.swift`. Liking a clip
  with the button or a double tap shows the same glass mark once. `CoreLoopUITests`
  covers both gestures, undo, the new menu and a report on a paused clip.
- `Deck` in `FeedView.swift` keeps the next `ClipPage` and `PlayerLayerView` mounted.
  `ClipPlayer` and `FeedViewModel` skip the fresh player's redundant seek. `SubtitleLine`
  tracks only the active word's position. `CoreLoopUITests` caught the old 127 ms wait
  after a swipe and checks three consecutive handoffs.
- `Refraction.h` and `Refraction.metal` bring the swipe's split light to `FrostTrack`,
  `BangFigure`, `TalkBang` and `Sticker`. `FrostBurst` scatters the mark's strokes and
  dots at impact. `render-icon.mjs` freezes that light in the icon and launch art.
  `check-frost.py` follows the crest through the model. The [button audit and comparisons](langbang/feed-v2/refracted-light/README.md)
  cover the four actions repeated inside More.
- `SubtitleLine` gives `ClipPage` the position of each word. `SpokenWordPreview` opens
  there so the picture stays still. Swipe sideways to read nearby words or down to
  return. `FeedView` keeps flying dots off the open card.
  `Token.previewNote` in `Content.swift` carries six short explanations from
  `content/real.source.json` into the rice ball clip in `clips.json`. `CoreLoopUITests`
  checks both gestures, the visible speaker and whether playback resumes.
- `ClipPage` and `FeedViewModel` pause on a tapped subtitle. `SpokenWordPreview` shows
  the form the speaker used, with pronunciation and meaning. Full dictionary keeps the
  four tabs. `TestPage` gives answers their own space below the video. `FeedTopBar` adds
  a mini deck to the unique word count and a double tap likes the clip without a banner.
- `FrostTrack` now colours the full earned length, including with Reduce Motion.
  `TalkBang.metal` softens the rim and `HelloStep` fits whole rows above the wordmark.
  `scripts/check-frost.py` catches a white fill and a clipped bottom row.
- `FrostTrack` carries the blue, white and orange reflection past the white fill on EXP,
  onboarding and daily goals. `TalkBang.metal` bends the same band around both strokes and
  dots. `BangFigure` catches it when the small host reacts. `scripts/check-frost.py` checks
  that the first gain leaves exactly 10% filled after the light passes.
- `OnboardingView`, `YourWordsView`, `DictionarySheet` and `MoreSheet` use Watch's dark surfaces
  so opening a word or changing a setting no longer switches to a bright page. `FrostSweep`
  lights the active controls.
- `TalkBang.metal` gives [Hello and Talk](langbang/feed-v2/frost-theme/README.md) the same frosted
  edges. The highlight follows the existing tilt and voice level. `Sticker` uses the same colours
  for earned awards in `CelebrationStamp` and `StickerShelf`. `scripts/check-frost.py` checks
  the level layout, progress light, model colours and Reduce Motion.
- `FeedView.Deck` shows stills from the next two clips in `FeedViewModel.deck`. A held drag
  pauses playback so hands-free cannot skip a speaker while the picture is frosted.
- `ClipPage` keeps the first frame from `FrameCache` under the arriving player. This closes
  the gap between the preview leaving and the next speaker appearing. `ClipPlayer` holds the
  outgoing speaker's last frame so hands-free can use the same frosted pull as a swipe.
- `NewWordCard` and `StageCard` shrink the illustration into `HandCard` below the clip.
  `TestPage` turns the card over after replay and keeps the drawing hidden until the answer.
  `CardGameUITests` and `scripts/check-swipe.py` check the [deck, hand and recall order](langbang/feed-v2/living-deck/README.md).
- `ClipPage` frosts the video, subtitle chips, translation and scrubber together during a swipe.
  `FeedView` clips the deck below the level row so the picture never shows through the counts.
  `CoreLoopUITests` checks that cancelling restores portrait and wide clips. `scripts/check-swipe.py`
  compares the [held card and header](langbang/feed-v2/frost/README.md) with the frame at rest.
- `scripts/render-icon.mjs` gives the original Bangs a frosted white centre and red and blue
  edges. It draws `AppIcon.icon`, `LaunchMark`, `AppIconArt` and the 1024px preview from the
  same shape so the old red icon no longer appears in reminders.
- `StudyProgress` and `RoundPlanner` give "We just met" a full round on です. The old placement
  could leave the learner with one clip and no quiz. `AppModel.resetProgress` clears placement
  and opens the level choice. `WordCard` and `ReadyStep` use the starter meaning.
- `FeedViewModel` counts a word once per distinct clip at 80%. `ClipPlayer` excludes skipped
  footage. `DotFlights` handles the animation. `RoundSummary` shows the count, what comes next
  and a dictionary link without restarting the clip.
- `Deck`, `ClipPage` and `Spill.metal` pull frost across the frame during the swipe. `LevelPill`
  shows EXP in the level row with a single sweep of light, leaving the picture clear.
- `StudyRoundTests` covers repeated mentions, replays and the first two decks. The simulator
  checks in `CoreLoopUITests`, `OnboardingUITests` and `ProgressSettingsUITests` cover the drag,
  lookup, EXP, reset and first round.
- `SubtitleLine` uses `Token.isSpoken` to keep punctuation dark. In `real-12` the start and
  end of これ both read 2.22 seconds. `real.source.json` and `clips.json` now give it the
  estimated speech interval at 1.76 to 2.12 seconds. `StudyRoundTests` checks every token.
- `FeedView.NoticeView` puts the hands-free tip beside EXP on a solid background. Its shorter
  message leaves the speaker's face clear on the opening clips.
- `FeedView.HandCard` shows how many clips remain under the Japanese word. Removing the separate
  line gives the video 16 more points. `RootView.StudyBar` shares the hand's edges and the quiz's
  cutouts. The white selection slides under Watch, Words and Talk. The clock and battery switch to
  dark ink over the paper collection.
- `FeedViewModel.syncPlayback` respects a learner's pause when they return from Words.
  `CoreLoopUITests` covers that trip, an early swipe and a round with one miss.
  `StudyRoundTests` follows the missed word through a correct answer in the next round.
- `StudyControl.swift`, `NewWordCard`, `WordCard` and `RoundEndPage` keep actions white and use
  softer red and blue light on the Bang mark. `Spill.metal` blends the two edges as they spread.
- `TestPage` keeps the video in view. Five marks along the join count the questions. The Japanese
  follows the speaker until the picture stops, then stays on the tested word. `RightAnswerPop`
  clears the picture before the next speaker starts. `AppModel.answer` triggers the EXP notice
  as soon as the learner chooses. Only a Legendary card gets the gold burst.
- `ClipPage` gives a long translation room above the scrubber and separates pause from Banger.
  `SubtitleLine` keeps the spoken word white and hides English throughout a check.
- `CardGameUITests` checks the order of playback and choices. `CoreLoopUITests` covers the tab bar,
  long captions and tap gestures. `WalkthroughRecording` uses the new tab identifiers.

## 14-12-2026, the study feed goes dark and becomes a deck (Swift, part 1 of the B v5 plan)

The Swift build of `Docs/langbang/feed-v2/swift-plan.md`, part 1 (the feed's structure) and item 7
(glass). The glass smear and the word's spill are part 2, in `DesignSystem/Effects/`; this change leaves
a hook for each.

- The round is a deck (`FeedView.swift`: `Deck`, `BehindCard`). The clip is a card 10pt in from the
  sides, corner 28, with up to two cards behind it. Swipe it up past 80pt and it flies off the top;
  short of that it springs back; pulled down it brings back the clip before (`FeedViewModel.retreat`).
  The paging `ScrollView` is gone; a throw calls the same `advance()`. The next clip's player loads
  while the current one plays, so the cut is quick.
- `CutSmear` is the cut between clips, a transition driven by `progress`. Today it moves and
  cross-fades; `Spill.metal` replaces the cross-fade there. `wordSpill()` on the word card is the same
  kind of hook for the word's spill, a no-op until part 2 lands.
- Under the deck: "14 left in this round", your word's card in hand (`HandCard`) with ten pips, the
  tools button and Banger. The right rail is gone (`RightRail.swift` deleted); replay, slower,
  subtitles, share, topics and More moved into the tools menu (`ToolsMenu`). The topic chip left the
  top bar and is a row there.
- Banger is a double tap on the clip (`BangerPlacement.doubleTap`, `LBFeed.bangerPlacement`): it turns
  Banger on, never off, the Bang mark pops white under the finger with a red and blue split, and a
  44pt icon shows the state. One tap still pauses. `.button` keeps the 64pt glass button. The double
  tap no longer toggles hands-free; More does, and the first notice says so.
- The red dot (`DotFlight.swift`): each time the new word is said, a dot flies on an arc into the next
  empty pip on your card in 680ms, trailing red on one side and blue on the other for 420ms, drawn in
  one `Canvas` over the feed. A pip lights when its dot lands.
- Subtitles are chips (`SubtitleLine.swift`): dark glass per word, the word being said a white chip
  6% bigger, the new word on the feed's glass. The level mark under each word is gone.
- The top bar is one row: "Lv 4", a flat level bar, "128 words seen" at its end. EXP lands as a glass
  chip under the row (`LevelPill`, restyled; `LevelRing` removed).
- Glass (`DesignSystem/Components/SpillGlass.swift`): `.spillGlass(shape, on:)` is material, ribs, a
  top highlight and a 1.5pt inner edge red on the left and blue on the right, 3pt when pressed or on;
  `.spillSplit()` gives white type its red and blue split; `SpillGlassButtonStyle` is the feed's main
  button. Play the clip, Next word, Keep going, the check's answers and Play again, the tools button,
  the EXP chip and the status pill use it. No red or green fill is left in the feed.
- Every red and blue reads `LBFeed.tint` (0.5). The feed's measures and colours are in
  `DesignSystem/Tokens/Feed.swift` (`LBFeed`, `LBColor.spillRed`, `spillBlue`, `cardDark`).
- The word card keeps its drawing and how it moves, with a dark face for the feed (`CardFace.dark`
  through the `cardFace` environment, `CardInk`): #141415, a hairline edge, the drawing stamped in
  light ink, the meaning in SF Expanded capitals, a red timer along the top. Paper stays everywhere
  else.
- The check's sheet, its question (SF Expanded capitals) and the round end's score are dark. A right
  answer widens its glass edges and gets a tick; a wrong pick gets a cross and steps back.
- Tests: `testADoubleTapIsABangerAndOneTapPauses` is new. Tests that opened More from the rail now
  open it from the tools; the words-seen and EXP tests check the new row.
- Stills, before and after: `Docs/langbang/feed-v2/swift/`.

## 14-12-2026, the glass smear and the word's spill in Metal

Part 2 of `Docs/langbang/feed-v2/swift-plan.md`: B v5's glass and spill as SwiftUI effects the feed
can call. Nothing in the feed uses them yet.

- `LangBang/DesignSystem/Effects/Spill.metal`: `glassSmear` is the web prototype's `Glass` shader as
  a layer effect. It has 22 vertical ribs that each bend the picture, a 24-tap triangle blur along y,
  red read further down the blur and blue further up, and a faint light on the rib edges. Samples stay
  inside the picture, as the web's clamp did. `wordSpill` is `makeSpill`: under the row 78% down the
  word, each column runs red and blue streaks down from that row, fading, with uneven drips, five soft
  taps, and a thin red and blue edge on the word.
- `Spill.swift`: `SpillStyle` (`.feed` holds B v5's values), `View.glassSmear(progress:style:)` and
  `View.spill(length:run:style:)`. `tint` (0.5) scales every red and blue in both effects, so the
  smear's red and blue split is half the web's. At progress 0 the smear runs no shader. Under Reduce
  Motion (the system setting or `-reduceMotion`) there is no smear, only a cross-fade, and the streaks
  show at full length with no animation. The streaks draw below the view without taking layout room.
  `Spill.warmUp()` compiles both shaders ahead of time.
- `FrameGrab.swift`: takes a still of an `AVPlayer`'s current frame through `AVPlayerItemVideoOutput`,
  because a shader can't read an `AVPlayerLayer`. The cut smears that still while the next clip comes
  in.
- `SpillLab.swift` and `-spillLab [progress]`: a lab screen that opens in place of the app. It shows
  the smear on a frame of `real-13` at 0, 0.5 and 1, a large preview with sliders, and the spill on
  美味しい. `-spillLabWord` opens the lab on the word. `-spillLabPlay` plays the cut three times and logs
  the frame rate. `LangBangApp.swift` gains one `if` around `RootView`.
- Stills are in `Docs/langbang/feed-v2/swift/`. The lab cut ran at 57 to 58 fps, with no frame longer
  than 16.7ms, on the simulator's 60Hz display. It has not been measured on an iPhone.

## 14-12-2026, B v5: the cut through reeded glass, glass buttons, the app's card back

B v5 in `Docs/langbang/feed-v2/picker.html` (`?v=b5`) starts from the B v4 values Andreas tuned by hand
and is the reference for the Swift build (`Docs/langbang/feed-v2/swift-plan.md`).

- The cut between clips is rendered in WebGL (`Glass`): the frame is split into vertical ribs that each
  bend it, blurred along the motion with 24 taps, with red and blue pulled apart. It is the same math
  the Metal shader will use. The word card's own exit keeps the SVG smear (`spillCut`), because a
  browser can't hand a DOM card to WebGL.
- Banger moves to a double tap on the clip. The mark bursts under the finger and a small icon stays
  to show the state. One tap still pauses, after a 260ms wait (`tapOrBang`, `bangAt`). A dial brings
  the big button back.
- The new word's block, the buttons and the Banger are glass with a red edge and a blue edge. The
  flat red fill is gone.
- One dial, "Red and blue strength" (`tint`), turns every red and blue down together: on the word's
  streaks, the glass edges and the drawing. It defaults to half. The streaks are softer (`soft`).
- The word card is the app's own card again (`b5Card`): kind and status, the word's drawing stamped
  in, the reading, the word spilling, its meaning, the facts and the status icons.
- The words-seen count moves to the end of the level row so it doesn't crowd the card's timer.
- Fixed for B v4 and v5: WebKit painted the card's back over its face once the card turned over.
  Each face now hides itself as it turns edge-on.

## 14-12-2026, B v4: the word spills red and blue, dark from first launch to round end

B v3 moved further into the smeared look of the SPILL frame: red and blue light running down black.
The round now follows the study flow brief step by step, and a first-launch pass shows the app's own
onboarding restyled in the same look. v1 to v3 stay in the version menu.

- `Docs/langbang/feed-v2/picker.html`, variant `b4`. `makeSpill` draws text with a blue inner edge
  and a red outer edge, then pulls one row of a wider set of edges down the canvas. Every stroke
  leaves a fading red and blue streak. The word on its card spills when the card turns over and
  again on the hear button.
- `dripFrom` runs streaks down from text already on screen: the subtitle word when it is said, the
  word on your card when the dot lands, each word of an onboarding headline as it lands.
- The dot's flight into your card leaves two trails, red on one side and blue on the other.
- `spillCut` drives a new SVG filter, `#lbSpill`: a vertical blur with the red pulled down and the
  blue pulled up. It runs on the cut between clips, on a thrown card and between onboarding screens.
- The word card is the app's card: dealt face down, it lands and turns over, and a band of red and
  blue streaks runs across it. Its face carries what the brief asks of the New-Word Card: the timer
  along its top, the clip's picture, the word as it is said with its translation, the dictionary
  form and meaning. The first clip loads behind it, blurred. With sound on, it says the word and
  then the translation.
- The level bar has the count of words seen under it. EXP shows on screen while a clip plays, not
  only when it ends.
- The dictionary lists every subtitle line in the clip, scrolled to the line you tapped in. The
  English tab adds pitch accent (from `words.json`) and how common the word is, with the app's own
  frequency labels. The Grammar tab shows the line in parts you tap, its summary, then the part.
- Type is SF in its narrow widths. A dial picks Compressed, Condensed, regular or Expanded, and
  another sets headlines in capitals.
- First launch (a chip in the steps row, or `?v=b4&start=welcome`) opens three of the app's
  onboarding steps with their copy unchanged: Hello with its drifting word pills and the Bang mark,
  Level and How it works. Headlines spill as they land and a smear runs across the button. The
  ground is black by default, and a dial switches it, and the word card, to paper.
- Fixed for every variant: the round end said "You heard it 1 times".

## 14-12-2026, B v3: the word turns in as blocks and the dot smears into your card

A pass on B that borrows a way of working rather than a look: a word becomes an object you can turn
and keep. Type and palette stay neutral, so the brand still to come can land on top. v1 and v2 stay
in the version menu.

- `Docs/langbang/feed-v2/picker.html`, variant `b3`. The word card is a keepable card with a punch
  hole holding the red dot, pill tags and a serial line ("Card 128 in your deck"). Its reading turns
  in one block per syllable, each block lighting red as it is said, then the row turns into the word.
- The dot's flight into your card is drawn frame by frame and leaves a short red smear, with its
  length on a dial. The new word sits on a red block, like selected text, in the line and in the
  check question. The dot is also the check bullet and the word tile's punch hole.
- The round ends on a mosaic of the round's clips with no gutters, each looping the second the word
  was said, with the word card in front. An optional バン! burst on the Banger, off by default.
- `Docs/langbang/feed-v2/variant-b-v3.jpg`. Stills of v3.

## 14-12-2026, B v2: a red dot rides the subtitles and flies into your card

B, the round as a deck of cards, was the pick, with its foil sweep. This version goes deeper on the
motion and tries newer ways to show the line. It sits beside v1 in the picker's version menu.

- `Docs/langbang/feed-v2/picker.html`, variant `b2`. The round dot from the ¡! mark hops from word to
  word as each is spoken. On the new word it bursts, then flies in an arc into the next empty dot on
  the word card in your hand. Cards tilt with the pointer, or with the phone on an iPhone, and the
  foil only shows when a card is tilted. You can throw a clip card off the deck by hand. A check
  grows out of the card in your hand. A right answer stamps it, a wrong one shakes it. The round
  ends with every clip fanned out as a hand behind the word card. The Banger button says once what
  it does.
- Four subtitle styles on a dial: Red dot, One word (the spoken word large, the line small under
  it), Chips and Reveal (each word appears as it is said).
- The round's word is no longer written into the page, so a second round can drop in.
- `Docs/langbang/feed-v2/variant-b-v2.jpg`. Stills of v2.
## 14-12-2026, twelve clips of people saying their name, for a first round on です

A learner who knows no words needs a first round where everything but one word is already clear. The
demo it is modelled on opened with lines like "this is an iPad": a person names a thing or themselves,
so the only real word is です. The bundle had no such lines, so a round on です couldn't be played.

- `content/real.source.json`, real-66 to real-77. Twelve clips from Wikimedia Commons, all CC BY 3.0:
  nine idols from SIR introducing themselves (松岡夢です, 鍋島桃子です, こみゆこと小松みゆです), Honoka
  saying こんにちは、ほのかです, バスケットです, and a student holding up a bag of menchi katsu with
  これです. Nine are portrait, three landscape. Every line was found with faster-whisper, its cut
  transcribed again on its own to check nothing spills in from either side, and each rendered mp4
  matched against the source by cross-correlation.
- `content/words.source.json`. Thirteen names and nicknames as proper nouns, and バスケット, all at band
  1, so a new learner counts them as known. こと in "nickname こと name" reuses the word こと with the
  gloss (a.k.a.).
- `content/kanji.source.json` and `scripts/content/dictionary.json`. Twenty-five kanji the names use.
- `scripts/content/grammar.json`. A grammar note for each new line.
- `scripts/content/build_real.py`, `from_top`. A clip in a source's first ten seconds now decodes from
  the top and is cut with trim filters. The old output seek left the fades on the source's clock, so
  Honoka's clip came out silent.
- `README.md`. The clip and word counts.
- `.gitignore`. `scripts/content/cache/`, which `fetch_dictionaries.py` already said git ignores.
- The round to play, simplest first: real-66 opens, then real-67 to real-76; real-77 is spare.
- Not done: the 28 new word and name recordings for the card voice. They need the ElevenLabs key
  (`scripts/content/voice_words.py`), so `check_content.py` reports them missing and the app reads
  those words in the system voice until then.

## 14-12-2026, three dark directions for the study feed, to pick one

The next step is the feed alone, redesigned, in full dark. The first take had a pile of
pills at the top, a right rail copied from TikTok and no brand moment of its own. This adds a live
picker with three feeds that disagree on layout. Each plays the same real round: the 美味しい card,
eleven clips that all say the word, five checks and the round end. Nothing in the app changes yet.

- `Docs/langbang/feed-v2/picker.html`. A: every tool in one thumb dock, with sixteen marks for the round
  that turn red where the word was heard. B: the round as a deck of cards, with the new word as a card
  in your hand that fills a dot each time you hear it, and checks that flip it. C: nothing on screen
  but the clip; hold anywhere and the tools fan out round the thumb, and a ring round one red dot
  carries the round. One driver runs all three, and each has dials, a version menu and Copy config.
- The brand moment when the word is said: a red ghost of the frame (never cyan), a punch-in with a red
  edge, or a foil sweep, switchable on every variant.
- `Docs/langbang/feed-v2/variants-v1.jpg`. Stills of all three in Chromium.

## 11-12-2026, Talk shows the whole call, checks hide the answer, and hands-free plays each bang twice

Andreas tried build 174afba on his phone and listed what bothered him: Talk showed only Bang's last
line, cut off at four lines, and nothing of what he said; stickers landed on top of the subtitles; a
check showed the English under the word it asked about; "We just met" still asked which words he
knew; the Ready card turned only from its button; a card opened in Your words said nothing; and
hands-free moved on before he had caught the bang, without ever saying it would.

- Talk (`Conversation.swift`, `TalkView.swift`). The call keeps every line as `Conversation.Line`,
  Bang's from `agent_response` (corrected by `agent_response_correction`) and the learner's from
  `user_transcript`. During a call they read back under Bang as a transcript, Bang's on paper at the
  left and the learner's at the right, newest at the bottom, each wrapping in full.
- Stickers (`Celebration.swift`). The feed dims to 78% ink while a sticker is up, so nothing behind
  it competes.
- Checks (`SubtitleLine.swift`). No meaning under any word while a check asks, even on a long press.
  The romaji stays.
- Onboarding (`OnboardingFlow.swift`, `OnboardingView.swift`, `ReadyStep.swift`). "We just met" goes
  from the level question straight to Why and marks no words known; Back from Why returns to the
  level question. A tap on the face-down Ready card turns it, with the button's thud and burst.
- Your words (`YourWordsView.swift`). Opening a card says the word in Japanese, then its meaning;
  closing it stops the voice.
- Hands-free (`ClipPlayer.swift`, `FeedViewModel.swift`, `ClipPage.swift`, `FeedView.swift`). Each
  bang plays twice before the next one comes (`handsFreePlays`). The first bang ever says once how
  it works and how to turn it off (`Preferences.heardHandsFree`). A second tap within 0.35 s turns
  hands-free over and says which way; the two taps pause and play, so the bang keeps going. A notice
  that arrives while the day banner is up or waiting holds until the banner has gone, since both use
  the top of the screen; before, the first-bang note sat under "Day one".
- A notice can carry a second line (`FeedViewModel.Notice`), and an older notice's timer no longer
  hides a newer one. A notice set before the feed is drawn now shows (`NoticeView.onAppear`).
- Tests: `TalkUITests`, `testACheckShowsNoEnglish`, `testOpeningACardInYourWordsSaysIt`,
  `testTappingTheReadyCardTurnsIt`, `testFirstBangExplainsHandsFreeAndADoubleTapTurnsItOff`, and
  "We just met" skipping the check in `walkOnboarding`. All six fail on 174afba and pass here. A
  hands-free round takes twice as long, so `testAWholeRound` waits up to 180 s.

## 11-12-2026, the first TestFlight build goes up

Andreas joined the paid developer program and asked to sign LangBang and send it to TestFlight.
The upload failed on its first run: archiving with automatic signing wanted a development
certificate in the Mac test account's keychain, which is locked over ssh ("User interaction is not
allowed").

- `scripts/langbang-testflight.sh` now archives with `CODE_SIGNING_ALLOWED=NO` and signs only at
  `-exportArchive`, where the API key reaches Apple's cloud-managed distribution certificate. The
  exported app is signed "Apple Distribution" with the App Store profile and
  `beta-reports-active`. No certificate or private key is stored on the Mac.
- On the devbox the script reads the team and key ids from `~/.config/langbang/env` when that file
  exists.
- Build 202612111045 (version 0.1.0) uploaded from main at f91bff5. An internal tester group,
  Andreas, sees every build.

## 11-12-2026, Talk stops crashing, EXP lands at the level pill, and Hello speaks ten languages

Andreas asked for the TestFlight build: the first screen should show more languages than Japanese,
with a soft paper glow behind Bang; EXP should arrive at the level pill with more feel and not in
front of the clip; the five-in-a-row sticker shouldn't land on top of other things; Talk "doesn't
necessarily work"; and Gemini should check the app for glitches and slow spots.

- Talk (`Conversation.swift`). Starting a call ended the app when the mic's format differed from the
  one read before the tap went on: a 16-channel input did it on the Mac's test account, and a
  Bluetooth headset or voice processing settling can do it on a phone. The tap now takes whatever the
  mic hands it (`installTap(format: nil)`) and `MicConverter` turns its first channel into 16 kHz
  PCM16. The engine restarts on `AVAudioEngineConfigurationChange` (AirPods connecting mid-call
  stopped it silently), an interruption ends the call with a line saying so, a call that doesn't
  connect in 12 seconds says so, the agent hanging up returns to the start instead of "The line
  dropped", Bang's "talking" state ends when his audio is heard (`.dataPlayedBack`) and chunks an
  interruption dropped no longer count. Ending a call puts the audio session back to playback, so
  clips no longer play through the call's voice-chat route afterwards. `TalkCharacter` redraws
  Bang on each mic level instead of the whole Talk screen.
- `TalkLive.testBangAnswersASecondCall` calls Bang twice in one session. The live tests need the
  logged-in Mac session: the test account's simulator has no audio device.
- EXP (`FeedView.swift`, `LevelPill`). "+10 EXP" was a line of red text that rose and faded beside the
  pill. Now a red chip slides out from behind the pill, counts up, holds, and slides back in; the pill
  bumps, its ring flashes red and fills, a few sparks fly off it and the phone ticks
  (`Haptics.exp()`); a level up throws a bigger burst and plays `levelTop`. EXP that arrives while a
  chip is out adds to it, and the chip waits while the day banner covers the top bar.
  `CoreLoopUITests.testExpArrivesBesideTheLevelPill` checks it sits beside the pill, level with it
  and clear of the topic chip.
- Stickers (`Celebration.swift`). They queue and land one at a time, only while nothing else has the
  feed: no card, check or round end, no day banner on screen or waiting to drop in
  (`AppModel.bannerUp`, `bannerWaiting`), on the Watch tab (`stageTaken`). Before, a second sticker
  replaced the first mid-landing, and a sticker could land on a new-word card or the round end.
  Their lines keep clear of the right rail. `ProgressSettingsUITests.testStickerWaitsForTheCard`
  earns one while the first card is up and fails if it lands before the card leaves.
- Hello (`HelloStep.swift`). The pills hold short words from the ten catalogue languages instead of
  Japanese only, and a soft paper glow (`LBOnboard.Place.helloGlow`) sits behind Bang. The words are a
  constant (they were filtered and sorted from the dictionary on every frame), the pills are laid out
  once (`PillStrip`, equatable) and only the rows' offsets move, and the timeline runs at 60 a second.
  The glass shader compiles during the opening (`TalkBang.warmUp()`).
- From Gemini's audit: the onboarding Bang dropped back to 30 frames a second only if something else
  redrew it, so it stayed at full rate; a timer flips it back now (`BangCharacter`). A clip page read
  the player's clock in its body, so 30 ticks a second rebuilt the page; `PlayerClock` limits that to
  the subtitle and the progress line. Left for later: moving the call's audio and JSON off the main
  thread, saving progress off the main thread, and the onboarding measurements made inside animations.
- Measured, app CPU on the simulator over 10 seconds, main then this branch: Hello 22.8% and 23.3%,
  a playing clip 19.5% and 19.9%, Talk idle 4.3% and 4.3%. The simulator's cost there is rendering and
  video decoding, which these changes don't touch; the per-frame savings need a phone to show.

## 10-12-2026, LangBang is ready to go to TestFlight

The Appetize link stops after three minutes on the free plan, so the people reviewing the app could
not get through it. Andreas asked for TestFlight, which puts the real app on their own iPhones.

- `scripts/langbang-testflight.sh` is new. `check` archives the app for a real iPhone without signing
  and prints what Apple reads from it. `upload` archives signed for distribution and uploads the
  build, signing with an App Store Connect API key so no Apple ID has to be signed in on the Mac.
  The build number is the time of the upload.
- `LangBang.xcodeproj`: `INFOPLIST_KEY_ITSAppUsesNonExemptEncryption = NO` on the app target. The app
  only makes standard HTTPS and secure WebSocket calls, so every build skips Apple's export question.
- `.gitignore` leaves out `.archive/` and `.derived-archive/`. `AGENTS.md` describes both modes.
- Checked: `check` ran in the Mac's test account and archived version 0.1.0 for arm64 at 49 MB with
  its icon, bundle id and microphone line. Not checked: `upload`, which needs the paid account.

## 09-12-2026, the repo holds LangBang and nothing else

Andreas asked: "rename the stuff from Tunnel Vision to LangBang everything ... I think this should be
just LangBang stuff". LangBang started inside the Tunnel Vision habit tracker's repo, and the whole
habit app was still here beside it: its Xcode project, app, extensions, tests, Supabase backend, App
Store metadata, docs, screenshots and first-run recordings. Renaming those files would have turned a
habit tracker into something called LangBang, so they are removed instead. Git history keeps them.

- Removed: `TunnelVision.xcodeproj`, `TunnelVision*/`, `supabase/`, `metadata/`, `assets/`,
  `agents.md`, the habit app's docs in `Docs/` (`Architecture.md`, `TunnelVision.md` and ten more),
  `Docs/screenshots/`, `scripts/showcase.sh`, `scripts/add_notification_service_extension.rb`,
  `exports/first-run-{A,B,C}.mp4`, and a committed `.claude/` folder (now in `.gitignore`).
- Code comments that pointed at Tunnel Vision describe the LangBang code on their own terms
  (`Brand.swift`, `Spacing.swift`, `GlassModifier.swift`, `Flame.swift`, the onboarding steps,
  Progress, Settings and the topic picker). The README drops its Tunnel Vision paragraph.
- `AGENTS.md` is new and covers LangBang: where it builds, the traps, how it ships.
- The changelog drops the habit app's own entries. Dated LangBang records that mention where an
  idea came from (older entries here, checkpoints, `Docs/langbang/`) stay as written.

## 09-12-2026, the full walkthrough shows today's build

The one-take recording was made before the dictionary tabs, hands-free bangs, the Slower toggle and
the scrub line landed, so it showed a build Jannik would no longer see. Andreas asked for it to go
in the email to Jannik.

- `exports/langbang-full-run-210s.mp4` replaces `langbang-full-run-215s.mp4`: onboarding, a round
  with hands-free bangs and the dictionary open on a word, Your words, then the call with Bang.
  Recorded with `LANGBANG_TAKE=FullRun scripts/langbang-walkthrough.sh`, H.264 High at the
  simulator's size. The call is still one-sided: nobody answers Bang during the take.
- README points at the new file.

## 09-12-2026, the app builds with no warnings

The install for Andreas's phone printed three Swift warnings. One was a real parser bug: in
`StrokePath.tokenize`, `case "e", "E" where !number.isEmpty` put the condition on "E" only, so a
lowercase "e" started an exponent even with no number before it. KanjiVG paths never hit it.

- `StrokePath.tokenize`: both cases carry the condition.
- `StrokeOrder` (`DictionaryFigures.swift`) parses inside a closure, so the call stays on the main
  actor.
- `FeedTopBar.wordsSeen` (`FeedView.swift`) reads `still` before the keyframe closure, which runs
  off the main actor.

## 09-12-2026, Slower turns off, and the progress line scrubs

Andreas asked: "fix the slowdown button as well so you can unclick it" and "make the progress bar
of the video have some padding between the navigation menu so its not overlapping and you can also
scrub it". Slower could only be switched on: a second press started the sentence over at 0.75
again. The progress line was a 3pt hairline lying on the tab bar's top edge, and it took no touch.

- Slower is a toggle (`FeedViewModel.slow`, `ClipPlayer.setSlow`). The first press starts the
  sentence over at 0.75 as before. The second press plays on at full speed from where it is. The
  rail reports it as selected, and in More the Slower tile fills with ink while it is on.
- The progress line (`ScrubLine` in `ClipPage.swift`) floats 14pt above the tab bar, as wide as the
  speaker's row, with round ends, so it stops beside the right rail. The speaker's row and the
  subtitles move up 20pt to make room (`ClipPage.lineRoom`). The rail stays put, so it still starts
  under a landscape video.
- A drag along its 28pt strip scrubs: the line thickens to 6pt, the clip holds still under the
  finger, and it plays on when the finger lifts if it was playing (`ClipPlayer.scrub(to:)`,
  `endScrub`). VoiceOver reads it as a percentage and moves it in tenths.
- A scrub ahead doesn't count toward the 80% rule: `furthest` only grows from play that runs on
  from the furthest point.
- Test: `testTheLineScrubsAndSlowerTurnsOff` drags the line and checks the playhead lands under
  the finger, then presses Slower on and off.
- Stills: `Docs/langbang/exercise-v1/stills/{before,after}-scrub-{1-feed,2-landscape}.jpg`, and
  `scrub-bottom-before-after.jpg` for the bottom edge close up.

## 09-12-2026, the feed plays hands-free and calls its clips bangs

Andreas asked to ship the brand brief's format lines the checklist found missing: "Hands-free
autoplay lets you just watch, no tapping required" and "Each clip is called a bang". Hands-free
started off, so every clip looped until a swipe, and the app said "clip" on every screen.

- `Preferences.handsFree` starts on (`LangBang/Core/Models/LearnerModels.swift`). A learner who
  turns it off in More or Settings keeps it off. With it on, a bang plays once, the next comes by
  itself, and the round end counts down into the next round.
- The words people read say bang: "Play the bang", "Watch a bang", "What's wrong with this bang?",
  "10 bangs in a row", Sources, Settings, Progress, Your words and onboarding. How it works
  introduces the word once: "Short clips called bangs, each with your word in it. They play one after
  another, no tapping." Bang stays the host's name. Code, identifiers and logged events keep "clip".
- Tests: `testHandsFreeStartsOnAndAnOffSwitchSticks` replaces the test that pinned it off.
  `testAWholeRound` now plays a round with no swipe at all, and the round end moves on by itself.
  `testHandsFreeStartsOnAndMoreTurnsItOff` checks both sides of the switch. The recorded round
  (`WalkthroughRecording.walkRound`) lets the bangs move on by themselves.
  The dictionary, subtitle and hear tests freeze the first bang with `-freezeAt 2.05`, since a
  bang that moves on by itself pulled their buttons off screen.
- Stills: `Docs/langbang/exercise-v1/stills/{before,after}-bangs-{1-how-it-works,2-new-word,3-more,4-your-words}.jpg`.

## 09-12-2026, onboarding's vibrations can be felt

Andreas asked: "add nice vibrations on the onboarding as for now I cannot feel them there". Every
onboarding moment already fired one, through UIKit's feedback generators. Those are faint, the
selection tick on a pick most of all, and the iPhone's System Haptics setting silences them. The
feed and the cards, which he could feel, play Core Haptics patterns.

- `LangBang/Presentation/Onboarding/OnboardingHaptics.swift`: the six moments (tick, ba-bang, yes,
  nope, thud, roll) are Core Haptics patterns now, stronger than before, played through
  `Haptics.play`, which keeps the Settings switch and `-muted`. Each one is written to the trace as
  `ob-<name>`.
- `HowItWorksStep`: a light tap as each of the three rows lands.
- `OnboardingView` starts the haptic engine when onboarding appears, so the first tap isn't late.
- `Haptics.Beat` and `Haptics.play` are no longer private (`Bang.swift`).
- `OnboardingUITests.testOnboardingBuzzesOnEveryMove`: a pick ticks, Continue ba-bangs, Good news
  thuds, and How it works taps three times.
- `ONBOARDING.md`'s haptics table has the new values.
- Checked: the 5 onboarding tests pass on the iPhone 17 Pro simulator. Not checked: how they feel,
  which only the phone can tell.


## 09-12-2026, the dictionary shows everything the study flow brief lists

Andreas asked to fix the dictionary gaps the checklist against Jannik's two briefs found: "lets fix
those and ship". The Study Flow Narrative lists pitch accent on the bilingual tab; stroke order,
radical, frequency, example words and "used as a component in" on the kanji tab; a grammar tab
where you "tap the part of the sentence" under "a short summary"; and "a scrollable view of all
subtitle lines". The app had none of the first three and showed only the current line and the next,
with the next one not tappable.
The data was already in `words.json` and `clips.json`; the app never read it in.

- `LangBang/Core/Models/Content.swift`: `Word.pitch` (`PitchAccent`, with `highs` for each mora and
  the particle after), `KanjiEntry` gains strokes, radical, frequency, examples, `partOf` and
  `strokePaths`, and `ClipLine.grammar` (`LineGrammar`, `GrammarPart`).
- `LangBang/Core/Models/StrokePath.swift`: reads KanjiVG's SVG path data (M, L, C, S, Z) into segments.
- `LangBang/Presentation/Dictionary/DictionaryFigures.swift`: `PitchLine` draws a dot per mora, high
  or low, a hollow one for the particle, and says where the pitch falls ("Falls after か").
  `StrokeOrder` draws one square per stroke, earlier strokes gray, this one in ink, a red dot where
  the pen starts.
- `LangBang/Presentation/Dictionary/DictionarySheet.swift`: Meaning and 日本語 share one set of rows
  (reading, kind of word, how common, pitch, form in this clip). Kanji adds the strokes, radical,
  stroke count, "No. 996 of the 2,500 most used", the kanji it is part of and words with it. Grammar
  shows the line as tappable parts, the English line and the summary, then the tapped part's name and
  note; a tap selects the part's first word, so the line strip follows. `LineStrip` holds every line of
  the clip, the current one in ink; the bundled clips have three lines at most, which fit, and a
  longer clip would scroll.
- `-dictionaryAt clip:token` and `-dictionaryTab` open the dictionary on a given word and tab, for
  stills and UI tests. `scripts/langbang-shots.sh` takes five dictionary stills with
  `LANGBANG_DICTIONARY_ONLY=1`.
- Tests: `DictionaryDataTests` (pitch for each kind of fall, the stroke reader on real and joined
  numbers, every bundled stroke parses, every bundled line has parts covering it) and
  `DictionaryUITests` (each tab carries its rows, tapping a part changes the note, all three lines of
  real-40 are in the strip and a word in the first moves Grammar).
- Stills: `Docs/langbang/exercise-v1/stills/before-dictionary-*.jpg` and `after-dictionary-*.jpg`.
- Not checked: VoiceOver on the new rows, and the grammar notes, which a model wrote and nobody has
  read for mistakes.

## 09-12-2026, onboarding's vibrations can be felt

Andreas asked: "add nice vibrations on the onboarding as for now I cannot feel them there". Every
onboarding moment already fired one, through UIKit's feedback generators. Those are faint, the
selection tick on a pick most of all, and the iPhone's System Haptics setting silences them. The
feed and the cards, which he could feel, play Core Haptics patterns.

- `LangBang/Presentation/Onboarding/OnboardingHaptics.swift`: the six moments (tick, ba-bang, yes,
  nope, thud, roll) are Core Haptics patterns now, stronger than before, played through
  `Haptics.play`, which keeps the Settings switch and `-muted`. Each one is written to the trace as
  `ob-<name>`.
- `HowItWorksStep`: a light tap as each of the three rows lands.
- `OnboardingView` starts the haptic engine when onboarding appears, so the first tap isn't late.
- `Haptics.Beat` and `Haptics.play` are no longer private (`Bang.swift`).
- `OnboardingUITests.testOnboardingBuzzesOnEveryMove`: a pick ticks, Continue ba-bangs, Good news
  thuds, and How it works taps three times.
- `ONBOARDING.md`'s haptics table has the new values.
- Checked: the 5 onboarding tests pass on the iPhone 17 Pro simulator. Not checked: how they feel,
  which only the phone can tell.

## 09-12-2026, the card and the dictionary say the word, then its meaning, in Bang's voice

Andreas asked: "the word pronunciation should use elevenlabs model as well for the dictionary cards",
and then: "also while you press listen it plays first japense word and then english translation of it
so you remember it better as well". The card cut the word out of its clip, where it runs into the
words around it, then read the meaning in the iPhone's own voice. The dictionary's hear button
played only the clip snippet, with no meaning at all.

- `scripts/content/voice_words.py` records every line the app can say with ElevenLabs: each word's
  dictionary form and each form a clip says it in, in kana, and each short English meaning. It reads
  the voice off the Talk agent, so the words come in Fumi's voice, the one Bang talks in. 511 lines,
  6.2MB of mono AAC in `LangBang/Resources/Voice/`, mapped in `LangBang/Resources/Content/voice.json`.
  The key stays in the environment of that one run. The app holds no key and calls nothing.
- `LangBang/Core/Services/WordVoice.swift` plays the Japanese, waits 0.35s, then plays the English.
  A line with no recording falls back to the system voice (`Speaker`, which now queues lines).
- The card (`FeedViewModel.sayCard`) says the word as its clip says it, then the card's meaning. The
  dictionary (`DictionarySheet`) says the headword's reading, then its short meaning, on both the
  feed and Your words.
- Removed: the clip-snippet path the old hear buttons used (`ClipPlayer.playSnippet`,
  `FeedViewModel.playToken`, the player Your words kept for it, the sheet's `onHear`).
- Sources credits the voice under Clips.
- `check_content.py` fails when a word the app can say has no recording.
  `CardGameUITests.testHearSaysTheWordThenItsMeaning` checks the order (a Japanese recording, then an
  English one, none from the system voice) on landing, on the card's hear button and in the dictionary.
- Checked: the 9 card tests and the dictionary test pass on the iPhone 17 Pro simulator, the content
  check passes, and every one of the 511 files is 0.6 to 3.6 seconds long. Not checked: how it
  sounds on the phone, and whether a few readings come out wrong.

## 09-12-2026, a finger carries the card around the screen

Andreas asked: "allow to move the card around with my finger on the screen so I can preview it
nicely". The card only moved with the phone's tilt, so there was no way to turn it in the light by
hand, and none at all on a simulator.

- `LangBang/Presentation/Cards/StageCard.swift`: a drag picks the card up once the finger has gone
  10pt. It grows to 1.04, follows the finger, and leans the way it is pulled, up to 10 degrees at
  130pt from rest, which also moves the finish the way a tilt does. Letting go springs it home.
  A tap still turns the card and the hear button still works, since neither travels 10pt.
- The card stays put while it is landing, turning, charging or flying into the counter.
- One tick when it leaves the table. No new haptic and no sound.
- Tokens: `LBCard.heldScale`, `carryReach` and `carryTurn` in `Cards.swift`, `LBMotion.cardDrop` in
  `Brand.swift`.
- `CardGameUITests.testAFingerCarriesTheCardAndItComesHome` presses, drags 150pt and holds: the
  card ticks, follows more than 120pt of it, comes back within 2pt of where it rested, and is
  still face up.
- Checked on the iPhone 17 Pro simulator: the 8 card tests and the 25 unit tests pass, and stills
  taken during the drag show the card up and to the right of its place, leaning, then home
  (`Docs/langbang/exercise-v1/stills/card-carried.jpg`). Not checked: how it feels under a real
  finger, the haptic, and a drag started on the hear button.

## 09-12-2026, one command installs the app on the iPhone, with no password

Every install on Andreas's phone needed his Mac login password, asked for each time, because
signing fails over ssh: the login keychain is locked there. He asked for the password to be stored
so installs would be easy. Storing it would have put a copy of the password that opens his whole
keychain where every agent on the devbox could read it.

- `scripts/langbang-install.sh` builds for the paired iPhone, installs and opens the app. Over ssh
  it hands itself to launchd in the logged-in desktop session (`launchctl bootstrap gui/<uid>`),
  where the keychain is already open, and prints the job's log. On the devbox it first copies the
  tree to the Mac. No password is asked for or stored.
- It finds the phone with `devicectl` and reads the team off the Apple Development certificate, so
  neither is written into the project. `LANGBANG_PHONE` and `LANGBANG_TEAM` override them.
- Checked: `codesign` over ssh fails with `errSecInternalComponent` and passes inside the desktop
  session; the script installed and opened the app on the iPhone twice, the second time in 6 seconds.
- `.gitignore`: `.derived-phone/`, the phone build's folder.

## 09-12-2026, one take records the whole app: onboarding, the round, then a call with Bang

Andreas asked for the recording to show the whole onboarding and talking to Bang as well as the
round. The recording script could only take onboarding and the round apart, and its onboarding take
had stopped working.

- `LangBangUITests/WalkthroughRecording.swift`: two new takes. `testFullRun` walks onboarding from
  its first screen with Food picked, the round it leads into, Your words, and a live call from the
  Talk tab. `testTalk` is the call alone. The old takes' bodies moved into `walkOnboarding`,
  `walkRound` and `walkTalk`, which the takes share.
- The onboarding walk tapped the answer "eat", which the placement check lost when its words
  changed to ご飯, 唐揚げ and the rest. It now answers ご飯 right and misses 唐揚げ, which ends the check.
- The call goes by the bubble's words. Bang's first line must arrive; the take then waits six
  seconds for a learner's line and, if one comes, stays for Bang's reply.
- `scripts/langbang-walkthrough.sh`: `LANGBANG_TAKE=FullRun` and `Talk`, which grant the simulator
  the microphone before the take so no permission prompt stops it.
- `exports/langbang-full-run-215s.mp4`: the full run, 1920 by 1080, 60 frames a second, H.264 High
  at CRF 16, no sound. In it Bang calls and asks "やあ！今日は何を食べた？" and nobody answers.
- Tried and taken out: having the Mac say an answer in its Japanese voice when Bang finished. The
  voice played and the call never showed a learner's line. The call cancels echo
  (`setVoiceProcessingEnabled`), which most likely removes sound the Mac itself plays.
- `README.md` lists both recordings, the new take, and the one-sided call under what is rough.

## 09-12-2026, the round is recorded again with the card's hear button in view

The first recording of the round showed the new-word card with its hear button hidden on the
drawing's edge. That was fixed the same day, so the recording was out of date an hour after it landed.

- `exports/langbang-study-round-141s.mp4` replaces `exports/langbang-study-round-150s.mp4`: one
  whole round on the simulator with the hear button fix in, placement result 2, topic Food. 1920 by
  1080, 60 frames a second, H.264 High at CRF 16. It is nine seconds shorter because the home
  screen before the app opens and after it closes is cut.
- `README.md`: the first still is `after-hear-first-card.jpg`, and the line about the hidden audio
  button is gone from "What is cut or rough in this build".

## 09-12-2026, the card's hear button moves off the drawing

The new-word card's hear button sat on the drawing's right edge. Its black icon ran into the black
ring of the drawing, so the button read as a gray smudge and the icon could not be made out. The
brief asks for an audio button that says the word again, so it has to be seen.

- `WordCardFace.large` in `LangBang/Presentation/Cards/WordCard.swift`: the drawing's row now spans
  the card's width, so the button the row overlays lands at the card's right edge, 18pt in, where
  `cards.html` has it. The row was only as wide as the drawing.
- `CardGameUITests.testHearButtonSitsClearOfTheDrawing` fails when the button's left edge is left
  of the card's middle or its right edge is within 8pt of the card's edge.
- Stills: `Docs/langbang/exercise-v1/stills/before-hear-first-card.jpg` and `after-hear-first-card.jpg`.
## 09-12-2026, the README describes the round as it plays now, and one whole round is on film

The README still described the first build: a feed you save words from, 23 clips, launch
arguments that no longer exist. Someone opening the repo to judge the study flow read about a
different app.

- `README.md`: rewritten around the round (the card, the clips, the checks, the round end), the
  card statuses, what is real and what is a stand-in, a new section on what is cut or rough, and
  the launch arguments `LangBang/App/LaunchOptions.swift` has today.
- `exports/langbang-study-round-150s.mp4`: one whole round on the simulator from `main`, placement
  result 2, topic Food. 1920 by 1080, 60 frames a second, H.264 High at CRF 16. It replaces
  `exports/langbang-word-cards-round-154s.mp4` as the take to watch; that one predates the opening
  rule and teaches おつまみ.
- `Docs/checkpoints/2026-12-09-langbang-exercise-submission.json`: what was decided today and
  what is still open.

## 09-12-2026, the first card, the day banner and a landscape clip stop overlapping the top bar

The three overlaps PR 28 left under "Known rough".

- The "Day one" banner (`DayStartBanner` in `Presentation/Progress/ProgressViews.swift`) waits
  while a card, a check or the round end has the stage, and drops in over the next clip. It reads
  `AppModel.stageTaken`, which is the feed's `hidesTabBar` through `AppModel.feed`, set in
  `FeedViewModel.init`. No timer.
- The new-word card sits at `LBCard.newWordTop` (94pt under the safe area, was 70), 18pt under the
  words counter. `LBLayout.feedTopBar` (76pt) names the top bar's height; `NewWordCard.counter`
  reads both. The round end and Your words keep `LBCard.stageTop`.
- A landscape clip's video starts 8pt under the counter (`ClipPage`, via the new `feedTopInset`
  environment value), and the right rail's gap drops from 10 to 4 on a landscape clip so it still
  starts under the video.
- `CardGameUITests.testDayBannerWaitsForTheClipAndTheCardClearsTheCounter`: no banner while the
  first card is up, the banner once the clip plays, the card's frame at least 12pt under the
  counter's. Passes on the Flow iPhone and the iPhone 17e.

## 09-12-2026, the study flow closes three gaps: the round's word comes back, a check plays before it asks, and the counter has its name

Gaps 1, 4 and 6 of `Docs/langbang/exercise-v1/STUDY-FLOW-AUDIT.md`, and the dictionary credits.

- Gap 1: `RoundPlanner.opening` in `LangBang/Domain/StudyRound.swift` follows content.md's opening
  rule. A round opens on the single new word that opens up the most later clips, at least
  `StudyRules.comesBack` (4); ties go to the commoner word, the shorter clip, then clip order. The
  old rule stays as the fallback. `Word.isContentWord` (`Core/Models/Content.swift`) says which
  words may open a round. For placement results 1 and 2 the first three rounds now teach 美味しい,
  食べる and うまい, where round 1 used to teach おつまみ and never say it again.
  `testThreeFullRoundsOnTheBundledContent` checks the words, the opening clips and how many of the
  ten clips after each card say its word (10, 8, 5 for result 2; 10, 7, 4 for result 1), the
  numbers `check_rounds.py` prints.
- Gap 4: a check plays its clip once with nothing over it. When the clip ends, `FeedViewModel`
  sets `Round.asking` and `TestPage` brings up the sheet; the clip rests on its last frame. "Play
  again" on the sheet (`replayTest`) plays it once more. With Reduce Motion the sheet fades in.
  `CardGameUITests.testACheckPlaysItsClipThenAsks` checks no answer shows before the clip ends.
- Gap 6: the words counter in `FeedView`'s top bar reads "Unique words seen" and sits under the
  level pill. "+10 EXP" pops beside the level pill now, the new-word card flies to the counter's
  new place (`NewWordCard.counter`), and the right-answer card to the level pill's
  (`RightAnswerPop.levelPill`). `CoreLoopUITests.testUniqueWordsSeenUnderTheLevel`.
- Credits: `SourcesView` gains a "Dictionary data" section with the attribution lines for Kanjium,
  KANJIDIC2, JMdict, KRADFILE and KanjiVG from content.md.
- Stills: `WalkthroughRecording.testFlowStills` takes the before and after shots on any build.

## 09-12-2026, word cards play as a card game: status, the turn, foil and four moments

Piece 2 of `Docs/langbang/exercise-v1/CARDS.md`, built from `cards.html` version 4, art direction B.
A card used to be a clip frame with a red line under it. Now it is a card you collect.

- Status: `LangBang/Domain/CardStatus.swift` (`CardStatus`, `CardKind`). A word's card is Common,
  then Rare, Epic and Legendary after one, two and three right answers. `WordRecord` gains
  `rightAnswers` and `needsRefresh`, read with defaults so saved records still load.
  `LevelChange` carries `fromStatus`, `toStatus`, `statusUp` and `reachedLegendary`.
- The card: `Presentation/Cards/WordCard.swift` (`WordCardFace`, `WordCardBack`, `UnmetCard`,
  `StampedDrawing`), sized and timed by `DesignSystem/Tokens/Cards.swift` (`LBCard`). New colours
  in `LBColor` and curves in `LBMotion`.
- The turn and the deal: `StageCard.swift`. The card flies in face down, turns over in 620ms and
  sways with the phone. Its shadow stays on the table.
- Foil: `CardFinish.metal` and `CardFinish.swift`. All four statuses run on shaders: paper grain,
  red sheen, holo and gold foil, lit by `TiltSource`.
- The moments: `NewWordCard.swift` (the card speaks, then flies into the words counter, which only
  counts it then), `TestPage.swift` (`RightAnswerPop`), `RoundEndPage.swift` (the hand and
  `LegendaryShowcase`) and `YourWordsView.swift` (status chips, unmet cards, a card dealt up large).
- Haptics: `CardHaptics.swift`, five of them (whoosh, thud, rise, tick, yes). `-traceHaptics`
  writes each one with its time to a hidden line for the UI tests.
- Reduce Motion, or `-reduceMotion`, sets `cardsStill`: cards fade in where they rest, with no
  flight, sway or burst.
- Gone: `MiniWordCard`, the test's result row with its clip frame, and the cheeky lines on the
  test sheet, the new-word card and the round end.
- Tests: `CardStatusTests` and `CardGameUITests`. `CoreLoopUITests` now waits on the status pill
  and opens the dictionary from the dealt-up card. `OnboardingUITests.placementAnswers` reads the
  placement words study.json asks now (rice, fried chicken), which had failed on main too.
- Fixed on the way: `ClipBlurBackdrop` sized its stack to the clip frame, which pushed cards and
  buttons off the screen, and a card's stamped drawing caught taps meant for the filters above the
  grid (`WordCardFace` now has a content shape).

## 09-12-2026, the dictionary gets pitch accent, kanji details and a grammar note for every line

Piece 1 of the card build, the dictionary half, for gap 5 in `STUDY-FLOW-AUDIT.md`. Data only, no
Swift.

- `scripts/content/fetch_dictionaries.py` (new) downloads Kanjium's `accents.txt`, KANJIDIC2,
  JMdict, KRADFILE and KanjiVG into a git-ignored `scripts/content/cache/` and writes
  `scripts/content/dictionary.json`. `scripts/content/dictionary.py` (new) merges it in on every
  `build_real.py` run.
- `words.json`: `pitch` on 135 of 165 card words; on every kanji entry `strokes`, `radical`,
  `strokePaths` (121 of 121), `frequency` (120), `examples` (117) and `partOf` (22).
- `clips.json`: `grammar` on all 79 lines, written in `scripts/content/grammar.json`. The 52 clips
  that had no `lines` got one line over all their tokens, which is what the app already showed.
- `check_content.py` checks pitch against the reading, strokes against paths, grammar parts against
  their line and the length limits, and prints the coverage and file sizes.
- `content.md` lists each dataset with its version, licence and attribution line.

## 09-12-2026, word cards get their kind and four more drawings

Piece 1 of the card build in `Docs/langbang/exercise-v1/CARDS.md`, the card half. Data and drawings
only, no Swift.

- `scripts/content/cards.py` (new) sets `cardKind` on all 165 words a card can show, and `art` on
  the 12 words with a drawing of their own. `build_real.py` calls `cards.apply()` in `build_words`,
  so a rebuild keeps both keys in `LangBang/Resources/Content/words.json`.
- Four new drawings for words that open rounds 1 to 6 and had none: `w_umai` (a fork with a
  sparkle), `w_reshipi` (a recipe card), `w_madamada` (an hourglass with sand still on top) and
  `w_tonikaku` (an arrow that hops a block). Pen code in `Docs/langbang/icons/picker.html`, exported
  by `build.mjs` to `icon-w_<id>.imageset`.
- The Thing suit (`ICONS.thing`) is a luggage tag now. As a gem block it read as the Rare gem.
- `Docs/langbang/icons/sheet.mjs` (new) draws every word drawing, suit and status icon at 128pt and
  46pt into `Docs/langbang/icons/cards-sheet.png`.
- `check_content.py` fails on a card word with no `cardKind`, a kind outside the seven, and an
  `art` with no matching imageset.

## 09-12-2026, word cards: B is picked, the card icons are in the app's assets, and the build is split

Andreas on version 4: "I think B is great, lets continue". Docs and assets only, no Swift.

- `Docs/langbang/exercise-v1/CARDS.md` records the pick (a big drawing, no panel) and gains "The
  build": three pieces, who owns which files, and the new optional keys (`cardKind`, `art`,
  `pitch`, the kanji details, a line's `grammar`).
- The three suits, the four status icons and the eight word drawings moved from
  `Docs/langbang/exercise-v1/cards-icons.js` into `Docs/langbang/icons/picker.html`, and
  `build.mjs` exported them to `LangBang/Resources/Assets.xcassets/Icons` as `icon-food`,
  `icon-place`, `icon-thing`, `icon-st1` to `icon-st4` and `icon-w_<word id>`. A word drawing keeps
  the whole 24 grid (`ART_BOX`), because the usual crop clipped the drumstick.
- `STUDY-FLOW-AUDIT.md` says where each gap now stands.

## 09-12-2026, word cards version 4: a card that turns like a card, and stamped drawings

Andreas on version 3: "the flip animation still sucks and I think the icons could be embossed on
the cards so it looks liek real cards". Then, on the sticker and the red line: "generally dont put
stickers and this red text thereo n the cards". Docs and a mock only.

- `Docs/langbang/exercise-v1/cards.html` is now version 4; version 3 moved to `cards-v3.html`. A
  card lands face down, lifts, turns 9° past flat and settles, over 620ms. Its shadow stays on the
  table, its face dims as it turns away and its 3pt edge shows side-on. A status change is three
  beats: onto its back, a charged tremble, round again with the new face.
- The drawings are stamped: raised black ink on Common, red, holo and gold foil above it, each with
  a lit rim, a small shadow and a streak of shine that moves with the tilt. The mark on the back is
  raised too. The paper is warm white with grain.
- Stickers and red lines are gone from every card moment: "New word!", "Legendary!", "Ooh, a tasty
  one.", "Clean round. That banged." and "Legendary. Look at you."
- `Docs/langbang/exercise-v1/CARDS.md` has the turn beat by beat, the new haptic (Rise), the
  decisions and three new stills: `cards-flip.jpg`, `cards-stamped.jpg`, `cards-v3-v4.jpg`. The
  other stills are retaken.

## 09-12-2026, a round's new word comes back in the clips after it

The study flow is meant to go: meet a word, keep running into it, then prove it. On main each round's
new word was in one clip of 50, so a learner heard it once and was tested on it after ten clips that
never said it. Now the first three rounds teach 美味しい, 食べる and うまい, and each is said in the
opening clip and in 4 to 10 of the ten clips after it, for a learner placed at 1 and at 2. Three
changes: a new opening rule in `scripts/content/check_rounds.py` (open on the word that opens up the
most clips, at least 4), written in `content.md` for the app to port; 美味しい, うまい and 食べる moved
to band 3 and めっちゃ to band 1, with ご飯 and 唐揚げ as the first two placement words; and 15 short
clips, real-51 to real-65, from the same Ryuji and Suit Travel videos, with 3 new words (全部, かける,
非常に) and 4 kanji. A beginner's first round now opens on a 2-word clip and no clip in it runs past 7
words. `check_rounds.py` checks all of that and prints the numbers.

## 09-12-2026, word cards version 3: thinner edges and a cleaner card

Andreas on version 2: "I dont think they do look as polished as they could and alos make the stroke
on edges smaller". Docs and a mock only.

- `Docs/langbang/exercise-v1/cards.html` is now version 3; version 2 moved to `cards-v2.html`. The
  frame is 2px (1.5px on small cards), the small text is one size, a hairline splits the word from
  its facts, the card's number sits in the bottom corner, the stamp is a solid sticker beside the
  drawing, and the shadow is one soft drop.
- Values taken from `Docs/langbang/research/card-foil-shaders.md`: Epic colours the paper only, a
  resting card sways 8°, blur is 24 over a clip and 14 over the collection.
- `Docs/langbang/exercise-v1/CARDS.md` carries the new values, the ask word for word and
  `cards-v2-v3.jpg`, the two versions side by side. The other stills are retaken.

## 09-12-2026, research: foil, holo and gold shaders for earned card statuses

Andreas picked earned statuses (every card starts Common and climbs to Rare, Epic and Legendary as
tests on its word go right) and asked to "research how to refine this better, especially the
shaders", with drawn icons instead of clip images and a "nice blur overlay" instead of flat black.
`Docs/langbang/research/card-foil-shaders.md` is that research, with a source on every claim.

- How real foil reads, in shader terms: a highlight that follows the hand, colour that shifts with
  tilt, and contrast between foil and not-foil. The grid at 112 pt shows each finish as a still.
- Three original `colorEffect` shaders (`sheen`, `holo`, `goldFoil`) with a `CardFinish` modifier,
  a precompile step and the three spots most likely to fail to compile. Nothing was compiled.
- A `TiltSource` on gravity with time-based smoothing and a slow re-centre, switched off under
  Reduce Motion, Low Power Mode, heat and in the background.
- Blur: blur the grid behind a dealt-up card, and over video blur the paused frame as an image,
  since a shader can't read the player and a material can't grow its blur. Values, accessibility
  fallbacks, a performance budget and a "Could not open" list.

## 09-12-2026, the app read against the Study Flow Narrative, and word cards as a card game

Andreas asked to "follow this doc and check how close our app is right now to this experience", and
for cards that "fly in, rotate, kind of like a cards game vibe" with "different statuses of these,
like a legendary card. A common card, rare". Docs and a mock only; no Swift changed.

- `Docs/langbang/exercise-v1/STUDY-FLOW-AUDIT.md`: the narrative line by line against `main`. The
  order of a round is right. The biggest gap is content: a round's new word is said in one clip of
  50, so the ten clips after the card never say it again. Six smaller gaps are in the app (the card
  is silent, the test asks before the clip plays, a thinner dictionary, the counter has no name,
  no easy first clip, 2T never shown), each with who fixes it.
- `Docs/langbang/exercise-v1/CARDS.md`: the plan for the cards. Andreas picked "B", a status that is
  earned, then asked for status icons, no clip photos on cards, refined shaders and blur in place of
  flat dark overlays. The plan holds the four rules that keep an earned status honest, the four
  statuses and their icons, what moves, the foil layers, haptics, copy, awkward cases and checks.
  Open: what a card shows in place of a photo (three ways, B recommended).
- `Docs/langbang/exercise-v1/cards.html`: version 2 of the mock, with dials and Copy config.
  `cards-v1.html` is the version the pick was made from. Stills: `cards-moments.jpg`,
  `cards-art-directions.jpg`, `cards-statuses.jpg`.
- `Docs/langbang/exercise-v1/cards-icons.js`: new pen code for three kinds (`food`, `place`,
  `thing`), four statuses (`st1` to `st4`) and eight word drawings (`w_oishii`, `w_saikou`,
  `w_karaage`, `w_kuukan`, `w_taberu`, `w_shiomusubi`, `w_akogare`, `w_gohan`).
- `Docs/checkpoints/2026-12-09-langbang-cards-and-audit.json`: decisions and what is open.

## 09-12-2026, onboarding gets Bang as its host, and the fun and craft passes

Andreas wanted an onboarding that is fun to go through, with Bang in it instead of a text mark.
This builds `ONBOARDING.md`'s "Fun pass" and "Craft pass" in voice A, "Bang talks back", against
`exercise-v1/onboarding-v2.html`.

- Bang hosts every screen: `OnboardingHost` and `BangCharacter` in `OnboardingBang.swift` draw one
  Bang above the steps. He flies between his places on a spring, talks when a screen opens, hops on
  a pick and shakes his head at a refusal. His line sits in a bubble beside him
  (`OnboardingFlow.say`, VoiceOver reads it out). The keyframes are the mock's (`BangPose`).
- The glossy mark: `BangArt.swift` draws the icon's two bangs as vector shapes (`BangFigure`,
  `BangMark`), and the text mark "¡!" is gone. On Hello the word pills drift through glass Bang,
  `TalkBang` on a paper path: `talkBang` in `TalkBang.metal` takes `bendStrength`, `through`,
  `paper`, `centre` and `box`, and their defaults leave Talk as it was (14 and 28%).
- Copy is voice A: each screen has Bang's opening line and an answer per pick
  (`OnboardingCopy`). Result reads "You're 92% ready to bang Japanese", the same for everyone, and
  Bang does the sum from the daily pick (`DailyGoal.wordsPerMonth`, tested in `DailyGoalTests`).
- Craft: headlines land word by word (`OnboardingHeadline`, a `TextRenderer`), rows rise in 45 ms
  apart, a pick punches to 1.04 and ticks, the main button sleeps in gray until a pick and wakes with
  a pop, and the track warms the flame from gray to red. The dials live in `LBOnboard.Dials`.
- Moments: bursts of small bangs on Hello, a right answer and Ready (`OnboardingBursts`); the Good
  news card drops in; Result counts up to 92; the reminder banner slides onto the lock screen;
  Ready's card turns over when the last button is held, with a rising buzz (`Haptics.startRise`).
  Six named haptics go through the haptics setting (`OnboardHaptic`).
- Eleven new icons (levels, reasons, daily goals) are in `Docs/langbang/icons/picker.html` and the
  asset catalogue. The reminder banner shows the real app icon (`AppIconArt`).
- Tests: `OnboardingUITests` walks the fourteen screens in voice A and checks Level's button stays
  asleep until a pick and that Bang's line changes. `WalkthroughRecording.testPickedStills` takes
  the stills that need taps, and `scripts/langbang-shots.sh` runs it.

## 09-12-2026, research: what makes words feel like a card game

Andreas wants the new-word cards and Your words to feel "really gamified", "fun and rewarding" and
"not boring": cards that fly in and turn, an icon each, a collection to enjoy, and statuses such as
common, rare and legendary. `Docs/langbang/research/card-game-feel.md` is the research for that
design, with a source on every claim.

- Rarity: fixed per word from its frequency band, three tiers (Common, Rare, Legendary), names kept
  out. Today's 196 non-name words split 159, 29 and 8. A foil finish is earned only by a right test
  answer that reaches level 4, and is never taken away. The hand-estimated bands have to be replaced
  by a real frequency list before rarity ships.
- The reveal: six beats per tier with durations, springs and the onboarding's named haptics, marked
  as proposals because no source gave timings and no footage was timed.
- The deal, the collection (a set per clip, silhouettes for the words a set lacks), the evidence on
  rewards and vocabulary recall, dark patterns, Apple's loot box rule and age rating questions, and
  the SwiftUI pieces the first research left out (a turn with a correct back face, dealing, a fan,
  a throw, shader licences).
- "Could not open" lists the blocked pages, the unwatched talks and the paywalled papers.

## 09-12-2026, the study flow builds and runs: tab bar, right rail, clips that repeat, How it works

PR #7 had never been compiled. It now builds on the Mac with no warnings, `swift test` passes 18
engine tests, and the UI tests pass on an iPhone 17 Pro simulator. After the first run on his phone
Andreas asked for "this nice navigation we had before", the buttons on the right ("That was good
UX"), a progress bar "like on Instagram above the action bar", and a Talk screen that "has to be
fun". This brings them in.

- Tab bar: `MainTabs` in `RootView.swift` is a `TabView` with Watch, Words and Talk, and
  `AppModel.tab` picks the tab. `FeedViewModel.hidesTabBar` hides it on the new-word card, the
  tests and the round end. The feed reads the bar's height through `feedBottomInset`, so the bottom
  row sits above the bar and the progress line runs along its top edge. `YourWordsView` keeps
  Settings and loses its Talk button; `-words`, `-settings` and `-talk` open their tab.
- Right rail: `RightRail.swift` brings back Banger, Replay, 0.75x, Subtitles, Share and More as a
  column of glass buttons. `ClipPage` shows only the speaker and topic in its bottom row, and a
  landscape clip sits higher so the rail clears it.
- Clips repeat until a swipe: `ClipPlayer.repeats`, `onMark` and `markShare` count a clip once at
  80% and give its EXP once (`FeedViewModel.count`). Hands-free (`LearnerPreferences.handsFree`,
  off by default, a switch in `MoreSheet` and Settings) plays each clip once and moves on. The old
  `autoplay` value is not read, so nobody starts hands-free. `NewWordCard` always counts down and
  holds while touched; a test moves on 1.5 seconds after an answer; with hands-free off the round
  end waits for Next word.
- Onboarding has fourteen screens: `HowItWorksStep` after Good news, copy in
  `OnboardingCopy.HowItWorks`. Travel is a live topic on Topics (`OnboardingSamples.soonTopics`
  keeps Music and Comedy).
- Talk: once a conversation starts, Bang moves closer and the status and word chips fade, leaving a
  speech bubble with Bang's line (`TalkView`).
- Names: a proper noun reads "Name" on the new-word card and "name" in the dictionary
  (`Word.kind`, `DictionarySheet`).
- Fixes: answer buttons, the test page and the round end keep their own accessibility ids
  (`.accessibilityElement(children: .contain)`); a hidden feed no longer counts a clip; word cards
  in Your words stop catching taps meant for the filters (`contentShape`); the Ready step's level
  line no longer warns.
- Tests: `testThreeFullRoundsOnTheBundledContent` plays three rounds on the real `clips.json` from
  the default placement; `testHandsFreeStartsOffEvenWhenTheFirstBuildSavedItOn`. The whole-round UI
  test swipes between clips, `testHandsFreeFromMoreMovesOnByItself` is new, and the onboarding tests
  walk fourteen screens. `-more` opens the More sheet for a still.
- Stills in `Docs/langbang/screens/exercise-v1/` from `scripts/langbang-shots.sh`, recordings in
  `exports/langbang-round.mp4` and `exports/langbang-onboarding.mp4` from
  `scripts/langbang-walkthrough.sh` (`LANGBANG_TAKE=Round` or `Onboarding`).

## 09-12-2026, onboarding v2: thirteen steps on paper, and a daily goal in rounds

Andreas asked for the onboarding to be redone on TunnelVision's structure, with reviews, and more
on the nose. `Docs/langbang/exercise-v1/ONBOARDING.md` and `onboarding.html` set the screens; this
builds them in the "On the nose" voice on paper. Written on the devbox without Xcode: nothing here
has been compiled for iOS yet (PR #7).

- Onboarding (`LangBang/Presentation/Onboarding/`): `OnboardingFlow` holds the answers and the
  step order; `OnboardingView` draws the top bar, the push between steps and the pinned button.
  `HelloStep`, `CheckStep` (was `PlacementStep`), `GoodNewsStep`, `BuildingStep`, `ResultStep`,
  `ReviewsStep`, `ReminderStep` and `ReadyStep` are the screens with their own motion;
  `OnboardingParts` has the heading, `OptionRow`, `ChoiceChip`, `BangPillStyle`, `ReviewCard` and
  the 40 ms rise. Every line is in `OnboardingCopy`; the made-up reviews, rating and learner count
  are in `OnboardingSamples`. `WelcomeStep`, `PlanSteps` (Plan and the old reminder) and
  `TryItStep` are gone, and so is `-triedWord`.
- Daily goal: `DailyGoal` is 1, 3 or 6 rounds; a goal saved in clips (10, 25, 50) loads as the
  nearest (1, 3, 6). `PracticeDay.rounds` counts finished rounds, `AppModel.finishRound` lands the
  goal sticker on the round that reaches it, and `GoalBar` and Settings say rounds. Engine test:
  `testAClipGoalFromBeforeLoadsAsTheNearestRoundGoal`.
- The reminder names the newest word (`Reminders.message(word:)`, `AppModel.newestWord`) and is
  rescheduled when a word is collected. `AppModel.topicPhrase` is gone.
- Tokens: `LBOnboard` (sizes), and paper colours, `LBFont.headline` and onboarding motion in
  `Brand.swift`. `FlowLayout` gains `leading`. `TopicList.toggling` is the one topic pick rule.
- Sources says the reviews, rating and learner count are made up for the demo.
- Tests: `OnboardingUITests` walks all thirteen steps twice (Check skipped, Check passed on all six
  words) and ends on the first new-word card; the other UI tests, `WalkthroughRecording` and
  `scripts/langbang-shots.sh` follow the new steps.

## 09-12-2026, the feed plays rounds: a new word, ten clips, five checks

The design exercise asks for a study flow, and `Docs/langbang/exercise-v1/PLAN.md` sets its rules.
The feed used to save a word and bring it back two clips later. Now it plays rounds. A trading card
introduces each unknown word in the opening clip, ten clips follow without an unknown word, and five
tests check the words on a paper sheet. Every word has a level from 1 to 4. EXP fills a level ring
in the top bar.

- Engine: `RoundPlanner`, `StudyRules`, `Exp`, `RoundPlan`, `TestQuestion` and `SeededGenerator` in
  `LangBang/Domain/StudyRound.swift`; `LevelChange` and the `LearnerState` round methods in
  `LangBang/Domain/StudyProgress.swift`. `LearnerState` keeps `words: [String: WordRecord]` and
  migrates the old `saved` and `known` keys. `ReturnRule`, `FeedOrder` and `WordStatus` are gone.
  `Package.swift` and `LangBangTests/` test the engine with `swift test`.
- Feed: `FeedViewModel` runs a round as pages (clip, tests, round end); `FeedView`, `ClipPage`,
  `SubtitleLine`, `MoreSheet`, `NewWordCard`, `MiniWordCard`, `TestPage`, `RoundEndPage` and
  `ClipFrame` draw it. The right rail, the tab bar, the floating word card, `SentenceShapeStrip`,
  `ConfirmBadge`, `TodayRing` and `SavedView` are gone.
- `DictionarySheet` (Meaning, 日本語, Kanji, Grammar) replaces the word card. `YourWordsView`
  replaces Saved and holds Talk and Settings. `ProgressPage` and `ProgressSheet` open from the level
  pill and Settings.
- Onboarding gains `PlacementStep`, which writes `placementBand`. `SourcesView` says what a model
  wrote. `LBIcon` gains eight glyphs (banger, report, auto, level, seen, test, levelup, more), and
  `LBColor` gains the paper tokens.
- UI tests, `scripts/langbang-shots.sh` and `WalkthroughRecording` walk the new flow.
  `CoreLoopUITests.testAWholeRound` plays one round end to end.

Written on the devbox without Xcode. Nothing here has been compiled for iOS yet; see PR #7.
## 09-12-2026, Travel is a topic you can pick in onboarding

The content grew to 50 clips and gained a fourth topic, travel. The fun onboarding mock
(`Docs/langbang/exercise-v1/onboarding-v2.html`) and its plan now show Travel as live, with a line
for Bang, and Music and Comedy as "soon". `Docs/checkpoints/2026-12-09-langbang-fun-onboarding.json`
records today's decisions and what is still open. No app code changed.

## 09-12-2026, 27 more real clips, and a check that the study rounds fill up

The study flow needs ten clips with no new word in every round, and 23 clips ran out inside the
first round. real-24 to real-50 are new: Ryuji's curry, ginger pork, omurice, French toast and
abura soba videos (CC BY 4.0) and Suit Travel's Nara, Ōkunoshima, Jigokudani and Tohoku trips
(CC BY 3.0), all from Wikimedia Commons with credits in `clips.json`. 50 clips in all, 27 of them
landscape and 13 with two or three lines. They add 53 words, 26 kanji and a `travel` topic.
`scripts/content/check_rounds.py` plays three rounds from the default placement, and one round from
results 1 and 3, by the rules in PLAN.md, and fails when a round comes up short or reuses a clip.
`sources.py` writes the source files one entry per line; `build_real.py` decodes from the top when a
clip starts in the first two seconds, which avoids a broken seek in one transcode. Timings are
from speech-to-text, not from listening; `content.md` says which.
## 09-12-2026, the plan for an onboarding that is fun

Andreas found the onboarding bare: no fun, no custom icons, no movement, no vibration, and a voice
that was too tame. `Docs/langbang/exercise-v1/onboarding-v2.html` is a mock that plays: Bang, the
real mark, hosts every screen and answers each pick, rows and headlines spring in, the top bar warms
up, and the last button throws a burst of small bangs. `Docs/langbang/exercise-v1/ONBOARDING.md`
gets a "Fun pass" section with the copy, eleven new icons
(`Docs/langbang/exercise-v1/onboarding-icons.js`), every move with its values, seven haptics and the
awkward cases. It is built together with the craft pass, after the first build merges. No app code
changed.

## 09-12-2026, the plan after the first run on the phone

Andreas ran the first build on his iPhone and was confused: the tab bar was gone, clips moved on by
themselves before he could read them, and the onboarding never showed how the app works.
`Docs/langbang/exercise-v1/PLAN.md` now keeps the tab bar (Watch, Words, Talk) and has a clip repeat
until the learner swipes on, with hands-free as a switch that starts off.
`Docs/langbang/exercise-v1/ONBOARDING.md` gains a fourteenth screen, How it works, drawn in
`Docs/langbang/exercise-v1/onboarding.html`. No app code changed.

## 09-12-2026, the plan for glass and the real Bang in onboarding

Andreas kept the thirteen onboarding screens and their copy as drawn and asked for them at a higher
level of craft: glass that refracts, and the real Bang icon on the notification.
`Docs/langbang/exercise-v1/ONBOARDING.md` gets a "Craft pass" section: the real app icon replaces
the text mark on Reminder, Hello and Ready, `TalkBang` stands over the drifting pills on Hello so the
words bend through him, `TalkBang.metal` gets a light-ground path, and the tiles and buttons use the
existing `glassEffect`. No app code changed.

## 09-12-2026, research on component libraries and crafted motion in SwiftUI

Andreas asked for deep research on high quality Swift component libraries and on resources for
crafted animation, for the collectible word cards, Banger, the level-up pop, countdowns, the round end
and the redone onboarding. `Docs/langbang/research/swiftui-craft.md` holds the answer: over 30 libraries
checked against their licence, minimum iOS and last release (the verdict is to add none now), Apple's
APIs by job with the iOS version each needs, a technique for each LangBang moment with untested Swift
and Metal sketches and what each does under reduced motion, a reading order, reference apps (CapWords
and Balatro first), and what could not be verified, X included. No app code changed.

## 09-12-2026, the plan for a longer, cheekier onboarding

Andreas asked for the onboarding to be redone on TunnelVision's structure, with reviews, and in a
voice that is on the nose ("Ready to bang?", "language learning with benefits").
`Docs/langbang/exercise-v1/onboarding.html` draws thirteen screens in two voices, and
`Docs/langbang/exercise-v1/ONBOARDING.md` sets the flow, the copy, what each screen takes from
TunnelVision, the motion, and the checks. The reviews, rating and learner count are made up for the
demo and the plan says so. No app code changed.

## 09-12-2026, eight clips show their whole wide frame

The study flow shows clips of both shapes, and the bundle had only portrait crops. real-11,
real-14 to real-18, real-19 and real-20 are cut again from their Commons transcode at 1280 by 720
with no crop, so the Tokyo walks show the city and the i☆Ris clips show all three members. Their
`width` and `height` in `clips.json` now read 1280 and 720; ids, sentences and token timings did
not change (the new audio matches the old cut exactly). `build_real.py` takes `"landscape": true`
on a source clip and `--only=` to cut a few clips. Contact sheets are in `content/contact-sheets/`.

## 09-12-2026, the clip data carries what the study flow needs

The study flow in `Docs/langbang/exercise-v1/PLAN.md` needs more from each clip and word than v0
kept: romaji and a short meaning under every word, the clip's shape, its lines, a Japanese
definition, kanji and grammar for the dictionary tabs, one spelling per part of speech, and a
placement test. `scripts/content/build_real.py` now writes `width`, `height` (read off each mp4),
`lines`, and per token `romaji`, `gloss` and `form` into `clips.json`; `definitionJa`, `kanji` and
`grammar` into `words.json`; and a new `study.json`. The values live in `content/real.source.json`,
`content/words.source.json`, the new `content/kanji.source.json` and `content/study.source.json`.
`scripts/content/check_content.py` checks the bundle against the plan and exits 1 on any problem;
`scripts/content/sources.py` keeps the source files in their one-item-per-line layout, and
`scripts/content/kana.py` drafts romaji. Every key is an addition, so the app on `main` still
decodes both files. `Docs/langbang/exercise-v1/content.md` explains the keys, how to add a clip and
what a native speaker should check.

## 09-12-2026, the plan for the study flow from the design exercise

Jannik's design exercise asks for a study flow the feed does not have yet: a new-word card, one clip
with one new word, ten clips with none, five tests, then again, on clips of both shapes.
`Docs/langbang/exercise-v1/proposals.html` holds the six options Andreas chose from. He picked B
with collectible word cards, the icons from D and today's top bar with the level and EXP in it,
drawn as option F. `Docs/langbang/exercise-v1/PLAN.md` turns that into rules for a round, the new
keys in `clips.json` and `words.json`, a new `study.json`, the screens, and two halves of work with
the checks each one has to pass. No app code changed.

## 08-12-2026, Bang's mouth says each vowel, and Talk loses its title

Andreas took the talking bang recommendation and asked for the "Talk" title to go ("we dont need
that tbh"). The glass bang is now the Talk tab's only character; `TalkOrb` is deleted. `TalkView`
has no `NavigationStack` or title, since the tab bar already names the screen.

The ! dot now takes the shape of each vowel Bang says. A test call showed the agent's `audio`
events carry `alignment` (characters with start times and durations). `Core/Services/LipSync.swift`
reads each chunk with `CFStringTokenizer`'s Latin transcription, so kanji get readings
(今日 is kyou), and spreads each word's vowels (a, i, u, e, o, and closed lips) over the time its
characters take. The agent sends a reply faster than it plays, so loudness and mouth shapes now
run on the audio player's clock: `ConversationAudio.play` places each chunk after what is queued
and returns a 40 ms loudness envelope, and `Conversation.heardNow()` reads the playhead minus the
output latency every frame (the wall clock stands in on the simulator, which reports no render
time). Bang's voice gets a gain of 18, three times the mic's, because his loudest syllable only
reached 0.25 before. `TalkBang` turns the shape into the dot's width and height, opened further by
loudness, and passes it to `TalkBang.metal` as `mouth`. `-talkBang demo|idle|listening|speaking`
still plays Bang without a call; speaking now replays the real first line with its real timings.
`-talkBang 1` is gone. Stills: `Docs/langbang/talk-bang/states.png`, `mouth.png` and
`mouth-live.png` (a live call on the simulator).

## 08-12-2026, fifteen more real people

The feed had eight real clips, none of them in Tokyo life, so a Tokyo feed kept borrowing food
clips and few words came back in a second clip.

- **Clips real-9 to real-23.** Five food clips from Ryuji's cooking videos, five Tokyo clips from
  Suit Travel's walks (Tokyo Station, Asakusa, Marunouchi, Odaiba), five anime clips from i☆Ris,
  Jun'ichi Kanemaru and Ryozo Tsujimoto. All are CC BY on Wikimedia Commons, one sentence each,
  2.6 to 5.2 s, cropped to 9:16 round the face and clear of burnt-in subtitles.
- **Words that come back.** 唐揚げ, 東京 and 来る now appear in two clips inside their topic, and
  美味しい, 本当に, 好き, 行く, 今日, 思う and others recur across topics. 57 new words in
  `content/words.source.json`, each content word with a `gloss`.
- **Timing.** Every token was checked against faster-whisper word times (medium model); starts sit
  within 0.15 s, with five set by hand where the model was unsure.
- Files: `content/real.source.json`, `content/words.source.json`, the generated `clips.json` and
  `words.json`, `Resources/Content/Clips/real-9.mp4` to `real-23.mp4`, and the contact sheet
  `Docs/langbang/screens/real-clips-sheet.png`. Sources lists the new speakers from the clip data,
  so `SourcesView.swift` needed no change.

## 08-12-2026, LangBang draws its own icons

Andreas picked direction A ("Lets do A, its cool!"). The tab bar, the feed rail, the Caught counter
and toast, the word cards, the Saved rows and the Settings button now use LangBang's own icons in
place of SF Symbols, so the app stops looking stock where people look most.

- `DesignSystem/Components/LBIcon.swift`: the twelve icons as one enum. `image(_:)` draws one at a
  point size; `iconPress(_:trigger:)` plays its one move when the control is pressed (Replay turns
  back, Share nudges out, 0.75× creeps, Line drops, the rest pop). Reduce Motion skips it.
- `Resources/Assets.xcassets/Icons/`: template SVGs, one path each, written by
  `Docs/langbang/icons/build.mjs` from the picker's geometry and cropped to the art so tab bar glyphs
  match SF Symbols in size.
- State reads by tint, never a new glyph: Line and Save word keep the same icon when saved, and the
  subtitles button dims to gray when off instead of swapping to an outline.
- Touched: `App/RootView.swift` (tab icons only), `Presentation/Feed/RightRail.swift`, `FeedView.swift`,
  `ClipPage.swift`, `Presentation/Saved/SavedView.swift`, `Presentation/WordCard/WordCardView.swift`,
  `FloatingWordCard.swift`, `DesignSystem/Components/ConfirmBadge.swift`.
- Before and after: `Docs/langbang/icons/app/`.

## 08-12-2026, three directions for LangBang's own icons

The app still reads as stock SF Symbols. `Docs/langbang/icons/inventory.md` lists every symbol in
`LangBang/` and picks the twelve worth replacing: the three tabs, the five rail buttons, Caught,
the streak, Hear it and Settings. `Docs/langbang/icons/picker.html` draws them in three directions,
on mock-ups of the feed and the Saved tab at 1x and 3x, at rest and selected, with dials and a Copy
config button. A builds every icon from the ¡! mark's tapered stroke and round dot. B is chunky and
rounded with a glass shine. C is cut in facets and tilted, like the stickers. A is recommended.
`build.mjs` exports the SVGs to `bang/`, `glass/` and `sticker/`, and `shoot.mjs` takes the
screenshots. Nothing in the app changes until the pick.
## 08-12-2026, Bang talks as a glass bang (prototype)

The Talk tab's red orb can now be the icon's two glass bangs, behind `-talkBang 1`. The orb stays
the default. `Presentation/Talk/TalkBang.metal` draws the bangs from a distance field with a
`.layerEffect` shader: bevel, the icon's gradient, a thin lit edge, a rim, one specular, a caustic
and grain. `Presentation/Talk/TalkBang.swift` gives it three states. At rest it breathes in dark
ruby glass. Listening, it leans in and the ¡ dot nods with your voice. Speaking, the bars stretch
and bounce apart, the ! dot opens like a mouth, and the glass lights red with Bang's voice.
`TalkBangDemo` fakes the loudness for stills (`-talkBang demo`, or `idle`, `listening`,
`speaking` to hold one). `LaunchOptions.talkBang` parses the flag; `TalkView` picks the orb or the
bang and lets the demo set the status line. Research and the recommendation:
`Docs/langbang/talk-bang/research.md`. Building needs Xcode's Metal toolchain
(`xcodebuild -downloadComponent MetalToolchain`).

## 08-12-2026, the README is about LangBang

Andreas asked for the repo's README to show the latest app and say what LangBang is and how it
works, matched to the call with Migaku on 08-12-2026.

- `README.md` now describes LangBang: why it exists (Migaku works but takes effort; LangBang aims
  to be as easy as Duolingo and still teach), the six parts of the loop from onboarding to Talk,
  what's real and what's a stand-in, how to run it and where things are.
- TunnelVision's README moved to `Docs/TunnelVision.md`, with its image paths fixed.
- `scripts/langbang-shots.sh` takes a Talk screenshot too and uses the topics that exist (food,
  anime). Every screenshot in `Docs/langbang/screens/` is retaken from today's build.
- Sources no longer says "59 sample words"; the dictionary has 154 after the real-clips merge.
- Rebased on the stickers merge: the README covers the floating word card, the stickers and the
  streak flame, and the shots add the sticker shelf (`-seedAwards`) and a landing sticker.

## 08-12-2026, the word card floats in the thumb zone

Andreas asked for floating variants, then picked D. In the feed, tapping a word now opens
`Presentation/WordCard/FloatingWordCard.swift` instead of a sheet: a compact card just above the
tab bar with the word, its one meaning in this clip, a hear-it button, and Save beside "I know this"
under the thumb. The subtitle line with the word marked stays in view above it, and tapping
outside closes it. The Saved tab keeps `WordCardView` as a sheet, since there is no clip behind
it there. The other five variants and the `-cardVariant` flag are gone; their stills stay in
`Docs/langbang/screens/word-card/`.

## 08-12-2026, three word card variants to pick from

The crit on the word card found that the sentence the word came from is hidden behind Save, and
two meanings compete. Andreas picked those two to work on. `Presentation/WordCard/WordCardVariants.swift`
has three answers behind `-cardVariant a|b|c`: A puts the sentence on top and folds the
dictionary away, B makes the meaning the headline on a shorter sheet, C drops the sheet for a card
over the paused clip above the real subtitles. The real `WordCardView` is unchanged until the pick.
Stills: `Docs/langbang/screens/word-card/`.

## 08-12-2026, the streak catches fire

Andreas asked for "some liek fire animation or smth for the streaks like we had in tunnelvision app
just reskinned or redevelop it".

- `DesignSystem/Effects/Flame.swift`: TunnelVision's Rive flame redrawn in SwiftUI in the icon's red,
  so LangBang takes on no Rive dependency for one effect. Three swaying tongues with side licks and a
  curled tip, a glow, and embers. Gray while the streak waits on today; the red grows up out of the
  gray base on TunnelVision's ignition spring.
- The day banner lights it as today's stamp turns red and lets it burn while the banner is up. The
  streak card on the Saved tab sits it on the number's baseline: gray until today counts, then red
  and still. It flickers only during the banner, never at rest, and stays still under Reduce Motion.

## 08-12-2026, stickers that land for every milestone, and a shelf to keep them

Andreas said the "¡5! clips in a row" stamp read flat and asked for "custom stickers for each stuff
in the row so dopamine its going high", plus awards. He picked the die-cut direction in the picker,
tuned it, and asked that nothing be Japanese-only.

- **Nine stickers.** `Domain/Award.swift` names them (5, 10 and 25 clips in a row, daily goal, first
  save, first catch, 3 and 7 days in a row, first words) with their copy. `Presentation/Stickers/
  Sticker.swift` draws each in code: its own die-cut silhouette, a white edge, a small tilt, red vinyl
  or white paper, a shine band, and marks that are numbers, ¡! and symbols, never one language.
- **The landing.** `CelebrationStamp` in `Presentation/Feed/Celebration.swift` replaces the dark box.
  Stickers slap down on Andreas's spring (stiffness 280, damping 19), shine once, burst ¡! pieces and
  thump; the goal stamps and squashes, the first save peels on. The big three flush the edges red.
  It sits above the subtitles now. Reduce Motion keeps the sticker and the haptic. No sound.
- **Earning.** `AppModel.earn(_:count:delay:)` records first-earned dates in `LearnerState.awards`
  and lands the sticker. Streak stickers wait for the day banner, the first save waits for the card
  to close. The first catch lands its sticker in place of the "Caught one" toast; later catches keep
  the toast. `resetProgress` clears the shelf.
- **The shelf.** `Presentation/Stickers/StickerShelf.swift` on the Saved tab under the stats: "Your
  stickers, 5 of 9", earned in colour, locked as dashed outlines with their name.
- **Not wired:** First words. Talk belongs to another session; it needs `app.earn(.firstWords)` on
  the first user transcript.
- Launch flags `-sticker`, `-count`, `-seedAwards`. `testStickerLandsAndGoesOnTheShelf` lands one and
  checks the shelf; the core loop test now waits for the first-catch sticker. Brainstorm:
  `Docs/langbang/stickers-brainstorm.md`, stills in `Docs/langbang/screens/stickers/`.

## 08-12-2026, the opening hits harder in the hand

Andreas wanted more vibration on load, more oomph.

- `Haptics.open()` is split into `flight()`, a swell that builds to 70% while the bangs fly in, and
  `impact()`, the heaviest pattern in the app: a sharp crack and a deep thud at full strength
  together, a low rumble that dies over 0.3s, and two aftershocks as the bangs settle.
- `Preloader.play()` fires `impact()` on the frame the bangs meet instead of scheduling it from
  the start, so a late frame can't put the hit out of step with the picture. `Haptics.warmUp()`
  starts the engine while the app loads, so the first beat isn't late either.

## 08-12-2026, the bangs slam in from the sides

Andreas wanted the two exclamation marks to fly in from left and right and bang together, then
get out of the way, with no dark background over the app.

- **Fly-in.** `Presentation/Preloader.swift` cuts the glass picture into its two bangs along their
  own outlines (`BangsShape`, one part each) and flies them in from the screen edges on a short arc,
  speeding up into each other over 0.24s. The black launch colour clears under them, so they land
  on the live feed. The portal and the dark centre are gone.
- **Impact.** They squash wide for 60ms and spring back, `bangBurst` throws red pieces, and
  `Haptics.open()` now swells during the flight, hits hard on contact and rebounds lightly.
- **Exit.** After about 0.4s they shrink back into the screen and fade over 0.2s.
- **Launch screen.** It is plain black now (`LaunchBackground` colour), since the bangs start off
  screen. `LaunchMark` is rendered at 960px for the larger 320pt bangs.
- **Steadier start.** The preloader waits for ten smooth frames instead of three. With three, a
  second freeze while the first clip loaded swallowed the whole flight in testing.

## 08-12-2026, a sharp window onto a dim feed

Andreas wanted a dark overlay in the middle while the app shows through, so the opening feels
more immersive and less blurry.

- **Sharp edges.** The cut-out was the 600px launch picture scaled 30 times, so its edges went
  soft. `BangsShape` in `Presentation/Preloader.swift` draws the icon's own vector path at full
  size on every frame, so the window stays crisp however large it grows.
- **Dark centre.** A radial shade (70% black in the middle, clear at the edges) sits over the
  feed while the bangs open and lifts over 0.6s from 0.4s in, so the feed brightens from the
  middle out.
- Clip and frame sheet re-cut.

## 08-12-2026, the opening breathes in, then pushes through

Andreas said the preloader felt stiff and the phone should buzz a little.

- **Wind-up.** `Preloader.play()` pulls the bangs in to 90% with a 4 degree tilt over 140ms
  before they open, so the move has somewhere to come from.
- **Even zoom.** A new `Zoom` modifier scales by 30 to the power of the progress, so the growth
  looks constant to the eye instead of slow then sudden. It runs on a damped spring (0.62s,
  0.92), the lit red fades over 0.2s and the black melts over 0.45s.
- **Haptic.** `Haptics.open()` in `DesignSystem/Effects/Bang.swift` is a soft rising rumble that
  lands on one firm tap as the bangs open. Reduced motion keeps the haptic and fades.
- `exports/langbang-preloader-3s.mp4` and `Docs/langbang/screens/preloader-frames.png` re-cut
  from the new build.

## 08-12-2026, the app opens through its own bangs

Andreas asked for a preloader like TunnelVision's, smoother, with the glass bangs from the icon
rather than flat ones.

- **Launch screen.** `scripts/render-icon.mjs` also writes `Assets.xcassets/LaunchMark`, the
  icon's glass bangs with their gloss at 200 points, from the same picked SVG. The system launch
  screen shows it on black (`INFOPLIST_KEY_UILaunchScreen_UIImageName`).
- **Preloader.** `Presentation/Preloader.swift` starts on that same picture, so the hand-off is
  invisible. It waits until the app has finished loading its first clip (three quick frames in a
  row), because an animation started while the main thread is busy gets skipped. Then the bangs
  become a cut-out and grow on one ease-out curve (0.22, 1, 0.36, 1 over 0.9 s) while the red fades
  in 0.22 s, so the app shows through them. Reduce Motion fades instead; `-freezeAt` stills skip it.
  Mounted in `LangBangApp`, hit testing off.
- Clip: `exports/langbang-preloader-3s.mp4`. Frames: `Docs/langbang/screens/preloader-frames.png`.
- Phone builds: signing uses the personal team `7D4HR3NVBC`, passed on the command line, not stored
  in the project.

## 08-12-2026, real people only, English under every word, and rewards that land

Andreas asked to drop the synthetic clips, make the feed "more dopamine", and show an easier
English preview.

- **Real people only.** `build_real.py` now writes only the real clips; the 15 voiced clips and their
  mp4s are gone. A topic shows only once it has clips (`ContentLibrary.bundled`), so Tokyo life is
  hidden until real Tokyo footage lands (an agent is sourcing more). `FeedOrder` plays the picked
  topics first, then the rest, so a small topic still has a feed. Try it, the Saved seed and the
  onboarding jump now use real clips.
- **English under every word.** With English on, each word carries a short label under it
  (`Word.gloss` in `words.source.json`, else the first sense of its meaning here), and the full line
  sits in a dark box below. English is now on by default unless the level is "I can follow along".
- **Rewards.** `Presentation/Feed/Celebration.swift`: a ring in the top bar fills with today's clips
  and pops on each one, turning red with a check at the goal. Every fifth clip a "¡5! clips in a row"
  stamp springs in with ¡! pieces, an edge flush and a thump; the goal gets a louder red stamp. The
  wordmark left the top bar to make room.
- **Counting bug.** Today's clips jumped by two to four per swipe: `MainView` built a new
  `FeedViewModel` on every root redraw, and each throwaway model reported the first clip as viewed.
  The model is now created once, the feed reports a visit once, and `testSaveReturnAndCatch` fails
  if opening a card counts a clip again. The old 1.5 s dedupe in `AppModel.clipStarted` is gone.
- Tests follow the real clips: the return loop saves 僕, said in two anime clips.
- Walkthrough: `exports/langbang-walkthrough-real-105s.mp4`.

## 08-12-2026, talk tab and real people up front

Andreas asked for a third tab with an agent to talk to, "like a globe glowing red", and then said he
still could not see the real clips in the feed.

- **Talk tab.** `Presentation/Talk/TalkView.swift` is one red orb, the start button and the saved
  words Bang will use. `Core/Services/Conversation.swift` talks to a public ElevenLabs agent
  (`agent_7601m9bgd43kfrbb7g9xg21am35q`, Fumi's voice, no key in the app) over one WebSocket: mic in
  as 16 kHz PCM16 with echo cancellation, Bang's reply played through a player node, captions from
  the agent and transcript events. The orb sits still at rest, breathes while a call is live and
  swells with whoever is talking; Reduce Motion keeps it still. The agent asks short questions with
  the learner's saved words and level, which go in as dynamic variables. Microphone string in the
  build settings, `-tab talk` launch flag, credit on the Sources page.
- **Real people lead the feed.** They were queued after five voiced clips per topic, and Tokyo life
  had none, so a Tokyo feed never reached one. `FeedOrder` now alternates voiced and real clips from
  the second swipe, and a topic without real clips borrows them from the others. Clips carry
  `realPerson` (written by `build_real.py`).
- **Word helpers.** `Word.written` and `Word.reading` replace the ruby parsing repeated in views; the
  Talk chips showed raw `{美味|おい}しい` markup before.
- **Tests.** `TalkLive` calls the real agent and waits for Bang to speak (skipped unless
  `LANGBANG_LIVE=1`). The save, return and catch test no longer assumes a fixed clip order.
- Clip: `exports/langbang-talk-orb-18s.mp4` (silent, the simulator recorder takes no audio).

## 08-12-2026, progress, settings and a plan-making onboarding

Andreas asked for the rest of the app refined the way TunnelVision does it: a streak and progress that
feel good to look at, a settings screen, and an onboarding with TunnelVision's conversion beats.

- **Progress.** `Presentation/Progress/ProgressViews.swift`: `StreakCard` (days in a row, this week as
  a strip with each run joined into one pill, today against the daily goal), `KnowStats` (words you
  know, words saved, minutes listened), `DaysSheet` (longest run, a month calendar) and
  `DayStartBanner`, which drops in on a new day's first clip, stamps today red with a burst and the
  new `Haptics.streak()`, and leaves on its own. A missed day starts a new count: no freezes, no
  warnings, per `research-gaps.md`. The streak math is `Domain/PracticeCalendar.swift`.
- **Tracking.** `LearnerState` gains `days` (clips and seconds per calendar day) and `preferences`,
  with decoding that tolerates older files so nobody loses saved words. `AppModel.clipStarted` counts
  each feed clip through a new `EventLog.onLog` hook, so the feed needed no change. Minutes credit the
  time a learner stayed on a clip, at most its two plays.
- **Settings.** `Presentation/Settings/SettingsView.swift`, from the gear beside Sources on Saved:
  language, level, topics, daily goal, a daily reminder (`Core/Services/Reminders.swift`, a local
  notification that asks permission only when switched on), subtitles and speed a clip starts with,
  haptics (`Haptics.isEnabled`), Sources, reset progress with a confirm, version. Switches and
  segments are drawn in white so red stays for rewards.
- **Onboarding.** `OnboardingView` now runs welcome, language, level, why you're learning (picks the
  first topics), topics, daily goal, your plan (`PlanStep`: the picks read back and how the method
  works, no invented numbers), a reminder offer (`ReminderStep`: the notification as it will read and
  five times), then try it. `-onboardingStep 0...8` jumps to any of them.
- **Tests and stills.** `ProgressSettingsUITests` walks the whole onboarding to day one and checks
  Settings survive a relaunch; `CoreLoopUITests` and `WalkthroughRecording` take the new steps.
  `scripts/langbang-shots.sh` adds the new steps, the new-day banner, the calendar and Settings, with
  new launch options `-seedDays`, `-settings` and `-days`.

## 08-12-2026, real voices

Andreas asked for ElevenLabs voices instead of Apple's, and for real people in the feed.

- **Voices.** `scripts/content/tts_elevenlabs.py` speaks every sentence with an ElevenLabs voice per
  topic (Fumi, Ishibashi, Kano), sending the kana reading so no kanji is misread, and writes the same
  `.caf` and marks files as `tts.swift`. Word timings come from ElevenLabs' character timestamps.
  `build_clips.py` takes the voice credit from the marks file. Checked by transcribing every clip back
  with Whisper medium.
- **Real people.** Eight one-sentence clips from Wikimedia Commons (a cooking YouTuber, two SEGA voice
  actors), hand-tokenised with furigana, 40 new dictionary words. `content/real.source.json` and
  `scripts/content/build_real.py`, which runs after `build_clips.py`. Credited on the Sources screen.

## 08-12-2026, calmer red and the walkthrough

Andreas said the red must not get cheap, and asked for a full walkthrough recording and more research.

- **Red, less of it.** At rest red marks only the new word's underline, a picked check, the Save pill
  and a caught word's tag. The spoken word is white again, the Caught count and Saved numbers are
  white, a picked row is the raised gray card, "That word again" is neutral glass, and an active rail
  control goes white. Red still bursts when something is earned. Files: `SubtitleBlock`, `ClipPage`,
  `RightRail`, `FeedView`, `SavedView`, `TopicPickerView`, `ConfirmBadge`.
- **Walkthrough.** `LangBangUITests/WalkthroughRecording.swift` drives the whole app at a watchable
  pace (skipped unless `LANGBANG_RECORD=1`), and `scripts/langbang-walkthrough.sh` records it into
  `exports/`. It opens DeviceHub on Xcode 27 so the run is visible on the Mac.
- **Research.** `Docs/langbang/research-gaps.md`: the ten gaps that matter most, quick wins, and what
  not to build.

## 08-12-2026, red leads

Andreas asked for the icon's red to lead the app, with effects in the flow that feel rewarding.

- **Accent.** `LBColor.accent` is the icon red (0.90, 0.06, 0.12) with white on it; `accentText` is the
  icon's highlight for red text on black; `oxblood` for the edges of a celebration. Green is gone.
- **Effects.** New `DesignSystem/Effects/Bang.swift`: `Haptics` (Core Haptics patterns for a tap, a save
  and a catch), `BangBurst` (red pieces and little ¡ and ! flying out once) and `HeatFlash` (the screen
  edges flush red once). Used on pick marks, the try-it word, the red Save pill, the Caught count and
  the catch. Reduce Motion drops the pieces.
- **Research and table of moments** in `Docs/langbang/brand-brainstorm.md`.

## 08-12-2026, the icon and the welcome

Andreas asked for the welcome's language chips to change languages like cards, with a real person
talking, from a library of real clips.

- **Welcome.** `WelcomeStep` now plays real people talking, muted and dimmed, behind the chip cloud.
  A chip flips over to another language every 0.42s, and the green chip, fourth in the third row so
  it lands mid-screen, names the language the person on screen speaks. Reduce Motion stops the flips and holds the first frame.
- **Talking clips.** `TalkClip` in `Core/Services/TalkLibrary.swift` reads `talk.json`. Fifteen
  six-second cuts from Wikimedia Commons (CC BY and CC BY-SA), all ten languages, 9.1 MB, in
  `Resources/Content/Talk/`, each checked for language with Whisper.
  `SourcesView` credits each one. No Instagram or YouTube downloads.
- **App icon.** Andreas picked I from the second icon round: ! and ¡ pressed together top to tail,
  red and grainy on oxblood. Printers call ! a bang, and Spanish writes the upside-down one. It is an
  Icon Composer document, `LangBang/Resources/AppIcon.icon`, rendered from
  `Docs/langbang/icon/bangs-picked-2026-12-08.svg` by `scripts/render-icon.sh`, and replaces
  `AppIcon.appiconset`. A placeholder until the real brand.
- **Fix.** `.gitignore` ignored every folder named `Sources/`, so `SourcesView.swift` never reached
  git and a clean clone didn't build. The rule now covers the repo root only.
- **Brand brainstorm.** `Docs/langbang/brand-brainstorm.md`: the cheeky direction, seven icon
  options, four ways for the word card to arrive with their haptics, and sources. The live pickers
  are on the tailnet preview under `/brand/`.

## 08-12-2026

LangBang v0: a short-video feed for learning Japanese, built in this repo beside TunnelVision.

Andreas asked for a base to iterate on before Migaku's design exercise: a TikTok-style feed of Japanese
sentences tied to a topic, a right rail of actions, and a card that explains the word you don't know.
He then asked for it to look like TunnelVision's clean design, and for a proper onboarding that treats
LangBang as an app for many languages.

- **App.** New `LangBang.xcodeproj` with one app target and a UI test target, bundle id
  `com.andreaskruszakin.LangBang`. It links no packages, so it can't reach TunnelVision's Supabase.
- **Look.** TunnelVision's ground, cards, white pill buttons, native glass tab bar and copied
  `GlassModifier`; `Spacing.swift` copied from its tokens. One green (`LBColor.accent`) marks the new
  word, the spoken word and Caught.
- **Onboarding.** `OnboardingView`, `WelcomeStep`, `TryItStep`: language, level, topics and a first tap.
- **Feed.** `FeedViewModel`, `ClipPlayer`, `ClipPage`, `SubtitleBlock`, `RightRail`.
- **Word card and Saved.** `WordCardView`, `SentenceShapeStrip`, `SavedView`, `SourcesView`.
- **Placeholder rule.** `ReturnRule` brings a saved word back two clips later.
- **Content.** 15 clips in three topics, Kyoko voice with word timings from the synthesizer's markers
  (`scripts/content/`), 59 hand-written dictionary entries.
- **Tests.** `CoreLoopUITests`: onboarding to feed, save then return then caught, subtitle modes.
