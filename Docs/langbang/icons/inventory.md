# SF Symbols in LangBang, and which ones to replace

Status: Andreas picked direction A on 08-12-2026, and it is wired in. The art is
`LangBang/Resources/Assets.xcassets/Icons/`, exported by `build.mjs`, and `LBIcon` in
`LangBang/DesignSystem/Components/LBIcon.swift` is how views use it. The streak icon is drawn but not
placed yet: the animated `Flame` still covers every streak moment.

Taken from `grep -rn 'systemImage\|Image(systemName' LangBang` and the symbol names passed through
`icon:` and `symbol:` parameters, on `feat/langbang-feed-v0` at 60c9764 (08-12-2026).

The test for replacing a symbol: someone sees it every session, or it marks a moment the app wants
remembered. The rest stay as SF Symbols, because a custom chevron or toggle check adds work and no
character.

## Replace: the twelve icons in the picker

| Icon | Current symbol | Where it appears | Why replace it |
|---|---|---|---|
| Watch | `play.rectangle.fill` | Tab bar, `App/RootView.swift:39`; also `play.fill` in Saved rows (`Presentation/Saved/SavedView.swift:162`), the word card (`Presentation/WordCard/WordCardView.swift:92`) and the paused clip (`Presentation/Feed/ClipPage.swift:29`) | Seen on every screen. The tab bar is where a stock set shows most |
| Saved | `bookmark.fill` | Tab bar, `App/RootView.swift:42` | Same as Watch. Today it also shares a glyph with the rail's Line button, so two different saves look identical |
| Talk | `waveform` | Tab bar, `App/RootView.swift:46`; also the voice sticker in `Presentation/Stickers/Sticker.swift:178` | The tab for talking back is the place for the ¡! mark itself: two voices pressed together |
| Replay | `arrow.counterclockwise` | Feed rail, `Presentation/Feed/RightRail.swift:22`; also Reset progress in Settings | The rail is on screen for the whole session |
| 0.75× | `tortoise.fill` | Feed rail, `RightRail.swift:25`; Speed row in Settings (`Presentation/Settings/SettingsView.swift:56`) | Same. The snail is ours, the tortoise is Apple's |
| Subtitles | `captions.bubble` / `captions.bubble.fill` | Feed rail, `RightRail.swift:28`; Subtitles row in Settings | Swaps glyph between outline and fill to show state, which the icon rules forbid |
| Line | `bookmark` / `bookmark.fill` | Feed rail, `RightRail.swift:33` | Swaps glyph to show state, and looks the same as the Saved tab. A quote mark says "this sentence" |
| Share | `arrowshape.turn.up.right.fill` | Feed rail, `RightRail.swift:38` | Rail |
| Caught | `checkmark.seal.fill` | Top bar counter, `Presentation/Feed/FeedView.swift:78`; the "Caught one." toast, `FeedView.swift:111` | A reward moment. It is the counter people watch go up |
| Streak | none in SF; `Flame` is drawn in `DesignSystem/Effects/Flame.swift` | Saved tab streak card, day banner | The animated flame stays. The icon is its still form at small sizes, so the streak reads the same in a row as in the banner |
| Hear it | `speaker.wave.2.fill` | Word card (`WordCardView.swift:89`), floating word card (`Presentation/WordCard/FloatingWordCard.swift:58`) | Every word card has it, and the word card is the core loop |
| Settings | `gearshape.fill` | Saved tab header, `Presentation/Saved/SavedView.swift:54` | One per session, but it sits beside the title on a screen people open daily. Sliders fit the line and dot language better than a gear |

Also swapped when the set landed: the Save word button (`plus.circle.fill` and `checkmark.circle.fill`, which swapped glyph to show state) now carries the Saved bookmark, and the "That word again" badge (`arrow.uturn.backward.circle.fill`) carries Replay.

## Added for the study flow (09-12-2026)

Eight more in the same hand, drawn from option F's icon board (`Docs/langbang/exercise-v1/proposals.html`,
tab D) and exported by `build.mjs` with the first twelve. The rail, the tab bar and the Caught pill
went with the study flow, so Watch, Saved, Line and Caught are left in the catalogue for the screens
that still draw them.

