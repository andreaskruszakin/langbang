# Crafted motion in SwiftUI: libraries, Apple's APIs and where to learn

Researched 09-12-2026 for the study flow in `Docs/langbang/exercise-v1/PLAN.md` and the onboarding in
`Docs/langbang/exercise-v1/ONBOARDING.md`. The question was which component libraries are worth having,
and where to learn the kind of motion that makes a word card feel like something you'd want to collect.

The app's floor is iOS 18.4, so everything Apple shipped in iOS 17 and 18 is free to use. iOS 26 and
iOS 27 APIs need an `if #available` check, the way `GlassModifier.swift` already does it.

Every claim about a library comes from its README, licence file, `Package.swift`, release list or a
source file, read on 09-12-2026. Every Apple version number comes from Apple's own documentation JSON.
No Swift in this doc was compiled: SwiftUI does not build on Linux, so every snippet is marked untested.

## Short answer

1. **Add no dependency now.** Apple's APIs cover every moment below in under a hundred lines
   each. If the round end ever needs real confetti, Vortex is the one to add:
   https://github.com/twostraws/Vortex
2. **Write one small Metal shader for the sheen and the foil**, starting from Kris Puckett's MIT
   `bcs_holographic` (https://github.com/krispuckett/SwiftUIShaders) and Inferno's shimmer
   (https://github.com/twostraws/Inferno). Read ShaderKit to learn, but do not copy it: its holo
   shaders say they are "Based on CSS regular-holo.css", which matches the GPL-3.0 project
   https://github.com/simeydotme/pokemon-cards-css.
3. **Watch three WWDC sessions first**: Animate with springs
   (https://developer.apple.com/videos/play/wwdc2023/10158/), Wind your way through advanced
   animations (https://developer.apple.com/videos/play/wwdc2023/10157/) and Create custom visual
   effects with SwiftUI (https://developer.apple.com/videos/play/wwdc2024/10151/). Between them they
   cover springs, `PhaseAnimator`, `KeyframeAnimator`, custom transitions, shaders and `TextRenderer`.
4. **Light the subtitles from the player's clock**, the way WWDC26's Compose advanced graphics effects
   with SwiftUI builds a time-synced transcript
   (https://developer.apple.com/videos/play/wwdc2026/322/). Our words are already one view per
   column, so each column only needs `opacity` keyed to the playhead. `TextRenderer` is for the
   English line, and only if it should wipe within a word.
5. **Drive the foil from one shared `CMMotionManager`**, smoothed, with drag as the fallback. Apple's
   documentation says to create only one per app
   (https://developer.apple.com/documentation/coremotion/cmmotionmanager).
6. **Design one haptic pattern for the card landing** the way Not Boring did: make the sound first,
   turn it into an AHAP file, and play it through the `Haptics` engine the app already has
   (https://notbor.ing/words/the-most-satisfying-checkbox).
7. **Study two award winners frame by frame**: CapWords, the 2025 Apple Design Award winner for
   Delight and Fun, is a language app built on collecting animated word stickers
   (https://developer.apple.com/articles/capwords). Balatro won the same award as a card game whose
   foil, holo and polychrome cards are the best "trading card feel" reference on the phone.

## Libraries

The rule for this repo is native SwiftUI and as few packages as possible, so "add" needs a strong case.
"Copy the pattern" means reading the code and writing our own version, or copying a file where the
licence allows it and keeping its notice. MIT and Apache-2.0 both allow copying; both need the
copyright notice kept with the copied code (Apache-2.0 also asks for a note if you changed the file).

Stars and open issues are from the GitHub API on 09-12-2026.

| Library | Best at | Licence | Min iOS | Last release | Verdict |
| --- | --- | --- | --- | --- | --- |
| [Vortex](https://github.com/twostraws/Vortex) (Paul Hudson, 1.6k stars, 11 issues) | Particle systems in `TimelineView` + `Canvas`, with presets for confetti, fireworks, magic, sparks, and a proxy to fire a burst on demand | MIT | 15 | tag 1.0.6, 25-11-2026 | **Add later, only if needed.** Best-built particle kit for SwiftUI and actively kept. Today the round end has no particles in the plan, so wait. |
| [Inferno](https://github.com/twostraws/Inferno) (Paul Hudson, 2.9k stars) | Readable Metal shaders for SwiftUI, each line explained in plain English, plus a primer on `colorEffect`, `distortionEffect`, `layerEffect` | MIT, with each ported shader's original author and licence listed in `LICENSE` (all MIT) | 17 for the shaders (package says 15) | tag 1.1.0, 29-11-2023; repo pushed 17-05-2026 | **Copy the pattern.** It is meant to be used by copying single `.metal` files. Keep the file header and credit the original author named in `LICENSE`. Its Shimmer shader is a good sheen reference. |
| [SwiftUIShaders](https://github.com/krispuckett/SwiftUIShaders) (Kris Puckett, 355 stars) | 41 drop-in shaders pulled from the Epilogue reading app, including a short holographic foil that masks a rainbow by luminance | MIT ("attribution appreciated, never required") | 17 | 1.0.0, 01-06-2026 | **Copy the pattern.** `bcs_holographic` is 30 lines and is the cleanest starting point for our foil. Keep the MIT notice in the copied `.metal` file. |
| [ShaderKit](https://github.com/jamesrochabrun/ShaderKit) (James Rochabrun, 493 stars) | A full trading-card system: `HolographicCardContainer`, many holo styles, drag tilt, shadows | MIT, but see verdict | 17 | 1.3.0, 19-08-2026 | **Learn from only.** Eleven shader files say "Based on CSS ...", and the names match `pokemon-cards-css`, which is GPL-3.0. That provenance is unclear, so copying it could pull GPL terms into the app. Read `HolographicCardContainer.swift` for how it handles reduced motion: it pauses its `TimelineView`, zeroes tilt and drops the springs. Note its tilt comes from drag only; `Sources/ShaderKit` has no Core Motion. |
| [Sticker](https://github.com/bpisano/Sticker) (Benjamin Pisano, 817 stars, 1 issue) | A Pokemon-style foil on any view, with gyroscope or pointer motion | MIT | 17 | 1.4.0, 26-01-2025; pushed 23-07-2026 | **Learn from.** Good parameter set to tune by eye (scale, colour intensity, checker, noise, light). Do not copy its motion part: each view makes its own `CMMotionManager` at 0.02 s, which breaks Apple's one-per-app rule, and nothing checks reduced motion. |
| [Pow](https://github.com/EmergeTools/Pow) (Emerge Tools, 4.4k stars, 20 issues) | Change effects (shine, spray, rise, shake, ping) and transitions (anvil, poof, glare, flip), with haptics built in; previews at https://movingparts.io/pow | MIT | 15 | 1.0.6, 13-04-2026 (a fix for Xcode 26.4 only; the last feature release was 10-11-2024) | **Copy the pattern.** The best catalogue of named micro-interactions to steal ideas from. As a dependency it is a poor fit: a search of its sources finds no reduced-motion check, and feature work has slowed. Copy `ShineEffect.swift`'s idea, keep the MIT notice. |
| [Shiny](https://github.com/maustinstar/shiny) (1.1k stars) | A gyroscope-lit gradient on any view, inspired by the Apple Cash card | MIT | 14 | v0.0.1, 2020; pushed 12-07-2024 | **Learn from.** The idea is right for a top-level word; the code is old. |
| [ConfettiSwiftUI](https://github.com/simibac/ConfettiSwiftUI) (2.5k stars) | One-line confetti cannon | MIT | 14 | 3.0.0, 05-01-2026 | **Skip.** No reduced-motion handling in its sources; Vortex does this better if we ever need it. |
| [Rive](https://github.com/rive-app/rive-ios) (864 stars, 66 issues) | Designer-built animations with a state machine, used by Duolingo for its characters | MIT runtime; the editor is a paid product | 14 | 6.32.0, 08-12-2026 | **Skip now.** It earns its place only if Bang's body animation moves to a designer tool. The app already does lip sync in code (`LipSync.swift`, `TalkBang.metal`). The release zip is 155 MB across every platform slice; the size it adds to an iPhone build was not measured. |
| [Lottie](https://github.com/airbnb/lottie-ios) via [lottie-spm](https://github.com/airbnb/lottie-spm) (27k stars) | Playing After Effects animations exported as JSON | Apache-2.0 | 13 | 4.6.1, 13-06-2026 | **Skip.** It needs an After Effects pipeline we do not have, and ships as a binary framework. |
| [SwiftUIX](https://github.com/SwiftUIX/SwiftUIX) (8.2k stars) | A large grab-bag that fills gaps in SwiftUI | MIT | 13 | 0.3.2, 18-09-2026 | **Skip.** Too much code for a few helpers. |
| [Wave](https://github.com/jtrivedi/Wave) (Janum Trivedi, 2.4k stars) | An interruptible spring engine for UIKit and AppKit that carries gesture velocity into the spring | MIT | 13 | 0.3.3, 17-02-2025 | **Learn from.** SwiftUI springs now keep velocity on their own; read it to understand why that matters. |
| [fluid-interfaces](https://github.com/nathangitter/fluid-interfaces) (Nathan Gitter, 2.6k stars) | Working UIKit versions of every gesture in WWDC18's Designing Fluid Interfaces | Apache-2.0 | UIKit, 2018 | none; last push 16-12-2018 | **Learn from.** Old code; the ideas still hold: rubber-banding, momentum, interruptible springs. |
| [swiftui-navigation-transitions](https://github.com/davdroman/swiftui-navigation-transitions) (1.1k stars) | Custom push and pop transitions on `NavigationStack` | MIT | 16 | 0.21.0, 22-11-2026 | **Skip.** Our moves are inside one screen; Apple's zoom transition covers card to detail. |
| [Glur](https://github.com/joogps/Glur) (2.1k stars) | Progressive blur | MIT | 15 | 2.1.2, 30-10-2026 | **Skip** unless a fading blur edge shows up in a design. |
| [ColorfulX](https://github.com/Lakr233/ColorfulX) (483 stars) | Animated multicolour gradients in Metal | MIT | 15 | 6.3.0, 09-12-2026 | **Skip.** `MeshGradient` is native from iOS 18. |
| [PopupView](https://github.com/exyte/PopupView), [AlertToast](https://github.com/elai950/AlertToast), [SimpleToast](https://github.com/sanzaru/SimpleToast), [Drops](https://github.com/omaralbeik/Drops), [SwiftMessages](https://github.com/SwiftKickMobile/SwiftMessages) | Toasts and popups | MIT or Apache-2.0 | 13 to 17 | PopupView tag 5.0.10, 06-12-2026; Drops 1.7.0, 2023; AlertToast tag 1.3.9 | **Skip.** "+10 EXP" is one `Text` with a keyframe animation. |
| [SkeletonUI](https://github.com/CSolanaM/SkeletonUI), [SkeletonView](https://github.com/Juanpe/SkeletonView), [SwiftUI-Shimmer](https://github.com/markiv/SwiftUI-Shimmer) | Loading skeletons and shimmer | MIT | 13 | 2024 releases | **Skip.** `.redacted(reason: .placeholder)` and a 20-line gradient mask do this. |
| [Haptica](https://github.com/efremidze/Haptica) | Haptic helpers | MIT | 13 | 4.0.1, 09-07-2025 | **Skip.** `sensoryFeedback` plus our `Haptics` enum cover it. |
| [HandDrawnFont](https://github.com/ocho-git/HandDrawnFont) (Ocho, makers of grug) | Text drawn in its original pen-stroke order with `Canvas` and one shared `TimelineView` | Apache-2.0 **plus the Commons Clause** | 16 | none tagged; pushed 03-09-2026 | **Learn from only.** The Commons Clause limits selling software whose value comes from the package; ask before shipping it in a paid app. The technique is worth stealing for kanji stroke order. |
| [SwiftPieces](https://github.com/Saivion/SwiftPieces) | A catalogue of animated SwiftUI components with a website | MIT **plus the Commons Clause** | 17 | v0.11.1, 16-10-2026 | **Learn from only**, same licence caution. |
| [BigUIPaging](https://github.com/notsobigcompany/BigUIPaging) | `CardDeckPageViewStyle`, the iMessage photo-stack deck | **No licence file** | 16 | pushed 18-01-2024 | **Learn from only.** Without a licence, all rights are reserved, so nothing can be copied. Its older MIT predecessor [CardStack](https://github.com/notsobigcompany/CardStack) is deprecated. |
| [open-swiftui-animations](https://github.com/amosgyamfi/open-swiftui-animations) (Amos Gyamfi, 5.7k stars) | Hundreds of small pure-SwiftUI animations with GIFs | Unlicense | n/a | pushed 14-08-2026 | **Learn from.** The README says some entries since 2025 were generated with AI models, so judge each one before borrowing it. |
| [swiftui-spring-animations](https://github.com/GetStream/swiftui-spring-animations) | A reference of spring parameters with demos | **GPL-3.0** | n/a | pushed 01-01-2025 | **Learn from only.** Do not copy GPL code into the app. |
| [pokemon-cards-css](https://github.com/simeydotme/pokemon-cards-css) (8.6k stars) | The best breakdown of how real holo cards are layered: glare, rainbow, texture masks, per-rarity styles, in CSS | **GPL-3.0** | web | pushed 15-12-2025 | **Learn from only.** Study the layering in `public/css/cards/`, then write our own shader from scratch. |
| [swiftui-particles](https://github.com/benlmyers/swiftui-particles) | Declarative particle emitters | MIT | 15 | 2.0-pre-5, 10-04-2024 | **Skip.** The README calls it "stale development". |

## Apple's APIs by job

Versions are from Apple's documentation on 09-12-2026. Anything up to iOS 18 runs on our floor
without a check.

| Job | API | iOS | Best write-up |
| --- | --- | --- | --- |
| A thing arriving | `.transition(_:)` with a custom `Transition` and its `TransitionPhase` (`willAppear`, `identity`, `didDisappear`); `.blurReplace`; springs as `.spring(duration:bounce:)` or `Spring` | 17 | WWDC24 Create custom visual effects (https://developer.apple.com/videos/play/wwdc2024/10151/), WWDC23 Animate with springs (https://developer.apple.com/videos/play/wwdc2023/10158/) |
| A thing leaving | The same `Transition`, branching on `phase == .didDisappear` for a quicker, smaller exit | 17 | https://developer.apple.com/documentation/swiftui/transitionphase |
| One element moving between two places | `matchedGeometryEffect` inside a screen; `navigationTransition(.zoom(sourceID:in:))` with `matchedTransitionSource(id:in:)` between screens | 14; 18 | WWDC24 Enhance your UI animations and transitions (https://developer.apple.com/videos/play/wwdc2024/10145/), Hacking with Swift (https://www.hackingwithswift.com/quick-start/swiftui/how-to-create-zoom-animations-between-views) |
| A press | A `ButtonStyle` reading `configuration.isPressed`, a scale on the `LBMotion.press` curve, `sensoryFeedback(_:trigger:)` | 13; 17 | WWDC18 Designing Fluid Interfaces (https://developer.apple.com/videos/play/wwdc2018/803/) |
| A multi-step pop | `KeyframeAnimator` / `.keyframeAnimator(initialValue:trigger:)` with one `KeyframeTrack` per property; `PhaseAnimator` for a fixed list of steps | 17 | WWDC23 Wind your way through advanced animations (https://developer.apple.com/videos/play/wwdc2023/10157/), SwiftUI Lab part 7 (https://swiftui-lab.com/swiftui-animations-part7/) |
| A number changing | `.contentTransition(.numericText(value:))` with `.monospacedDigit()`; the app's `TodayRing` already does this | 17 | https://developer.apple.com/documentation/swiftui/contenttransition/numerictext(value:) |
| A card tilting | `rotation3DEffect(_:axis:anchor:anchorZ:perspective:)`, fed by `CMDeviceMotion.gravity` or a `DragGesture` | 13 | Apple's one-manager rule: https://developer.apple.com/documentation/coremotion/cmmotionmanager |
| A sheen or foil | `colorEffect`, `layerEffect`, `distortionEffect` with a `[[ stitchable ]]` Metal function; `Shader.compile(as:)` to compile it before first use | 17; 18 | Inferno's README primer (https://github.com/twostraws/Inferno), WWDC26 Compose advanced graphics effects (https://developer.apple.com/videos/play/wwdc2026/322/) |
| A celebration | `KeyframeAnimator` for the stamp; `TimelineView(.animation)` + `Canvas` for particles; `.sensoryFeedback(.success, trigger:)` | 17; 15 | SwiftUI Lab parts 4 and 5 (https://swiftui-lab.com/category/animations/), Vortex's source |
| A countdown | `TimelineView(.animation(paused:))` reading elapsed time since a start date | 15 | WWDC26 session 322 above, which drives a shader and a transcript from the same time source |
| Text lit per word | `TextRenderer` with a `TextAttribute` marking runs, applied with `.textRenderer(_:)` | 17 for the protocol, 18 for the modifier | WWDC24 session 10151, Fatbobman (https://fatbobman.com/en/posts/creating-stunning-dynamic-text-effects-with-textrender/), Hacking with Swift (https://www.hackingwithswift.com/quick-start/swiftui/how-to-create-custom-text-effects-and-animations) |
| Effects tied to scroll position | `scrollTransition`, `visualEffect`, `onScrollGeometryChange`, `onScrollVisibilityChange` | 17; 18 | WWDC24 session 10151 |
| Paging | `scrollTargetBehavior(.paging)` with `containerRelativeFrame` | 17 | https://developer.apple.com/documentation/swiftui/view/scrolltargetbehavior(_:) |
| Animated icons | `symbolEffect` (bounce, pulse; wiggle, rotate and breathe from iOS 18); `DrawOnSymbolEffect` from iOS 26. These work on SF Symbols and custom symbols, not on our `LBIcon` paths as drawn today | 17; 18; 26 | WWDC23 Animate symbols (https://developer.apple.com/videos/play/wwdc2023/10258/), WWDC25 What's new in SF Symbols 7 (https://developer.apple.com/videos/play/wwdc2025/337/) |
| Gradients that move | `MeshGradient` | 18 | WWDC24 session 10151 |
| Haptics | `sensoryFeedback` (`.impact(weight:intensity:)`, `.selection`, `.success`, `.increase`, `.levelChange`) for one-offs; `CHHapticEngine` with AHAP files for designed patterns | 17; 13 | WWDC19 Introducing Core Haptics (https://developer.apple.com/videos/play/wwdc2019/520/), WWDC21 Practice audio haptic design (https://developer.apple.com/videos/play/wwdc2021/10278/), AHAP format (https://developer.apple.com/documentation/corehaptics/representing-haptic-patterns-in-ahap-files) |
| Reduced motion | `@Environment(\.accessibilityReduceMotion)` | 13 | HIG Motion (https://developer.apple.com/design/human-interface-guidelines/motion) |
| SwiftUI timing inside UIKit | `UIView.animate(_:changes:completion:)` taking a SwiftUI `Animation` | 18 | WWDC24 session 10145 |
| Liquid Glass | `glassEffect(_:in:)`, `GlassEffectContainer`, `glassEffectTransition(_:)` | **26**, check needed | WWDC25 Meet Liquid Glass (https://developer.apple.com/videos/play/wwdc2025/219/), Build a SwiftUI app with the new design (https://developer.apple.com/videos/play/wwdc2025/323/) |
| Custom animatable views with less code | The `@Animatable` macro | Needs Xcode 26; Apple lists it as iOS 13 because the macro writes ordinary code | WWDC25 What's new in SwiftUI (https://developer.apple.com/videos/play/wwdc2025/256/) |
| Sheet that fades in | `navigationTransition(.crossFade)` on a sheet; `AnyNavigationTransition` to pick one at runtime | **27**, check needed | Nil Coalescing (https://nilcoalescing.com/blog/SwiftUINavigationTransitionUpdatesIniOS27/) |

What iOS 27 added for motion is small. Apple's own list of SwiftUI changes for June 2026
(https://developer.apple.com/documentation/updates/swiftui) names the cross-fade transition, drag to
reorder in any container (`reorderable()`), and swipe actions in any container. Nothing on it touches
springs, shaders or text effects. WWDC26's useful motion session is 322, which teaches how to combine
what already exists.

One caveat on zoom transitions: forum threads report the source view vanishing or flickering after an
interrupted swipe back on iOS 26, with code that worked on iOS 18. I could not open the threads
(Apple's forum served a bot check), so this comes from search summaries only. Test the interrupted
swipe on a device before relying on it.

## LangBang's moments, mapped to technique

The app already has `LBMotion` (`press`, `arrive`, `pop`, `leave`, `fly`), a shared `CHHapticEngine`
in `Haptics` with `Haptics.isEnabled`, an `iconPress` keyframe modifier in `LBIcon.swift`, and
`CelebrationStamp`, which keeps the haptic and drops the movement under reduced motion. The snippets below build on those. One suggestion before any of
them: Apple moved to `duration` and `bounce` springs in iOS 17 because the two numbers map to what a
designer means ("how long" and "how springy"). Rewriting `LBMotion.arrive` as
`.spring(duration: 0.34, bounce: 0.15)` and tuning by eye makes every moment below easier to talk about.

All snippets are untested. Each one is a sketch of the approach, written against the iOS 18.4 floor.

### Summary

| Moment | Approach | Read | Effort | Reduced motion | Haptic |
| --- | --- | --- | --- | --- | --- |
| New-word card lands with one sheen pass | Arrive with a spring and a short drop (`KeyframeAnimator`: y, scale, a 2 degree rotation settling to 0), then one `colorEffect` sheen driven by an animatable progress | WWDC23 10157, Inferno Shimmer | Half a day | Card fades in where it rests; no sheen (the plan already says so) | One designed AHAP "slap" through `Haptics`, or `.impact(weight: .medium)` |
| Top-level word with foil | Same card plus a foil shader whose rainbow phase follows device tilt; tilt also drives a 6 to 10 degree `rotation3DEffect` | `bcs_holographic`, pokemon-cards-css layering, Sticker's parameters | Two days with tuning | Foil drawn at a fixed angle, no tilt, no motion updates | None while tilting |
| Banger press | `ButtonStyle` scale to 0.9 on press, a keyframe bounce of the icon on bang, the count rolls with `numericText`, red fill | Designing Fluid Interfaces | An hour | No bounce; colour and number still change | `.impact(weight: .light)` on bang only, not on un-bang |
| "+10 EXP" under the level pill | One `Text` with a `KeyframeAnimator`: rise 6 pt with a springy scale from 0.6, hold, drift up and fade | WWDC23 10157 | An hour | Fades in and out in place | None (it arrives with the clip; a buzz every clip would wear) |
| Level pips filling | Each pip a `Capsule`; the new one fills red and swells with `phaseAnimator([1.0, 1.8], trigger:)` | SwiftUI Lab part 7 | An hour | Fills without the swell | `.increase` |
| Countdown hairline | `TimelineView(.animation(paused:))` and `scaleEffect(x:anchor: .leading)` from elapsed time since a start date the round engine owns | WWDC26 322 | An hour | Runs as normal (the plan says countdowns still run) | None; maybe `.selection` at zero, test it |
| Round-end fan | Cards in a `ZStack`, rotated around a pivot below their bottom edge, spread by index, staggered spring | Balatro's hand of cards | Half a day | Cards appear already fanned | `.success` once |
| Karaoke subtitles | Each word column's opacity keyed to "playhead has passed this word's start", from the player's clock | WWDC26 322 | Half a day | Same; it is a state change, not movement | None |
| Onboarding page moves | A custom `Transition` that slides 40 pt and blurs 4 pt in the direction of travel, keyed by `.id(step)`; or a paging `ScrollView` with `scrollTransition` if pages swipe | WWDC24 10151 | Half a day | Cross-fade only (matches `ONBOARDING.md`) | `.selection` on an option, `.impact(weight: .medium)` on the main button, `.success` on a right answer (as `ONBOARDING.md` says) |

### The sheen

A shader that adds one diagonal band of light. `progress` goes from 0 to 1 once when the card lands.

```metal
// Sheen.metal (untested)
#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

// One diagonal band of light. progress 0 to 1 moves it from off the top-leading corner to off the
// bottom-trailing corner. width is the band's half width in 0...1 card units.
[[ stitchable ]] half4 sheen(float2 position, half4 color, float2 size,
                             float progress, float width, float strength) {
    float2 uv = position / size;
    float d = (uv.x + uv.y * 0.5) / 1.5;
    float center = mix(-0.3, 1.3, progress);
    float band = 1.0 - smoothstep(0.0, width, abs(d - center));
    color.rgb = min(color.rgb + half3(band * strength) * color.a, half3(color.a));
    return color;
}
```

```swift
// SheenEffect.swift (untested)
import SwiftUI

/// Animatable so `withAnimation` can drive the shader's progress frame by frame.
struct SheenEffect: ViewModifier, Animatable {
    var progress: Double
    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    func body(content: Content) -> some View {
        content.visualEffect { content, proxy in
            content.colorEffect(ShaderLibrary.sheen(
                .float2(proxy.size), .float(progress), .float(0.18), .float(0.6)))
        }
    }
}

// On the card:
// @State private var sheen = 0.0
// card.modifier(SheenEffect(progress: sheen))
//     .onAppear {
//         guard !reduceMotion else { return }
//         withAnimation(.easeInOut(duration: 0.7).delay(0.15)) { sheen = 1 }
//     }
```

The first use of a shader compiles it, which can drop a frame on the card's very first landing. From
iOS 18, `try await ShaderLibrary.sheen(...).compile(as: .colorEffect)` at launch moves that cost off the
moment that matters.

### The foil and the tilt

Start from `bcs_holographic` in SwiftUIShaders: a rainbow made of three phase-shifted sines, added more
where the card is bright. Replace its `time` input with the tilt, so the colours shift when the phone
moves and hold still when it doesn't. A still foil reads as printed; a foil that drifts on its own reads
as a screensaver. Then read `public/css/cards/` in pokemon-cards-css for the layering real cards use
(a glare that follows the light, a rainbow masked to the art, a fine texture) and add layers one at a
time.

One motion manager for the whole app, smoothed so the foil drifts instead of shaking:

```swift
// DeviceTilt.swift (untested)
import CoreMotion
import Observation

/// The phone's tilt, shared by every foil card. Apple asks for one CMMotionManager per app.
/// Cards call start() on appear and stop() on disappear; updates run only while one is on screen.
@MainActor @Observable
final class DeviceTilt {
    static let shared = DeviceTilt()
    private(set) var tilt = CGPoint.zero

    @ObservationIgnored private let manager = CMMotionManager()
    @ObservationIgnored private var users = 0
    @ObservationIgnored private var rest: Double?

    func start() {
        users += 1
        guard users == 1, manager.isDeviceMotionAvailable else { return }
        rest = nil
        manager.deviceMotionUpdateInterval = 1.0 / 60.0
        manager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
            guard let gravity = motion?.gravity else { return }
            MainActor.assumeIsolated {
                guard let self else { return }
                // Forward and back is measured from how the phone was held when the card appeared.
                let rest = self.rest ?? gravity.z
                self.rest = rest
                let k = 0.15 // low-pass: 15% of the way to the new reading each update
                self.tilt.x += (gravity.x - self.tilt.x) * k
                self.tilt.y += ((gravity.z - rest) - self.tilt.y) * k
            }
        }
    }

    func stop() {
        users = max(0, users - 1)
        if users == 0 { manager.stopDeviceMotionUpdates() }
    }
}

// On a top-level card:
// .rotation3DEffect(.degrees(reduceMotion ? 0 : tilt.y * -8), axis: (x: 1, y: 0, z: 0), perspective: 0.5)
// .rotation3DEffect(.degrees(reduceMotion ? 0 : tilt.x * 8), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
// .onAppear { if !reduceMotion { DeviceTilt.shared.start() } }
// .onDisappear { if !reduceMotion { DeviceTilt.shared.stop() } }
```

Keep foil for the one top-level card on screen. A grid of two hundred cards in Your words should show
foil as a static image, because a layer shader samples every pixel every frame.

### The Banger press

```swift
// BangerButton.swift (untested)
import SwiftUI

struct PressScale: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.9 : 1)
            .animation(LBMotion.press, value: configuration.isPressed)
    }
}

struct BangerButton: View {
    @Binding var isBanged: Bool
    let count: Int

    var body: some View {
        Button { isBanged.toggle() } label: {
            HStack(spacing: 6) {
                LBIcon.banger.image(22) // `.banger` arrives with the plan's icon step
                    .foregroundStyle(isBanged ? LBColor.accent : LBColor.text)
                    .iconPress(.banger, trigger: count) // the app's existing keyframe press
                Text(count, format: .number)
                    .monospacedDigit()
                    .contentTransition(.numericText(value: Double(count)))
                    .animation(LBMotion.pop, value: count)
            }
        }
        .buttonStyle(PressScale())
        .sensoryFeedback(.impact(weight: .light), trigger: isBanged) { _, new in
            new && Haptics.isEnabled
        }
        .accessibilityLabel(isBanged ? "Banged, \(count)" : "Banger, \(count)")
    }
}
```

`iconPress` in `LBIcon.swift` is already the right shape: one `keyframeAnimator` out over 0.13 s and
back on a snappy spring, skipped under reduced motion. Banger only needs its own `pressPeak`, a bigger
one than the default 1.14 scale (try 1.3), since it is the one icon that rewards. The press triggers on
`count`, so it plays when the count goes up. Un-banging only changes the colour and the number, which
is the right weight for taking something back.

### "+10 EXP"

```swift
// EXPPop.swift (untested)
import SwiftUI

struct EXPPop: View {
    let amount: Int
    let trigger: Int // the caller bumps this each time EXP is earned
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private struct Frame { var y = 0.0; var scale = 0.6; var opacity = 0.0 }

    var body: some View {
        Text("+\(amount) EXP")
            .font(.system(size: 13, weight: .bold))
            .monospacedDigit()
            .keyframeAnimator(initialValue: Frame(), trigger: trigger) { view, f in
                view.offset(y: reduceMotion ? 0 : f.y)
                    .scaleEffect(reduceMotion ? 1 : f.scale)
                    .opacity(f.opacity)
            } keyframes: { _ in
                KeyframeTrack(\.y) {
                    SpringKeyframe(6, duration: 0.25, spring: .bouncy)
                    LinearKeyframe(6, duration: 0.55)
                    CubicKeyframe(0, duration: 0.3)
                }
                KeyframeTrack(\.scale) {
                    SpringKeyframe(1.0, duration: 0.25, spring: .bouncy)
                }
                KeyframeTrack(\.opacity) {
                    LinearKeyframe(1, duration: 0.1)
                    LinearKeyframe(1, duration: 0.7)
                    LinearKeyframe(0, duration: 0.3)
                }
            }
            .accessibilityHidden(true) // the level pill's label carries the new total
    }
}
```

It sits under the pill, so it moves down 6 pt into view and back up as it fades. Every track starts
and ends where `Frame()` starts, so the text is invisible before and after.

### Level pips

```swift
// LevelPips.swift (untested)
import SwiftUI

struct LevelPips: View {
    let level: Int // 1...4
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 3) {
            ForEach(0..<4, id: \.self) { i in
                Capsule()
                    .fill(i < level ? LBColor.accent : LBColor.text.opacity(0.2))
                    .frame(width: 10, height: 4)
                    .phaseAnimator([1.0, 1.8], trigger: level) { pip, swell in
                        pip.scaleEffect(y: (i == level - 1 && !reduceMotion) ? swell : 1)
                    } animation: { _ in LBMotion.pop }
            }
        }
        .animation(LBMotion.arrive, value: level)
        .sensoryFeedback(.increase, trigger: level) { old, new in new > old && Haptics.isEnabled }
        .accessibilityLabel("Level \(level) of 4")
    }
}
```

### Countdown hairline

Drive it from elapsed time. The round engine already needs to know when a countdown
started (it restarts on a tap and pauses with the clip), so the hairline only draws what that clock
says, and pause and resume come for free.

```swift
// CountdownHairline.swift (untested)
import SwiftUI

struct CountdownHairline: View {
    let startedAt: Date
    let duration: TimeInterval
    var isPaused = false

    var body: some View {
        TimelineView(.animation(paused: isPaused)) { context in
            let left = max(0, 1 - context.date.timeIntervalSince(startedAt) / duration)
            Rectangle()
                .fill(LBColor.text)
                .frame(height: 1)
                .scaleEffect(x: left, anchor: .leading)
        }
        .accessibilityHidden(true)
    }
}
```

When paused, the timeline stops redrawing, and the engine has to move `startedAt` forward by the paused
time on resume.

### Round-end fan

```swift
// Inside the round-end screen (untested)
ZStack {
    ForEach(Array(cards.enumerated()), id: \.element.id) { i, card in
        let mid = Double(cards.count - 1) / 2
        let step = min(8.0, 32.0 / Double(max(cards.count - 1, 1))) // degrees between cards
        SmallWordCard(card)
            .rotationEffect(.degrees(fanned ? (Double(i) - mid) * step : 0),
                            anchor: UnitPoint(x: 0.5, y: 1.6)) // pivot below the cards, like a hand
            .animation(reduceMotion ? nil : LBMotion.arrive.delay(Double(i) * 0.04), value: fanned)
    }
}
.onAppear { fanned = true }
.sensoryFeedback(.success, trigger: fanned) { _, new in new && Haptics.isEnabled }
```

`step` shrinks as cards are added so five cards and twelve cards both stay inside 32 degrees. Balatro's
hand is the reference for how much each card should overlap and how the middle one sits highest.

### Karaoke subtitles

The plan draws each word as its own column (romaji, word, level mark, meaning), so the Japanese row
needs no text effect at all. Each column asks one question of the player's clock:

```swift
// In SubtitleBlock, per column (untested)
let spoken = playhead >= word.start
WordColumn(word)
    .opacity(spoken ? 1 : 0.45)
    .animation(.easeOut(duration: 0.12), value: spoken)
```

`playhead` should come from the same `AVPlayer` time the clip plays at, read in a `TimelineView` or a
periodic time observer, the way WWDC26 session 322 drives its transcript from playback time. That keeps
the light locked to the audio even when a clip stalls.

The English line underneath is one run of text. To light it word by word, mark the spoken part with a
custom attribute and dim the rest in a `TextRenderer`:

```swift
// KaraokeLine.swift (untested)
import SwiftUI

struct Spoken: TextAttribute {}

struct KaraokeRenderer: TextRenderer {
    func draw(layout: Text.Layout, in context: inout GraphicsContext) {
        for line in layout {
            for run in line {
                var copy = context
                if run[Spoken.self] == nil { copy.opacity = 0.45 }
                copy.draw(run)
            }
        }
    }
}

// Text("\(Text(spokenPart).customAttribute(Spoken()))\(Text(restPart))")
//     .textRenderer(KaraokeRenderer())
```

For a plain dim and bright split, two `Text`s with different styles do the same job with less code.
The renderer earns its place if the light should wipe across a word as it is said, by drawing each
glyph's opacity from its position and the word's progress.

### Onboarding page moves

`ONBOARDING.md` moves between steps with buttons and a back button, so a direction-aware transition
fits better than a swipe pager:

```swift
// StepTransition.swift (untested)
import SwiftUI

/// Next slides in from the trailing side, back from the leading side, with a 4 pt blur.
struct StepTransition: Transition {
    var forward: Bool
    var still: Bool // reduced motion: cross-fade only

    func body(content: Content, phase: TransitionPhase) -> some View {
        content
            .opacity(phase.isIdentity ? 1 : 0)
            .offset(x: offset(for: phase))
            .blur(radius: phase.isIdentity || still ? 0 : 4)
    }

    private func offset(for phase: TransitionPhase) -> CGFloat {
        let distance: CGFloat = still ? 0 : 40
        if phase == .willAppear { return forward ? distance : -distance }
        if phase == .didDisappear { return forward ? -distance : distance }
        return 0
    }
}

// StepView(step)
//     .id(step)
//     .transition(StepTransition(forward: goingForward, still: reduceMotion))
// and change `step` inside withAnimation(LBMotion.arrive)
```

If any onboarding screen should swipe instead, a horizontal `ScrollView` with
`scrollTargetBehavior(.paging)`, `containerRelativeFrame(.horizontal)` on each page and a
`scrollTransition` that offsets the page's content by `phase.value * -60` gives the parallax.

## Reading and watching, in order

1. WWDC18 Designing Fluid Interfaces, https://developer.apple.com/videos/play/wwdc2018/803/. The why:
   motion that follows the finger, keeps velocity and can be interrupted.
2. WWDC23 Animate with springs, https://developer.apple.com/videos/play/wwdc2023/10158/. Duration and
   bounce, and why springs feel right where curves feel mechanical.
3. WWDC23 Explore SwiftUI animation, https://developer.apple.com/videos/play/wwdc2023/10156/. How
   SwiftUI decides what animates: transactions, `Animatable`, custom animations.
4. WWDC23 Wind your way through advanced animations in SwiftUI,
   https://developer.apple.com/videos/play/wwdc2023/10157/. `PhaseAnimator` and `KeyframeAnimator`,
   which cover the EXP pop, the pips and the card landing.
5. WWDC24 Create custom visual effects with SwiftUI,
   https://developer.apple.com/videos/play/wwdc2024/10151/, with its sample project
   https://developer.apple.com/documentation/swiftui/creating-visual-effects-with-swiftui. Scroll
   effects, custom transitions, `TextRenderer`, shaders and mesh gradients in one place.
6. WWDC24 Enhance your UI animations and transitions,
   https://developer.apple.com/videos/play/wwdc2024/10145/. Zoom transitions and SwiftUI animations in
   UIKit.
7. WWDC26 Compose advanced graphics effects with SwiftUI,
   https://developer.apple.com/videos/play/wwdc2026/322/. A shader moved by time, and a transcript that
   follows playback. The closest Apple has come to our subtitle row.
8. Inferno's README, https://github.com/twostraws/Inferno, and Paul Hudson's video linked from it,
   https://www.youtube.com/watch?v=EgzWwgRpUuw. The friendliest way into Metal shaders; each shader is
   explained line by line.
9. SwiftUI Lab's Advanced SwiftUI Animations, parts 1 to 7, https://swiftui-lab.com/category/animations/.
   Paths, `GeometryEffect`, `AnimatableModifier`, `TimelineView`, `Canvas`, `CustomAnimation`,
   `PhaseAnimator`. Javier's Companion for SwiftUI app (https://swiftui-lab.com/companion/) has
   interactive examples up to the WWDC24 APIs.
10. objc.io, Thinking in SwiftUI, https://www.objc.io/books/thinking-in-swiftui/. Updated for iOS 17;
    the animations chapter explains implicit and explicit animation and transitions properly. Read it
    when an animation does something you didn't expect.
11. Not Boring, The World's Most Satisfying Checkbox,
    https://notbor.ing/words/the-most-satisfying-checkbox, then The Sound of Software,
    https://notbor.ing/words/the-sound-of-software. Game feel applied to a button: anticipation on a
    long press, a sound that swells then lands, and a haptic made from that sound as an AHAP file.
12. Benji Taylor, Family Values, https://benji.org/family-values, and Honkish,
    https://benji.org/honkish. Simplicity, fluidity and delight, shown on real screens; trays that
    reveal complexity late, confetti on finishing a backup, a double-tap heart placed where you tapped
    and felt by both people.
13. Rauno Freiberg, Invisible Details of Interaction Design,
    https://rauno.me/craft/interaction-design. Why some gestures feel right; the frequency and novelty
    idea Family credits.
14. WWDC19 Introducing Core Haptics, https://developer.apple.com/videos/play/wwdc2019/520/, and WWDC21
    Practice audio haptic design, https://developer.apple.com/videos/play/wwdc2021/10278/. How to
    design a haptic to match a sound and an animation. Apple's HIG page is
    https://developer.apple.com/design/human-interface-guidelines/playing-haptics.
15. WWDC23 Animate symbols in your app, https://developer.apple.com/videos/play/wwdc2023/10258/, and
    WWDC25 What's new in SF Symbols 7, https://developer.apple.com/videos/play/wwdc2025/337/. Worth it
    if any of our icons become custom symbols, since that unlocks bounce and draw-on for free.
16. Quick references for when you are building: Hacking with Swift's sensory feedback
    (https://www.hackingwithswift.com/quick-start/swiftui/how-to-add-haptic-effects-using-sensory-feedback),
    phase animators
    (https://www.hackingwithswift.com/quick-start/swiftui/how-to-create-multi-step-animations-using-phase-animators)
    and layer-effect shaders
    (https://www.hackingwithswift.com/quick-start/swiftui/how-to-add-metal-shaders-to-swiftui-views-using-layer-effects);
    Swift with Majid on sensory feedback (https://swiftwithmajid.com/2023/10/10/sensory-feedback-in-swiftui/);
    Nil Coalescing on `PhaseAnimator` (https://nilcoalescing.com/blog/PhaseAnimationsInSwiftUI).
17. Duolingo, How Duolingo Animates Its World Characters,
    https://blog.duolingo.com/world-character-visemes. Word and phoneme timings from their speech
    models drive a Rive state machine of 20+ mouth shapes per character. Our `LipSync.swift` already
    does the same thing with ElevenLabs' alignment, so this reads as a check on our approach.
18. Kavsoft, https://kavsoft.dev and https://www.youtube.com/@Kavsoft. Balaji has posted SwiftUI
    animation builds since 2020 and is current (iOS 27 videos in October 2026). Full source is on
    Patreon for $3. Good for "how would someone build this", so read it for the recipe and then write
    our own.

Newsletters worth a subscription: iOS Dev Weekly (https://iosdevweekly.com/), Fatbobman's Swift Weekly
(https://fatbobman.com/en/weekly/) and Swift with Majid's SwiftUI Weekly (https://swiftwithmajid.com/).

Books I would skip for now: Kodeco's SwiftUI Animations by Tutorials
(https://www.kodeco.com/books/swiftui-animations-by-tutorials) is from November 2022 and targets iOS 16,
so it predates the keyframe and phase animators. Big Mountain Studio's SwiftUI Animations Mastery
(https://www.bigmountainstudio.com/swiftui-animations) could not be opened (bot check), so its edition
is unknown.

## Reference apps

**CapWords** (2025 Apple Design Award, Delight and Fun). A language app where you photograph a thing,
VisionKit cuts it out, and it becomes a sticker with its word and pronunciation, collected in the app.
The founder says the idea came from peeling real stickers off things. While the AI works, a
micro-animation covers the wait so you don't notice it. It plays audio through `AVAudioEngine`. Copy in
spirit: collecting is the reward, and the moment a word becomes a card is where the craft goes.
Apple's write-up: https://developer.apple.com/articles/capwords. App:
https://apps.apple.com/us/app/capwords-ai-learn-languages/id6738896465

**Balatro** (2025 Apple Design Award, Delight and Fun, game). Poker cards with editions (foil,
holographic, polychrome, negative), each with its own shader, and a hand that fans, lifts and
wobbles. It is the best reference on a phone for cards that feel like objects. The game's shaders ship
inside its files, but they are LocalThunk's, so watch and learn, and copy nothing. No first-party
write-up found.

**Duolingo.** Characters driven by Rive state machines, mouth shapes timed from speech models, and a
"creative technologist" role that sits between animation and engineering
(https://rive.app/blog/creative-technologists-duolingo-s-solution-to-the-designer-to-developer-handoff).
Copy in spirit: one designer-owned file per character, with code only flipping states.

**Family** (Benji Taylor and team). Trays that grow and shrink instead of new screens, text and numbers
that morph in place, an arrow that flips while you scrub a chart, confetti once on finishing a backup.
https://benji.org/family-values

**Honk** (same team, discontinued). Two live chat bubbles, the screen splitting 50/50 when both type, a
border filling round an avatar when a friend arrives, a heart placed where you double-tapped and felt
by both phones. https://benji.org/honkish

**(Not Boring) apps** (Andy Allen). Habits, Weather, Camera, built on a game engine (SceneKit), with
sound by Thomas Williams and haptics designed from sound. (Not Boring) Camera was a 2026 Apple Design
Award finalist for Visuals and Graphics. https://notbor.ing/words/the-most-satisfying-checkbox and
Apple's Behind the Design on Habits, https://developer.apple.com/news/?id=9ab1g4r3

**grug** (Ocho, 2026 Apple Design Award, Delight and Fun). A daily affirmation app written in
hand-drawn "grunts". Its makers open-sourced how the hand-drawn text is drawn stroke by stroke:
https://github.com/ocho-git/HandDrawnFont. Copy in spirit: kanji drawn in stroke order, on a card or in
the dictionary's Kanji tab, would use the same technique.

**Tide Guide** and **Moonlitt** (2026 Apple Design Award winners for Visuals and Graphics and for
Interaction). Both cited for custom animated charts and their Liquid Glass work. Useful if the top bar's
glass pills grow up. https://www.apple.com/newsroom/2026/06/apple-reveals-winners-of-the-2026-apple-design-awards/

**Airbnb.** Made Lottie (https://airbnb.design/introducing-lottie) and wrote up a 3D passport animation
in UIKit (https://medium.com/airbnb-engineering/animations-bringing-the-host-passport-to-life-on-ios-72856aea68a7,
which I could not open). The 2025 redesign's 3D icons are covered only in press.

**Cash App, Amie, Arc Search, Things, Retro.** All named often for craft. I found no first-party
write-up on how any of them builds its motion. Retro has an ethos page (https://retro.app/ethos) I did
not read. These are apps to screen-record and step through, with nothing to read alongside.

## What I could not verify

- **Posts on X.** Grok through Cursor could not open X: both of Cursor's X connections reported
  `needsAuth`, sign-in only works in the Cursor desktop app or with `cursor-agent mcp login x` from `~`
  on the devbox, and Grok did not fall back to web summaries. So this doc has no X threads and no
  handles verified on X. Run the same question again after signing in.
- **Zoom transition regressions on iOS 26.** Apple's forum threads
  (https://developer.apple.com/forums/thread/807208, https://developer.apple.com/forums/thread/796805)
  served a bot check. What I say about them comes from search result summaries.
- **Pages behind Cloudflare or a paywall:** the Airbnb Host Passport post and Nathan Gitter's Building
  Fluid Interfaces article on Medium (the repo was read instead), Big Mountain Studio, Kavsoft's
  Patreon, Jacob Bartlett's paid 8-bit shader post.
- **WWDC26 What's new in SwiftUI (session 269)** was read through Apple's written list of changes, not
  the video. Session 322 was read in full from its transcript.
- **HIG Motion and Playing haptics** pages load their text with JavaScript, so I confirmed they exist
  and did not read them in full here.
- **Rive's real size in an iPhone build.** Only the 155 MB all-platform release zip was measured.
- **Balatro's shader internals, and how Cash App, Amie, Arc Search, Things and Retro build their
  motion.** No first-party sources found.
- **Animation Lab** (https://apps.apple.com/us/app/id6768788426), a $1.99 app of SwiftUI animation
  demos, came up in search. I read its store page only, not the app.
- **None of the Swift or Metal above was compiled or run.** The Swift toolchain on this machine is
  Linux only and has no SwiftUI.
