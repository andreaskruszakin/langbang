# LangBang brand brainstorm

Status: options only. Nothing here is in the app yet, apart from the welcome screen's flipping chips and the people talking behind them.

## The vibe

On the call the name came with a story: a pickup line, "do you want to bang?", told as a joke. That is the energy. LangBang should feel cheeky the way Liquid Death does with water: one rude idea, delivered with a straight face, inside a product that is otherwise calm and well made.

So the app stays clean, black and quiet like TunnelVision and Instagram. The spice shows up in a few places only:

- The icon.
- The moment a word card arrives.
- The moment you save a word ("bang").
- The toast when a saved word comes back and you catch it.

Red is now the app's only accent (it replaced TunnelVision's green on 08-12-2026), and the effects are kept for those moments, so they mean something when they show.

## Icon options

Live picker with dials (hue, depth, grain, gloss, glow, size, tilt, ground):
`https://dev-andreas.tail64a51c.ts.net:8231/brand/icons.html` (tailnet only).

| Option | What it is | Risk |
|---|---|---|
| A: Lips | A glossy red mouth, grainy | Reads as sexual at a glance; App Review may push back |
| B: Tongue out | Mouth with a tongue, cheeky more than sexy | Close to the Rolling Stones mark |
| C: The blob | A red grainy blob, no features | Safe, but says little alone |
| D: Kiss print | A lipstick mark | Reads as a cosmetics brand |
| E: Bang burst | A comic "bang" star | Loud, least intimate |
| F: Bite | A blob with a bite out of it | Apple owns the bitten fruit |
| G: Splat | A squashed blob with droplets | The safe one with some mess in it |

Recommendation: A, with G as the fallback. App Store guideline 2.3.8 says icons have to suit a 4+ audience even when the app is rated higher, and 1.1.4 bans overtly sexual content, so a mouth is a judgement call and a blob never is.

### v2: bang meets language

Andreas liked the round but wanted the bang tied to learning a language: suggestive, never literal, and a placeholder until the real brand. Picker: `https://dev-andreas.tail64a51c.ts.net:8231/brand/icons-v2.html` (its version menu goes back to v1).

| Option | What it is |
|---|---|
| I: ¡! | Printers call ! a bang. Two of them, one upside down the way Spanish writes it, pressed together top to tail |
| H: Bang bubble | A speech bubble with a bang in it |
| K: Two bubbles | Two speech bubbles leaning into each other, lighter where they touch |
| J: Mother tongue | A speech bubble sticking its tongue out |

Recommendation: I. It tells both jokes at once, and nothing in it is a body, so the 4+ icon rule is no fight. H is the plain backup.

Liquid Glass notes for the final icon (Icon Composer, the breinz way): grain disappears in the clear and tinted appearances, so keep it coarse and on one layer, and let the shape read without it.

## Word card arrival and haptics

Live picker: `https://dev-andreas.tail64a51c.ts.net:8231/brand/card-pop.html`.

| Option | Motion | Buzz (how hard / how sharp, 0 to 1) |
|---|---|---|
| A: Grows from the word | Scales from 0.92 at the tapped word, spring 0.35s bounce 0.25, blur 8 to 0, rows stagger 40ms | 0.5/0.7 tap, 0.6/0.4 at 120ms, 0.25/0.2 at 200ms |
| B: Rises from the bottom | The plain sheet with a small overshoot | 0.5/0.7 tap, 0.3/0.3 as it lands |
| C: Slams down | Drops in at 1.12, hits, the phone kicks 6px | 1.0/0.9 hit, a held 0.6/0.1 rumble for 80ms, 0.3/0.5 at 140ms |
| D: Flips over | Turns over toward you, the same flip as the welcome chips | 0.4/0.6, then 0.7/0.8 at 180ms |

Recommendation: A for the card, with the red edge as the spicy accent. C's slam belongs to Save, where a hit should feel like one.

Other moments:

| Moment | Buzz |
|---|---|
| A saved word comes back | 0.4/0.6, then 0.7/0.8 at 90ms |
| You catch it | the system success pattern |
| Swipe to the next clip | 0.35/0.3 when the page commits |
| A streak | four rising taps at 0, 70, 140 and 210ms, then a fading rumble |

Rules from Apple's haptics guidance: a buzz always matches something you can see, the same moment always gets the same buzz, and nothing buzzes while the person is only watching.