| Icon | Where it appears | What it stands for |
|---|---|---|
| Banger | Feed bottom row | The like button. The only icon that changes colour: red when pressed |
| Report | More sheet | Something is wrong with this clip |
| Hands-free (`auto`) | More sheet | Autoplay: clips, cards and the round end run on their own |
| EXP (`level`) | Test result row, round end | Points toward the next level |
| Words seen (`seen`) | Top bar, second pill | How many different words the learner has heard in clips that counted |
| Check (`test`) | Test sheet | A test question |
| Level up (`levelup`) | Level-up pop | A word moved up one level |
| More | Feed bottom row | Opens the More sheet |

## Word cards (09-12-2026)

The card suits (`food`, `place`, `thing`; Feeling, Doing, Describing and Time borrow `crush`,
`quick`, `anime` and `session`), the status icons `st1` to `st4`, and one drawing per word as
`w_<word id>`. `cards-sheet.png` shows them all at 128pt and 46pt, drawn by `sheet.mjs`.

| Drawing | Word | What it shows |
|---|---|---|
| `w_oishii` | 美味しい | A face licking its lips |
| `w_saikou` | 最高 | A peak with a flag |
| `w_karaage` | 唐揚げ | A drumstick with a bite out |
| `w_kuukan` | 空間 | A cube |
| `w_taberu` | 食べる | A mouth and a morsel |
| `w_shiomusubi` | 塩むすび | A rice ball with salt |
| `w_akogare` | 憧れ | A heart on a string |
| `w_gohan` | ご飯 | A steaming bowl |
| `w_umai` | うまい | A fork with a sparkle |
| `w_reshipi` | レシピ | A recipe card with a folded corner |
| `w_madamada` | まだまだ | An hourglass with sand still on top |
| `w_tonikaku` | とにかく | An arrow that hops a block |

`thing` was a gem block and read as the Rare gem (`st2`), so it is a luggage tag now.

## Keep as SF Symbols

| Symbol | Where | Why keep it |
|---|---|---|
| `chevron.down`, `chevron.right`, `chevron.left` | Topic chip, Settings rows, Progress, Onboarding back | System navigation. People read these without looking |
| `checkmark`, `plus` | Topic picker rows, the today ring, `Presentation/Feed/Celebration.swift:21` | Tiny state marks inside controls. Custom ones would cost more than they say |
| `ear` | "Ears only. Brave." label, `Presentation/Feed/SubtitleBlock.swift:17` | One line of copy, playful already |
| Settings rows: `globe`, `chart.bar.fill`, `square.grid.2x2.fill`, `target`, `bell.fill`, `clock.fill`, `gear`, `hand.tap.fill`, `text.book.closed.fill`, `info.circle.fill` | `SettingsView.swift:18` to `:74` | A settings list is where people expect system icons. Its own hand is fine, since one hand holds per list |
| Onboarding and topic glyphs: `leaf.fill`, `flame.fill`, `bolt.fill`, `cup.and.saucer.fill`, `tram.fill`, `gamecontroller.fill`, `briefcase.fill`, `heart.fill`, `house.fill`, `sparkles` | `Core/Models/Language.swift:52`, `Core/Models/LearnerModels.swift:99` to `:140` | Seen once, during onboarding. Worth a second pass only after the main set ships |
| `flag.checkered`, `checkmark`, `waveform` in stickers | `Presentation/Stickers/Sticker.swift:145` to `:178` | The stickers have their own die-cut hand. If C wins, these follow it |

## Rules the set follows

- One drawing hand per toolbar or nav. The tab bar, the rail and the top bar all take the same direction.
- Solid cut. No outline variants.
- Selected reads by tint and by the icon going from gray to white on the dark feed (or to near-black on light), never by a different glyph. The picker shows both states with the same glyph.
- No outline round chips.
- An icon moves once when its control is pressed: Replay turns back, Share nudges out, 0.75× creeps, Line drops, the rest pop. Nothing loops.
- No Jiggicons. The repo may belong to a client and the licence doesn't cover it.

## Files

- `picker.html`: the live picker. It holds the geometry, so the picker and the SVGs never drift.
- `build.mjs`: exports `bang/`, `glass/` and `sticker/` from that geometry at the default dial values.
- `shoot.mjs`: screenshots the picker for each direction in Chromium and WebKit.
