# Foil, holo and gold for word cards: shaders, tilt and blur

Research, 09-12-2026, for earned card statuses: every card starts Common and climbs to Rare, Epic and
Legendary as tests on its word go right. Andreas asked to "research how to refine this better,
especially the shaders", to replace clip images with drawn icons, and for a "nice blur overlay so it
feels more premium" instead of the flat black one. Builds on `swiftui-craft.md` (first sheen,
`DeviceTilt`, library verdicts) and `card-game-feel.md` (reveal beats, licences) without repeating them.
Every claim has a source; **(mine)** marks my own estimate or design. Nothing was compiled (no Xcode here).

## What I would do

1. **One Metal file, three `colorEffect` functions** (`sheen`, `holo`, `goldFoil`) taking card size,
   tilt and strength. A colour effect sees each pixel, so it can tell paper from ink (section 2).
2. **The card's own pixels say where the finish goes.** Rare glosses everything, paper more than ink.
   Epic puts the rainbow on bright paper only, so the drawn icon and the word keep their ink.
   Legendary is drawn white on black and the shader turns the white to gold **(mine)**.
3. **One `TiltSource` on gravity**, smoothed, re-centring slowly, off under Reduce Motion, Low Power
   Mode, heat and in the background. Only the card in focus runs live; the grid shows stills.
4. **Blur what SwiftUI draws.** Behind a card dealt up from Your words, blur the grid. Behind the
   round-end hand, swap the paused video for its still frame (`ClipFrame`) and blur that (section 6).

## 1. How real foil looks, in terms a shader can use