SwiftUI notes: `.sensoryFeedback` covers the single taps; the patterns need Core Haptics (`CHHapticEngine` with transient and continuous events). The zoom navigation transition misbehaves with medium sheet detents, so A is better built as a custom overlay than as a zoom into a sheet.

## Red in the app (built 08-12-2026)

Andreas asked for the icon's red to lead the app, with effects in the flow that feel like a hit. The research says the same thing three ways:

- Duolingo rewards every correct answer at once and saves the big celebration for the end of a lesson and for streaks. Its own blog reports that streak milestone animations raised the share of new learners still there after 7 days by 1.7%.
- Game designers call it juice: more feedback than the input needs, so an action feels like it mattered. Keep shake short (0.1 to 0.3s), layer the hit (vibration first, then flash and pieces, then text), and match the size of the effect to the size of the moment.
- Variable rewards hook harder, and that is exactly where the critics draw the line (Tristan Harris: the slot machine in your pocket). LangBang rewards what the learner actually did, never at random.

How it's built:

| Moment | What you see | What you feel |
|---|---|---|
| Pick a language, level or topic | The row tints red, the check fills red, a few pieces pop out of it | |
| First tap on the try-it word | The word turns red and a burst of red pieces and little ¡ and ! flies out | the save hit |
| Tap a word in the feed | the card opens | one crisp tick |
| Save a word | The Save pill is red; it bursts as it turns to Saved, and the word flies to the Saved tab in a red pill | one hard hit, a short low rumble, a light rebound |
| Catch a returning word | The screen edges flush oxblood to red and fade, the Caught count bursts | two rising taps, then the hit |

Rules kept: red is the one accent on every screen; text on black uses the icon's highlight red (`accentText`, about 7.5:1) because the deep red only reaches 4.4:1; every effect plays once, tied to an action, never on a loop; Reduce Motion keeps the colour and the haptics and drops the flying pieces.

Code: `LangBang/DesignSystem/Effects/Bang.swift` (`Haptics`, `BangBurst`, `HeatFlash`) and the accent in `LangBang/DesignSystem/Tokens/Brand.swift`.

## The welcome screen

Real people talk behind the chip cloud, one short muted clip per language from Wikimedia Commons, credited on the Sources screen. The chips flip over like cards to other languages, and the one green chip always names the language the person on screen is speaking.

Why Commons and not Instagram or YouTube downloads: those platforms' terms forbid downloading, and the people in the videos never agreed to be in an app. Commons footage is freely licensed (CC BY, CC BY-SA, CC0) and only asks for credit. YouTube stays available as an embed behind a flag, which their terms allow.

## Still open

- X research on what designers say about cheeky brands and card motion: Grok could not open X from the devbox until `cursor-agent mcp login x` runs from `~` there.
- The pick on the icon and the card arrival.
- Real Japanese clips in the feed itself. Commons has some; each needs hand-timed captions.

## Sources

- Duolingo, streak milestone design and animation: https://blog.duolingo.com/streak-milestone-design-animation
- Juice it or lose it, Martin Jonasson and Petri Purho: https://www.youtube.com/watch?v=Fy0aCDmgnxg
- GameAnalytics, squeezing more juice out of your game design: https://www.gameanalytics.com/blog/squeezing-more-juice-out-of-your-game-design
- Deceptive Design, exploiting addiction: https://deceptive.design/book/contents/chapter-11

- App Review Guidelines 1.1.4 and 2.3.8: https://developer.apple.com/app-store/review/guidelines/
- Human Interface Guidelines, app icons: https://developer.apple.com/design/human-interface-guidelines/app-icons
- Human Interface Guidelines, playing haptics: https://developer.apple.com/design/human-interface-guidelines/playing-haptics
- WWDC25 session 220, Icon Composer: https://developer.apple.com/videos/play/wwdc2025/220/
- `sensoryFeedback`: https://developer.apple.com/documentation/swiftui/view/sensoryfeedback(_:trigger:)
- Zoom navigation transition: https://developer.apple.com/documentation/swiftui/navigationtransition/zoom(sourceid:in:)
- WWDC23 session 10158, animate with springs: https://developer.apple.com/videos/play/wwdc2023/10158/
- Benji Taylor, Family values: https://benji.org/family-values
- Wikimedia Commons reuse: https://commons.wikimedia.org/wiki/Commons:Reusing_content_outside_Wikimedia
