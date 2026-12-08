# Talking bang research

08-12-2026. Built and on by default. The orb is gone.

The ask was to turn the red orb on the Talk tab into Bang himself: the two glass bangs from the icon, talking. This note covers how to draw it, how it acts, what it costs, and ends with one recommendation. Andreas took the recommendation, so the build follows it: `LangBang/Presentation/Talk/TalkBang.swift` and `TalkBang.metal` draw Bang, and `LangBang/Core/Services/LipSync.swift` times his mouth.

![Idle, listening and speaking](states.png)

Clip: `exports/langbang-talk-bang-14s.mp4` (idle, then listening, then speaking, from `-talkBang demo`).

The ! dot saying "やあ！今日は何を食べた？" with the timings a live call sent, one frame every 80 ms:

![The mouth through one line](mouth.png)

The same line in a live call from the app, one frame every 80 ms:

![The mouth in a live call](mouth-live.png)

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
| Speaking | Bars stretch up to 11% and bounce 26 units apart on loud syllables, then slam back like the preloader. The ! dot takes the shape of each vowel. The glass lights from inside | Agent loudness, and the alignment for the mouth |

Loudness arrives in steps, one per audio chunk. A loose spring (response 0.2, damping 0.32) on the value turns each step into a small overshoot, which is where the wobble comes from. The shader holds no state, and SwiftUI does the springing through an `Animatable` modifier.

### The dot is the mouth. No eyes

The ! dot opening and closing reads as talking straight away in the clip. Eyes would turn the mark into a mascot. That's Duolingo's territory, it needs a face plane the glass doesn't have, and it breaks the one cheeky idea, a punctuation mark that talks. If Bang ever needs to emote, the bars can do it: a slump, a jump, the two bangs hugging.

### The mouth follows the characters Bang says

ElevenLabs' agent WebSocket sends more than audio. Its `audio` event has an optional `alignment` with `chars`, `char_start_times_ms` and `char_durations_ms`, which their docs describe as "useful for synchronized text display or lip-syncing". I found no visemes in the pages I read.

Our agent does send it. A test call on 08-12-2026 got this with the first chunk of the opening line:

```
chars:     や  あ  ！  今   日   は   何   を    食    べ    た    ？    (space)
starts ms: 0  232 290 383 615 720 789 1091 1173 1347 1451 1683 1753
```

Kanji come through as single characters with no reading, so the app reads them itself. `CFStringTokenizer` with a Japanese locale splits the chunk into words and gives each one a Latin transcription on device: 今日 is kyou, 何 is nan, 食べ is tabe. Every syllable ends on one of five vowels, so the readings map to five shapes, plus closed lips for m, b, p, a final n and a doubled consonant. Each word's shapes share the time its characters take, so the mouth stays on the voice even inside a kanji.

| Shape | ! dot, width by height |
|---|---|
| a | 1.04 by 1.46, open and tall |
| i | 1.24 by 0.82, wide and flat |
| u | 0.80 by 0.98, small and round |
| e | 1.14 by 1.12 |
| o | 0.90 by 1.34, round and tall |
| closed | 1.12 by 0.74, pressed flat |

Loudness sets how far each shape opens (60% to 100%), so a quiet "a" is still an "a". Shapes change over 50 ms. If a chunk comes without alignment, the dot falls back to opening with loudness.

### Timing comes from the player, not the socket

The agent sends a whole reply much faster than it plays: the opening line's 1.9 seconds of audio arrived in one event. The orb set its loudness when a chunk arrived, so during playback it sat on whatever the last chunk measured. On the simulator that chunk's "played" callback came 8.8 seconds after it arrived, because the voice-processing output there drains slowly.

So `ConversationAudio` keeps its own timeline. Each chunk is placed after the audio already queued on the player's clock, with a loudness envelope in 40 ms steps. The character reads `heardNow()` every frame, and that call takes the player's playhead (`lastRenderTime`) minus the output latency. On the simulator the player never reports a render time, so the wall clock since the first chunk stands in. An interruption resets the player's clock, the queue and the mouth.

Bang's voice measured about three times quieter than the mic hears the learner (an RMS near 0.04 on syllables), so his envelope gets a gain of 18 against the mic's 6. Before that, his loudest syllable reached 0.25 and the bars barely moved.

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

- The mouth against real sound on a phone. The live call ran on the simulator, where the player reports no render time and the wall clock stands in. On a phone the playhead drives it, and an offset would show there first.
- GPU time and battery on a device, in Instruments.

## Recommendation

Keep the SwiftUI `.layerEffect` shader on a distance field, as built. It is one file, it draws the icon's glass closely enough, and the dot as a mouth sells talking with no face. Done on 08-12-2026: the bang replaced the orb, and the mouth follows each vowel from the alignment. Next: a live call on a phone with Instruments open, then the ProMotion key.