**The rainbow is diffraction, and it depends on angle.** A holo sheet is a grating, "a set of parallel,
narrow reflecting bands"; the colour reaching the eye depends on the angles of light and viewer, and at
the mirror angle "all wavelengths contribute", the white glare. Real-time shaders use "a rainbow map,
with colors ranging from violet to red" instead of wave maths
(https://developer.nvidia.com/gpugems/gpugems/part-i-natural-effects/chapter-8-simulating-diffraction).
Shader terms: hue as a function of tilt, plus a near-white spot where the light reflects.

**Grooves in different directions make the pattern.** The grating needs "a tangent vector", the bands'
direction (same source). A render write-up uses "a surface with microscopic directional geometry", so
"when viewed from different angles, you see different parts" of the spectrum
(https://everdrone.pages.dev/blog/diffraction-grating-octane.html). Named patterns are regions of
grooves at different angles. SNKRDUNK lists Sheen ("diagonal light refracting patterns"), Crosshatch,
Cracked Ice ("Broken Glass or Shards") and Water Web; regular holo foils the artwork, reverse holo "the
entire card except for the artwork"
(https://snkrdunk.com/en/magazine/2025/04/25/holo-or-reverse-holo-entering-the-shiny-world-of-holographic-pokemon-cards/).
Shader terms: cells, each with a groove direction, hue from the tilt along that direction.

**Metal tints its reflection.** "The specular reflectance of metallic surfaces is chromatic"; gold is
1.00, 0.85, 0.57 in sRGB, and "all materials have a Fresnel reflectance of 100% at grazing angles", so
the peak goes pale. "Brushed metal ... can only be replicated using an anisotropic model": the highlight
stretches across the grain (https://google.github.io/filament/Filament.md.html, metals table and
anisotropy section). Shader terms: bronze, gold, cream at the peak, stretched highlight, hairlines.

**How the web version layers it.** `pokemon-cards-css` (GPL-3.0; read to describe, nothing taken)
lays a shine of repeating rainbow and dark stripes that moves with the pointer (colour dodge) and a
glare, a soft round highlight at the pointer (overlay), masked per card to the art or the frame; its
Cosmos style swaps the stripes for three galaxy images (https://github.com/simeydotme/pokemon-cards-css,
`public/css/cards/base.css`, `regular-holo.css`, `cosmos-holo.css`). **The dark edge:** its dark
stripes matter as much as the bright ones; a highlight with no falloff reads as a white wash **(mine)**.

**What carries it at 300 pt (mine):** a highlight that follows the hand, colour that changes with tilt,
and contrast between foil and not-foil; cells and hairlines help only once those work. **Wasted at
112 pt (mine):** hairlines, 6 to 10 pt cells and any motion. There a status reads as colour and shape.

## 2. Building it in SwiftUI on iOS 18, no packages

| Modifier (iOS 17) | MSL signature Apple requires | Reads | Can't |
| --- | --- | --- | --- |
| `colorEffect(_ shader: Shader, isEnabled: Bool = true)` | `[[ stitchable ]] half4 name(float2 position, half4 color, args...)` | Its own pixel, "a pre-multiplied color in the destination color space", and position in points | See other pixels |
| `distortionEffect(_ shader: Shader, maxSampleOffset: CGSize, isEnabled: Bool = true)` | `[[ stitchable ]] float2 name(float2 position, args...)` | Position; returns where to sample | Change colour |
| `layerEffect(_ shader: Shader, maxSampleOffset: CGSize, isEnabled: Bool = true)` | `[[ stitchable ]] half4 name(float2 position, SwiftUI::Layer layer, args...)` | Any pixel of "the raster layer created from self" via `layer.sample(position)` | Read past `maxSampleOffset` |

Sources: https://developer.apple.com/documentation/swiftui/view/coloreffect(_:isenabled:),
https://developer.apple.com/documentation/swiftui/view/distortioneffect(_:maxsampleoffset:isenabled:),
https://developer.apple.com/documentation/swiftui/view/layereffect(_:maxsampleoffset:isenabled:).
Apple calls layer effects "effectively a superset of the other two"; SwiftUI "will call your shader
function for every single pixel of your view" (https://developer.apple.com/videos/play/wwdc2024/10151/).

- **Arguments.** `float` to `float4`, `floatArray`, `color`, `colorArray`, `data`, `image`,
  `boundingRect` (https://developer.apple.com/documentation/swiftui/shader/argument). An image becomes
  "a `texture2d<half>` value. Currently only one image parameter is supported per `Shader` instance"
  (https://developer.apple.com/documentation/swiftui/shader/argument/image(_:)). No time input:
  "Shaders have no concept of time" (WWDC24 10151). Size comes from `visualEffect`'s proxy
  (https://developer.apple.com/documentation/swiftui/view/visualeffect(_:)), as `TalkBang` does.
- **A fill** (`Shader` is a `ShapeStyle`, https://developer.apple.com/documentation/swiftui/shader)
  can't see the card, so it can't keep ink as ink; hence `colorEffect` **(mine)**.
- **Precompile.** `compile(as:)`, iOS 18, works "to minimize the chance of stalling when it is first
  used" (https://developer.apple.com/documentation/swiftui/shader/compile(as:)). `dithersColor` stops
  banding in gradients (https://developer.apple.com/documentation/swiftui/shader/ditherscolor).
- **UIKit inside.** For all three: "Views backed by AppKit or UIKit views may not render into the
  filtered layer. Instead, they log a warning and display a placeholder image" (pages above);
  `drawingGroup`, which "flattens a subtree", says the same of "media players"
  (https://developer.apple.com/documentation/swiftui/view/drawinggroup(opaque:colormode:)). Our video
  is `AVPlayerLayer` in a `UIViewRepresentable`, so nothing may wrap it. The card is all SwiftUI, and
  an effect already renders it to a layer, so `drawingGroup` adds nothing **(mine)**.
- **Text in a rasterised layer (mine).** Inside a `scaleEffect` that grows a 112 pt card to 300 pt,
  the bitmap may soften text mid-zoom. Apply the finish at final size, or after landing. Check on device.
- **Under `rotation3DEffect` (mine).** Modifiers apply inside out: `CardFinish` on the flat face, then
  the 3D turn (https://developer.apple.com/documentation/swiftui/visualeffect lists both).
- **30 cards in a `LazyVGrid`.** It creates "items only as needed"
  (https://developer.apple.com/documentation/swiftui/lazyvgrid); I found no Apple figure for many
  effects in a scroll view. Each is likely its own offscreen pass, so the grid stays still **(mine)**.

**iOS 26 (behind `#available`).** `glassEffect(_:in:)`, `Glass` (`.regular`, `.clear`, `.tint`,
`.interactive`; https://developer.apple.com/documentation/swiftui/glass), `scrollEdgeEffectStyle` and
`backgroundExtensionEffect()` are 26.0. Apple: "Don't use Liquid Glass in the content layer"; clear
glass over bright video wants "a dark dimming layer of 35% opacity"
(https://developer.apple.com/design/human-interface-guidelines/materials). So glass for the round
end's buttons, never the backdrop. I found no new blur or shader API in iOS 26 or 27.

## 3. The shaders

`LangBang/DesignSystem/Effects/CardFinish.metal`, original; each returns the card's premultiplied colour
with its finish in. Sticker's `FoilShader.metal` (MIT, https://github.com/bpisano/Sticker) also weights
by brightness; no code is taken from it.

```metal
// CardFinish.metal (untested: written on Linux, never compiled)
#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

namespace cardfinish {
// A stable pseudo-random number in 0...1 for a whole-number cell.
inline float hash(float2 p) { return fract(sin(dot(p, float2(127.1, 311.7))) * 43758.5453); }
// Brightness of the straight (un-premultiplied) colour, Rec. 709 weights.
inline float luma(half4 c) {
    float3 rgb = float3(c.rgb) / max(float(c.a), 0.001);
    return dot(rgb, float3(0.2126, 0.7152, 0.0722));
}
// A rainbow: three cosine waves a third of a turn apart, one per channel.
inline float3 spectrum(float t) { return 0.5 + 0.5 * cos(6.2831853 * (t + float3(0.0, 0.33, 0.67))); }
// Where a lamp in the room reflects on the card, in 0...1 card units. Tilt slides it the other way.
inline float2 lightSpot(float2 tilt) { return 0.5 - tilt * 0.45; }
}

// Rare: one soft band of gloss that slides across the card as the phone tilts.
[[ stitchable ]] half4 sheen(float2 position, half4 color, float2 size, float2 tilt, float strength) {
    if (color.a < 0.004h) { return color; }
    float2 uv = position / size;
    // The band lies on a shallow diagonal through the light spot.
    float d = dot(uv - cardfinish::lightSpot(tilt), normalize(float2(0.55, 0.45)));
    // A bright core and a faint wide skirt, the way lacquer catches a lamp.
    float lit = clamp(exp(-d * d / 0.002) + 0.3 * exp(-d * d / 0.03), 0.0, 1.0);
    // White paper can't get brighter, so the card dims a touch away from the light instead.
    float shade = mix(1.0 - 0.08 * strength, 1.0, lit);
    // Paper takes more gloss than ink, so the word never washes out.
    float gloss = mix(0.35, 1.0, smoothstep(0.3, 0.9, cardfinish::luma(color)));
    float a = float(color.a);
    float3 rgb = float3(color.rgb) * shade + lit * gloss * strength * 0.5 * a;
    return half4(half3(min(rgb, float3(a))), color.a);
}

// Epic: holographic paper. Each cell splits the light into a colour that shifts with tilt; ink stays ink.
[[ stitchable ]] half4 holo(float2 position, half4 color, float2 size, float2 tilt, float strength) {
    if (color.a < 0.004h) { return color; }
    float2 uv = position / size;
    // Glare: a soft round highlight where the light lands, corrected for the card's shape.
    float2 toLight = (uv - cardfinish::lightSpot(tilt)) * float2(1.0, size.y / size.x);
    float glare = exp(-dot(toLight, toLight) / 0.06);
    // Cells about 10 pt wide, each pressed with grooves in its own direction.
    float2 cell = floor(position / 10.0);
    float angle = cardfinish::hash(cell) * 6.2831853;
    // Tilt along the grooves picks the hue; a slow drift across the card keeps neighbours apart.
    float hue = dot(tilt, float2(cos(angle), sin(angle))) * 0.9 + dot(uv, float2(0.6, 0.9)) * 0.7;
    float3 rainbow = mix(cardfinish::spectrum(hue), float3(1.0), 0.35); // pastel, like printed holo
    // About one cell in seven flashes hard at certain angles: the glitter of cracked-ice foil.
    float glint = step(0.85, cardfinish::hash(cell + 31.0)) * smoothstep(0.6, 1.0, cos(hue * 6.2831853));
    // Only bright paper takes the foil, 30% far from the light up to 80% under it.
    float paper = smoothstep(0.55, 0.92, cardfinish::luma(color));
    float amount = paper * strength * mix(0.30, 0.80, glare);
    float a = float(color.a);
    float3 rgb = mix(float3(color.rgb) / a, rainbow, amount) + (glint * 0.35 + glare * 0.18) * paper * strength;
    return half4(half3(min(rgb, float3(1.0)) * a), color.a);
}

// Legendary: a black card stamped in gold. White in the artwork marks where the gold goes.
[[ stitchable ]] half4 goldFoil(float2 position, half4 color, float2 size, float2 tilt, float strength) {
    if (color.a < 0.004h) { return color; }
    float2 uv = position / size;
    // Brushed foil stretches its highlight along the grain: wide across, short down.
    float2 off = (uv - cardfinish::lightSpot(tilt)) * float2(0.35, 1.0);
    float band = exp(-dot(off, off) / 0.025);
    // The grain: each hairline row, about 0.7 pt tall, is a little brighter or darker.
    float grain = 0.85 + 0.15 * cardfinish::hash(float2(3.0, floor(position.y * 1.4)));
    float shine = clamp(band * grain + 0.1, 0.0, 1.0);
    // Bronze in shadow, Filament's gold in the light, pale cream at the very peak.
    float3 metal = mix(float3(0.32, 0.20, 0.07), float3(1.00, 0.85, 0.57), smoothstep(0.0, 0.7, shine));
    metal = mix(metal, float3(1.00, 0.97, 0.88), smoothstep(0.8, 1.0, shine));
    // Sparkle: one 6 pt cell in ten holds a glint that flashes when the tilt points its way.
    float2 cell = floor(position / 6.0);
    float angle = cardfinish::hash(cell) * 6.2831853;
    float facing = max(dot(normalize(tilt + 0.0001), float2(cos(angle), sin(angle))), 0.0);
    float glint = step(0.9, cardfinish::hash(cell + 17.0)) * pow(facing, 24.0) * min(length(tilt) * 3.0, 1.0);
    float foil = smoothstep(0.35, 0.85, cardfinish::luma(color));
    float a = float(color.a);
    float3 rgb = mix(float3(color.rgb) / a, min(metal + glint, float3(1.0)), foil * strength);
    return half4(half3(rgb * a), color.a);
}
```

`LangBang/Presentation/Cards/CardFinish.swift`, original, untested. The project sets
`SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`, so `body` works out everything first and the `@Sendable`
closure captures plain values, as `TalkBang` does.

```swift
import SwiftUI

/// What a word card has earned. Every card starts Common and climbs as tests on its word go right.
enum CardStatus: Int, CaseIterable { case common, rare, epic, legendary }

/// Draws a card's earned finish on its flat face; put `rotation3DEffect` after it. `tilt` is -1...1
/// per axis (TiltSource or a drag); `strength` 0...1 fades it in on a reveal. Common draws nothing.
/// `face.modifier(CardFinish(status: .epic, tilt: tilt.value, strength: 1))`
struct CardFinish: ViewModifier, Animatable {
    var status: CardStatus
    var tilt: CGPoint
    var strength: Double

    var animatableData: AnimatablePair<CGPoint.AnimatableData, Double> {
        get { AnimatablePair(tilt.animatableData, strength) }
        set { tilt.animatableData = newValue.first; strength = newValue.second }
    }

    func body(content: Content) -> some View {
        let function: ShaderFunction = switch status {
        case .common, .rare: ShaderLibrary.sheen
        case .epic: ShaderLibrary.holo
        case .legendary: ShaderLibrary.goldFoil
        }
        let enabled = status != .common && strength > 0
        let (x, y, s) = (tilt.x, tilt.y, strength)
        return content.visualEffect { view, proxy in
            var shader = Shader(function: function, arguments: [
                .float2(proxy.size.width, proxy.size.height), .float2(x, y), .float(s),
            ])
            shader.dithersColor = true
            return view.colorEffect(shader, isEnabled: enabled)
        }
    }
}

/// Compiles the three finishes at launch, so the first Legendary reveal doesn't stall a frame.
func warmCardFinishes() async {
    for f in [ShaderLibrary.sheen, ShaderLibrary.holo, ShaderLibrary.goldFoil] {
        try? await Shader(function: f, arguments: [.float2(1.0, 1.0), .float2(0.0, 0.0), .float(0.0)]).compile(as: .colorEffect)
    }
}
```

How each card is drawn **(mine)**: Rare keeps the red frame; Epic's frame is light silver so the rainbow
runs into it; Legendary is near-black with icon, frame, word and mark in pure white for the shader to gold.

**Most likely to fail to compile:** (1) `half` and `float` mixing: every conversion is written out,
but one missed spot gives "cannot convert"; fix the type, leave the maths. (2) The Swift side:
`Shader(function:arguments:)`, the `switch` expression, the `var shader` in the `@Sendable` closure;
if `ShaderFunction` isn't `Sendable` under the MainActor default, build the `Shader` outside and read
the size with a `GeometryReader`. (3) Name clashes: stitchable names are global across `.metal` files,
and `swiftui-craft.md` sketched a different `sheen`; helpers sit in `namespace cardfinish` for this.

## 4. Tilt

**Reading.** `gravity`, "The gravity acceleration vector expressed in the device's reference frame"
(https://developer.apple.com/documentation/coremotion/cmdevicemotion/gravity), needs no reference
frame and has no yaw drift; `attitude` measures from a frame picked at start
(https://developer.apple.com/documentation/coremotion/getting-processed-device-motion-data), more
than a card needs **(mine)**.

**Rate and battery.** The maximum "is usually at least 100 Hz"; Apple's sample uses 50 Hz (same page).
"The larger the interval, the fewer events are delivered to your app, improving battery life"
(https://developer.apple.com/library/archive/documentation/Performance/Conceptual/EnergyGuide-iOS/MotionBestPractices.html).
"Create only one CMMotionManager object for your app"
(https://developer.apple.com/documentation/coremotion/cmmotionmanager), and "check the timestamps"
(https://developer.apple.com/documentation/coremotion/cmmotionmanager/devicemotionupdateinterval).
60 Hz with time-based smoothing is enough on 120 Hz **(mine)**. No source gives a battery figure; the
redraw per reading costs more than the sensors, so the source drops invisible changes **(mine)**.

**Rest (mine)** is how the phone is held when the card appears, drifting to the current pose over 2.5 s,
so when the hand stops the light eases back to the middle. **Simulator:** if `isDeviceMotionAvailable`
is false, "starting the service doesn't deliver any data" (same page), and the simulator has no sensors
**(mine, check once)**; then a drag moves the light (translation over half the card size).

**Reduce Motion.** Apple's list includes "Tracking animations directly with people's gestures",
"Avoiding animating depth changes in z-axis layers" and "Avoiding animating into and out of blurs"
(https://developer.apple.com/design/human-interface-guidelines/accessibility): no device motion, no
3D turn, but a drag may still move the light.

```swift
// TiltSource.swift (untested, original). Replaces DeviceTilt in swiftui-craft.md.
import CoreMotion
import Observation

/// The phone's tilt for foil cards, -1...1 per axis from how the phone is held: x grows as it rolls
/// right, y as its top tips away. Cards call start() on appear and stop() on disappear.
@MainActor @Observable
final class TiltSource {
    static let shared = TiltSource()
    private(set) var value = CGPoint.zero
    /// False in the simulator, without motion hardware, or while not allowed. Cards then take a drag.
    private(set) var isLive = false
    /// Set by the app root: false under Reduce Motion, Low Power Mode, serious heat, or in the background.
    var allowed = true { didSet { allowed ? resume() : pause() } }

    @ObservationIgnored private let manager = CMMotionManager()
    @ObservationIgnored private var users = 0
    @ObservationIgnored private var rest: SIMD2<Double>?
    @ObservationIgnored private var smooth = SIMD2<Double>.zero
    @ObservationIgnored private var last: TimeInterval?
    /// 20 degrees from rest is full range; the reading follows the hand in 0.08 s, rest follows in 2.5 s.
    private let reach = 20.0 * .pi / 180, follow = 0.08, settle = 2.5

    func start() { users += 1; if users == 1 { resume() } }
    func stop() { users = max(0, users - 1); if users == 0 { pause() } }

    private func resume() {
        guard allowed, users > 0, manager.isDeviceMotionAvailable, !manager.isDeviceMotionActive else { return }
        manager.deviceMotionUpdateInterval = 1.0 / 60.0
        manager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
            guard let motion else { return }
            MainActor.assumeIsolated { self?.take(motion) }
        }
        isLive = true
    }

    private func pause() {
        manager.stopDeviceMotionUpdates()
        isLive = false
        (rest, last, smooth) = (nil, nil, .zero)
        value = .zero // the card animates back with LBMotion.arrive
    }

    private func take(_ motion: CMDeviceMotion) {
        let g = motion.gravity
        // Roll side to side, and pitch from upright (0) toward lying flat (pi / 2).
        let angles = SIMD2(asin(max(-1, min(1, g.x))), atan2(-g.z, -g.y))
        let dt = last.map { motion.timestamp - $0 } ?? 0
        last = motion.timestamp
        var rest = self.rest ?? angles
        rest += (angles - rest) * (1 - exp(-dt / settle))
        self.rest = rest
        let target = ((angles - rest) / reach).clamped(lowerBound: SIMD2(repeating: -1), upperBound: SIMD2(repeating: 1))
        smooth += (target - smooth) * (1 - exp(-dt / follow))
        // Skip changes too small to see, so a phone lying still doesn't redraw the card.
        if abs(smooth.x - value.x) > 0.002 || abs(smooth.y - value.y) > 0.002 {
            value = CGPoint(x: smooth.x, y: smooth.y)
        }
    }
}
```

The app root sets `allowed` from Reduce Motion, `scenePhase`, `isLowPowerModeEnabled` and `thermalState`
below `.serious`, re-run on `NSProcessInfoPowerStateDidChange` and `thermalStateDidChangeNotification`,
received on main since they can arrive on any thread **(mine)**.

## 5. A pattern without a texture

**Procedural, as above.** A hash per cell sets its groove direction and glint chance: a few
multiply-adds and one `sin` per pixel, no asset, sharp at any size **(mine)**. Inferno notes the GPU
is "heavily optimized for ... half-precision" (https://github.com/twostraws/Inferno, README); keep the
hash in `float` anyway, since `sin` of large values loses precision in `half` **(mine)**.

**One small texture.** WWDC26 passes a noise image that "arrives as texture2d", sampled "with repeat
mode so it tiles" (https://developer.apple.com/videos/play/wwdc2026/322/); one image per shader.
Worth it only for a drawn pattern: a 256 px tile of tiny bangs from the icon, pressed into the
Legendary gold and showing only as the phone tilts **(mine)**. **Cheaper? (mine)** About 1.2 million
pixels per card on 3x; either costs a fraction of a millisecond, so choose on design.

## 6. Blur overlays that feel premium

- **`blur(radius:opaque:)`** "Applies a Gaussian blur to this view"
  (https://developer.apple.com/documentation/swiftui/view/blur(radius:opaque:)); its radius animates.
  WWDC26 322 softens cover art with `.blur(radius: 30)` under a shader.
- **`Material`** (`ultraThin` to `ultraThick`) "resembles heavily frosted glass" and "blurs a
  background that's part of your app" (https://developer.apple.com/documentation/swiftui/material),
  video included. It fades in; its blur can't grow **(mine)**.
- **Variable blur:** none native on iOS 18. Glur (MIT, "no private APIs" except its `GlurBackdrop`,
  https://github.com/joogps/Glur) and Inferno's Variable Blur exist; a full-screen backdrop needs neither.

**Over Your words, behind a dealt-up card (values mine).** A light veil keeps it airy where black made
it heavy; going back takes 0.22 s, quicker than coming in.
```swift
grid
    .blur(radius: dealt ? 14 : 0)
    .scaleEffect(dealt ? 0.96 : 1)            // the room steps back as the card comes forward
    .overlay { LBColor.paper.opacity(dealt ? 0.35 : 0).ignoresSafeArea().allowsHitTesting(false) }
    .animation(.timingCurve(0.22, 1, 0.36, 1, duration: 0.32), value: dealt)
```

**Over video, behind the round-end hand.** No shader reads the player and a material can't grow, so
when the clip pauses, lay its paused frame on top as an image and blur that **(mine)**:

```swift
ClipFrame(url: url, seconds: pausedAt)
    .blur(radius: ended ? 24 : 0, opaque: true)
    .saturation(ended ? 1.15 : 1)             // colour survives the blur, so it reads rich, not grey
    .overlay { Color.black.opacity(ended ? 0.28 : 0) }
    .ignoresSafeArea()
    .animation(.timingCurve(0.22, 1, 0.36, 1, duration: 0.42), value: ended)
```

The first frame matches the paused video, so the swap can't be seen **(mine)**. 0.28 black keeps white
text readable over a bright clip; Apple's figure for clear glass over bright media is 35% (section 2).

**Accessibility.** Under Reduce Transparency, "backgrounds should not be semi-transparent; they should
be opaque" (https://developer.apple.com/documentation/swiftui/environmentvalues/accessibilityreducetransparency):
paper at 0.94 over the grid, black at 0.9 over video, no blur. Under Reduce Motion, no radius animation
(section 4); fade the blurred backdrop in with opacity.

## 7. Performance and safety

Measure on the oldest supported phone and on a 120 Hz one **(budgets mine)**:

| Measure | Tool | Budget |
| --- | --- | --- |
| Tilting a Legendary at 300 pt | Instruments, Animation Hitches | No hitches; frames inside 8.3 ms at 120 Hz |
| GPU time of the finish | Metal System Trace, card with `isEnabled` on and off | Under 1 ms a frame |
| First reveal frame | Same trace, with and without `warmCardFinishes()` | No frame over 16.7 ms |
| Scrolling 200 cards in Your words | Animation Hitches | No hitches, zero shaders running |
| 5 minutes of tilting | Xcode energy gauge | "Low" impact |
| Phone lying still | Count `TiltSource.value` changes | Zero after the first second |

**Switch the live finish off** in Low Power Mode, "Reducing CPU and GPU performance"
(https://developer.apple.com/documentation/foundation/processinfo/islowpowermodeenabled); at serious
or critical heat, as "your app should reduce usage of system resources"
(https://developer.apple.com/documentation/foundation/processinfo/thermalstate-swift.property); under
Reduce Motion (drag still works); in the background; when no card shows.

**A fallback that looks deliberate (mine).** Keep the shader, freeze tilt at `CGPoint(x: 0.25, y: -0.2)`
so the light sits off centre like a card photographed under a lamp, strength 1: gold stays gold, holo
keeps its colours, only the movement goes. The grid draws stills with no shader: Rare a red edge, Epic
a pastel `LinearGradient` wash and silver edge, Legendary black with a gold gradient icon and edge.

## 8. References to look at by eye

| Reference | What it shows | Licence | Last push |
| --- | --- | --- | --- |
| [Sticker](https://github.com/bpisano/Sticker) | A foil `colorEffect` weighted by brightness | MIT | 23-07-2026 |
| [SwiftUIShaders](https://github.com/krispuckett/SwiftUIShaders) | `bcs_holographic` (see `swiftui-craft.md`) | MIT | 30-09-2026 |
| [Inferno](https://github.com/twostraws/Inferno) | Shader primer, Shimmer, Variable Blur | GitHub says NOASSERTION; its `LICENSE` lists each shader as MIT (`swiftui-craft.md`) | 17-05-2026 |
| [Glur](https://github.com/joogps/Glur) | Progressive blur in Metal | MIT | 30-10-2026 |
| [pokemon-cards-css](https://github.com/simeydotme/pokemon-cards-css), [demo](https://poke-holo.simey.me/) | Holo layering by rarity; look only | GPL-3.0 | 15-12-2025 |
| [ShaderKit](https://github.com/jamesrochabrun/ShaderKit) | A card system; "Based on CSS" headers make it learn-only | MIT on paper | 19-08-2026 |

Reading: GPU Gems chapter 8, the Octane write-up and Filament (section 1). Sessions: WWDC23 10148
"What's new in SwiftUI" (https://developer.apple.com/videos/play/wwdc2023/10148/), WWDC24 10151
"Create custom visual effects with SwiftUI", WWDC25 219 "Meet Liquid Glass"
(https://developer.apple.com/videos/play/wwdc2025/219/), WWDC25 323 "Build a SwiftUI app with the
new design" (https://developer.apple.com/videos/play/wwdc2025/323/), WWDC26 322 (section 5).

## Could not open

- Apple Developer Forums (https://developer.apple.com/forums/thread/4140 on blur radius, and the
  scroll-view GPU threads): a security check blocked every fetch. Nothing here rests on them.
- Bulbapedia's holofoil pages (Cloudflare); Inigo Quilez's palettes article ("page not found", so the
  cosine rainbow is written from the maths); Apple's Metal shader performance tech talk (not opened).
- SwiftUIShaders' holo file had moved, so its description is from `swiftui-craft.md`. No posts on X
  were needed or opened. Nothing above was compiled, run or timed on a device.
