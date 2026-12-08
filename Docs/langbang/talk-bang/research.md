# Talking bang research

08-12-2026. Prototype behind `-talkBang`. The orb stays the default.

The ask was to turn the red orb on the Talk tab into Bang himself: the two glass bangs from the icon, talking. This note covers how to draw it, how it acts, what it costs, and ends with one recommendation. The build that follows the recommendation is in `LangBang/Presentation/Talk/TalkBang.swift` and `TalkBang.metal`.

![Idle, listening and speaking](states.png)

Clip: `exports/langbang-talk-bang-13s.mp4` (idle, then listening, then speaking, from `-talkBang demo`).

## Drawing glass on iOS 18

| Option | What it gives | What it costs |
|---|---|---|
| SwiftUI shader, `.layerEffect` | Per-pixel control, reads the pixels behind for refraction, lives inside the view tree | One `.metal` file. Xcode 26 ships without the Metal compiler, so every Mac that builds this needs `xcodebuild -downloadComponent MetalToolchain` once (838 MB; I had to run it on the Mac) |
| SwiftUI shader, `.colorEffect` | Per-pixel colour, cheapest | Can't sample neighbours, so no refraction |
| SwiftUI shader, `.distortionEffect` | Moves existing pixels around, good for a wobble on a picture | Can't change colour, so no rim or light |
| Mask over `LaunchMark` | The icon's exact look, already used by the preloader | A flat picture. It can scale and rotate, but the dot can't open and the light can't move |
| RealityKit | Real 3D, real lighting, the bang could turn | A modelled mesh, a second render loop beside SwiftUI, more memory, and the flat glossy icon look is harder to hit in 3D than to paint in 2D |
| SceneKit | Same as RealityKit | Apple deprecated it at WWDC25, so new work there is a dead end |
| Rive | A designer owns the states, as Duolingo does with Lily | A new dependency (the app already redrew the streak flame in SwiftUI to avoid one), and Rive draws vectors, so no refraction |

All three SwiftUI modifiers take a `[[ stitchable ]]` Metal function and run on iOS 17 and later. `.layerEffect` is the only one that can bend what sits behind, so that's the one I used.

### A distance field beats a mask

The mask route gives the icon pixel for pixel and then stops. A signed distance field is a function that says how far each pixel is from the outline. From it the shader gets the edge (anti-aliased for free), a slope to light (the field's gradient), and a shape it can bend with a few multiplies: stretch a bar, push the two bangs apart, open the dot into an oval.

The price is that the outline is rebuilt from maths, not traced from the SVG. Each bar is the SVG's two tapered sides cut by the circle through its dome, with every corner rounded by 24 units. That lands within a few units of the icon, and the dome's shoulders sit slightly squarer than the icon's. My first try was a union of a trapezoid, an ellipse and a circle, and the bevel showed every seam between them as a crease. Rounding one convex shape fixed it.

### What sells the glass

On a black screen refraction barely shows, because there's nothing behind the glass to bend. I kept it, bending a dark red halo, because it costs one sample and starts to matter as soon as something sits behind Bang, like the transcript or the saved-word chips. What carries the look:

- A bevel, so thin parts read as round rods and the wide top as a domed slab.
- The icon's own gradient per piece (light at 0.38, 0.32 of each piece's box).
- A thin bright edge on the lit side and a fresnel rim, both sharp. A broad pink rim made it look like jelly.
- One hard specular, up and left, matching the icon's gloss.
- A warm caustic on the far side, where light that went through would gather.
- Static grain at the screen's pixel size, like the icon's.

Red stays dark at rest. The glass is dark ruby when idle and the icon's full red only comes in when Bang speaks, scaled by his voice. That keeps red meaning something on this screen.

## Making it a character

| State | What moves | Driven by |
|---|---|---|
| Idle | Breathes (1.2% scale) and sways (1.2°). 30 fps | Time |
| Listening | Leans in (4.5% larger, tilted 3°), the ¡ dot nods toward its bar, the rim catches light | Mic loudness |
| Speaking | Bars stretch up to 11% and bounce 26 units apart on loud syllables, then slam back like the preloader. The ! dot opens up to 42% taller. The glass lights from inside | Agent loudness |

Loudness arrives in steps, one per audio chunk. A loose spring (response 0.2, damping 0.32) on the value turns each step into a small overshoot, which is where the wobble comes from. The shader holds no state, and SwiftUI does the springing through an `Animatable` modifier.

### The dot is the mouth. No eyes

The ! dot opening and closing reads as talking straight away in the clip. Eyes would turn the mark into a mascot. That's Duolingo's territory, it needs a face plane the glass doesn't have, and it breaks the one cheeky idea, a punctuation mark that talks. If Bang ever needs to emote, the bars can do it: a slump, a jump, the two bangs hugging.

### Loudness now, character timing later

ElevenLabs' agent WebSocket sends more than audio. Its `audio` event has an optional `alignment` with `chars`, `char_start_times_ms` and `char_durations_ms`, which their docs describe as "useful for synchronized text display or lip-syncing". I found no visemes in the pages I read. `Conversation.swift` ignores alignment today.

For Japanese this is good news. Every kana ends on one of five vowels, so characters map to five mouth shapes with a lookup table, which English spelling never allows. Whether our agent actually sends `alignment` needs a live call to check; it's optional in the schema and I didn't run one.

### References

- Duolingo's video call with Lily: https://blog.duolingo.com/video-call/
- Rive on how the state machine drives Lily's mouth and expressions: https://rive.app/blog/duolingo-s-ai-powered-video-call-brings-lily-to-life
- ElevenLabs agent WebSocket, the audio event's `alignment`: https://elevenlabs.io/docs/agents-platform/api-reference/agents-platform/websocket
- ElevenLabs client events: https://elevenlabs.io/docs/agents-platform/customization/events/client-events
- SwiftUI `layerEffect`: https://developer.apple.com/documentation/swiftui/view/layereffect(_:maxsampleoffset:isenabled:)
- Siri's edge glow in iOS 18, the case for light over a face: https://www.apple.com/siri/

## Performance

- The view is 300 by 330 points, about 890,000 pixels at 3x. Each pixel evaluates the field five times (one for the edge, four for the slope), and each evaluation is two bangs of a few lines of maths. That's small for any A-series GPU, but I haven't measured it on a phone. The simulator says nothing about a phone's GPU.
- The simulator recording ran at 121 fps on average, so the timeline follows ProMotion. On a real iPhone, going past 60 for custom animation also needs `CADisableMinimumFrameDurationOnPhone` in the Info.plist. I left that out because it's outside the Talk files.
- Idle drops to 30 fps. Breathing that slow doesn't need more.
- Reduce Motion freezes the shape, pauses the timeline at rest, and keeps only the light following the voice, the same contract as the orb.
- A live call already runs the mic, the audio engine and a socket, so the shader is a small part of that call's battery cost. At rest it's the only thing drawing, which is why idle runs at 30.

## Not checked

- A live call with `-talkBang 1`. The demo drives the states with fake loudness.
- GPU time and battery on a device, in Instruments.
- Whether our agent sends `alignment`.

## Recommendation

Keep the SwiftUI `.layerEffect` shader on a distance field, as built. It is one file, it draws the icon's glass closely enough, and the dot opening as a mouth sells talking with no face. Next, in order: run a live call on a phone with Instruments open, add the ProMotion key, then read `alignment` and time the mouth to each kana's vowel.
