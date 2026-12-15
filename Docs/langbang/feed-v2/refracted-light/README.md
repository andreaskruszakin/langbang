# Light from the swipe

Iteration. In the phone capture, a white band bends around the speaker. Look either side
of it and the same detail splits into warm and blue streaks. The old progress bar had
the colours, but every point along the gradient looked the same from top to bottom.

## What carries over

The 16 lenses in `glassSmear` read a frame of real video. They take 24 samples for
each of the three colour channels. A three-point EXP bar has no scene behind it to
sample. `Refraction.h` puts a curved strip of light behind the lenses instead. Its
centre, bend and colour separation follow the swipe. The swipe code itself stays put.

- Each bar catches the light for 800 ms. The reflection stops at the earned edge.
  Reduce Motion skips the pass.
- On Hello and Talk the reflection follows the bevel around both dots. A louder syllable
  brightens it without resetting the clock that drives the mouth. The small onboarding
  host catches the same light when tapped.
- An icon can't run a shader. The renderer freezes the crest in the original SVG outline
  and puts the tails on the ground layer. Icon Composer can still light the hard edges.
- The strokes and dots fly apart at impact, 110 ms into the sticker's entrance.
  One canvas draws the pieces. One pass bends them, stretches the light and separates
  the colours. The title stays in front. Reduce Motion keeps the award and its haptic.

## Why the next speaker appeared late

All the clips are local. The old deck created a player ahead of time but waited to
mount its display layer until the card reached the front. It also sought back to zero
on a fresh player. A landscape poster filled the card, then the video shrank to fit.

Now the next video waits paused in the same layer that plays it. The strip at the
bottom shows a slice of that picture. A third card still uses a poster. Only the
front clip plays, accepts taps and earns credit. A replay or a return to a used clip
still seeks to the start.

`testNextVideoIsReadyBeforeTheSwipeFinishes` compares `AVPlayerLayer.isReadyForDisplay`
with the deck's change of page. It also checks that the same page doesn't create
another ready layer on promotion. The first food swipe on an iPhone 17 Pro simulator
went from 127 ms late to ready in advance. Three consecutive handoffs had zero
remaining wait for the first frame. This measures readiness, not device frame rate.

![First frame wait before and after](handoff.png)

The food deck used the same device and launch flags for both runs. In the first
trace the deck switched at 6,815 ms and the layer reported ready at 6,942 ms.
In the updated deck the first frames of the next three clips were ready 6,230 ms,
5,072 ms and 5,014 ms before the switch. These leads depend on when the tester
swipes. An immediate second swipe can still outrun the decoder.

![The clip at rest and during a held swipe, with the next speaker visible](swipe.jpg)

## Button audit

The extra step is inside the dots. The first menu offers six choices. More repeats
four and hides the switch a new learner needs to stop automatic playback.

| Control | Judgment |
| --- | --- |
| Dots, then More | Make the dots open one set of controls. Put Hands-free first and keep the explicit subtitle choices. Keep Replay, Slower and Share once each. Leave Report at the end. |
| Topics | A change starts the round over. Keep it in Settings unless the feed makes that consequence clear before a learner commits. |
| Bang button | Keep it. Double tap only likes a clip. The button shows the state and can undo it. Likes stay on this phone. |
| Word in hand | Keep it. It answers how many clips remain and opens the review plan. Tapping a subtitle answers a different question: what did that person say? |
| Word arrows and Done | Keep them. They offer a visible alternative to two directions of swipe. The arrows stop at the ends of the sentence. |
| Level and words seen | Keep the level shortcut for daily progress. Words seen duplicates the Words tab, but it is the landing spot for a correct answer. Keep the count and test removing the shortcut first if space gets tight. |
| Watch, Words, Talk | Keep all three. Playback remembers a deliberate pause across tabs. Talk needs one start/end action. |
| Onboarding and stickers | Keep Back and Continue where they are. A sticker clears itself and needs no confirmation. |

No button was removed. Simulator checks covered Like and undo, pause, replay, scrubbing,
Slower, subtitle modes, Hands-free, the study bar and round details. Share sends the
sentence and its translation. Report logs a reason locally. Those two actions and
changing topics mid-round were reviewed in code only. This is a task audit, with
no usage data about how easily people discover the controls.

## Sources

- [Apple: first frame readiness](https://developer.apple.com/documentation/avfoundation/avplayerlayer/isreadyfordisplay). A player can exist before its layer has a picture.
- [Apple: SwiftUI layer sampling](https://developer.apple.com/documentation/swiftui/view/layereffect(_:maxsampleoffset:isenabled:)). Each pass declares how far it reads past the current pixel.
- [Fluted glass](https://shader.gallery/fluted/). A cylindrical lens bends colour channels by slightly different amounts. LangBang uses the swipe's sinusoidal bend and an analytic light source.
- [Apple: app icons](https://developer.apple.com/design/human-interface-guidelines/app-icons). The system adds highlights, so the two foreground strokes need distinct edges at small sizes.

## Before and after

Previous build on the left, new build on the right. The app captures use the same
iPhone 17 Pro simulator. The icon pair uses the generated artwork. At 12 frames
per second the sticker check found the split light in five frames during impact
and none with Reduce Motion. The first attempt drew the pieces behind the sticker
until it left. The same check failed on that recording.

![Talk at rest with Reduce Motion](talk.jpg)
![App icon at the same size](icon.jpg)
![Welcome screen](welcome.jpg)
![Level choice and small Bang](host.jpg)
![Level progress in detail](rail.jpg)
![Five clips in a row](sticker.jpg)

## One bar for EXP

Two completed rounds and 40 EXP to go looked like two competing scores.
The week now shows how many rounds you finished. Once you meet your goal,
a check appears beside “Goal met”. Extra rounds still count. Only the level
has a bar.

![Two rounds and 560 EXP on the same phone, before left and after right](one-bar.png)

The old shader spread the dot's colour split across 19% of the fill on each
side. On an eight-point dot that meant about a point and a half. On a
277-point fill it meant 53 points. Repeating the lens also left a hard seam
every time it started over.

`railLight` uses one continuous curve, with the sticker's warm and cool inks
fading into the pale centre. Only the moving reflection separates the three
colour channels. The grey track stays grey, even during the first 10 EXP.

![Onboarding above Watch, before left and after right](soft-rails.png)

On an iPhone 17 Pro at 560 EXP, the largest jump between adjacent pixels
inside the fill fell from 67 to 1 on a 0–255 scale. This measures the biggest
change in any RGB channel, excluding the rounded caps. Run
`python3 scripts/check-frost.py panel progress.png` on a native screenshot
at that level with the goal met. `python3 scripts/check-frost.py gain exp-dir`
checks the first gain with and without Reduce Motion.

Two references informed the change: [the small wavelength differences in
glass](https://www.pbr-book.org/4ed/Reflection_Models/Specular_Reflection_and_Transmission)
and [how a colour blend can stray through an unrelated hue](https://bottosson.github.io/posts/oklab/).
The bar approximates the effect in a single Metal pass.

### Request

> I don't like the colors in the bars. I think they're not exactly representing of the other visuals that use this shadering well. I think this, I don't know, do more research how to do this so it's like very nice, very smooth gradient like the other ones and shaders. So it's not, you know, like in other places it doesn't feel so cheap, like on the stickers, on the balls, it feels more blended, you know. Also you don't need the thing that are the 2 bars for leveling up and for rounds or competing. Redesign that. This, I think it's good. Like, again, let's evaluate if this is generally better direction of what he wanted or it's again more of the same.

## B: streak beside the word count

The level bar gave no hint that it opened the calendar and stickers. B keeps
the word count in the same row and gives the streak its own button. Both
the flame and the level open Your progress. The mini deck still opens Words.

The paused clip catches the same light as a swipe. The sheet holds a second
reflection behind its title, leaving the days, level and stickers clear. At
640 EXP the learner sees why the bar is only a tenth full: level 3 started
at 600 and level 4 starts at 1,000. Reduce Motion keeps the clip clear and
the reflection still.

![The same five-day streak before and after opening progress from the flame](streak-panel.jpg)

Only the thickness carries over from Watch. Onboarding fills the space
between Back and the flame again, 272 points on the iPhone 17 Pro. The plan
bar returns to 198 points. Each fill uses the dot's split light, from gold
through white to blue. The moving reflection has the same colours.

![Onboarding and Watch, each before and after](streak-bars.png)

### Request for B

> I do like B, but I would add this like shimmer refractory overlay, which the expanded progress tab sits on and just slightly update the progress tab as well. So it's a bit better design. [Image: 25677.png; ref=image_e06f4348-29b0-4fbe-b14b-146a1512b8b0] [Image: 24125.png; ref=image_d1d64815-563d-4ce9-be23-0c990696c59c] Make the colors of the progress bar and how it progresses as well in the onboarding in here use this sort of style of refraction coloring like the balls have. I think this is much better. The length of the progress bar on onboarding should be the same as it was before, but we just wanted to change the thickness.

## Progress in 0.2.0

The first pass changed the onboarding bar from 272 by 8 points on an iPhone 17 Pro
to match the feed at 165 by 3 points. B above restores its length. The level label
and word count keep their space as the numbers change. The light bends through
the fill once on each step. Reduce Motion keeps the colours still.

Onboarding left, Watch right. Before above, after below.

![The onboarding and level bars on the same phone](progress-rails.png)

The new word lost its marker just when the speaker said it. The dot now changes
ink with the subtitle. Its position stays put and the edges still split the light.
The quiz hides the marker so it can't give the word away.

Speaking left, between mentions right. Before above, after below.

![The dot on white and dark subtitles](word-markers.png)

`python3 scripts/check-frost.py progress level.png speaking.png quiet.png` measures
the original simulator captures. The script lists the launch arguments.

### Request

> The progress bar is the same sort of refractory shimmer effect. So the same width, right? So I would like the progress bar on onboarding to have the same width that it has on the feed screen. And again, this like refractory effect. [Image: 55757.png; ref=image_d0e1809d-123a-4ba8-964e-a8f94931daac] These cards have this like nice refractory ball. It's super cool, but on when it's highlighted with white, you cannot see the ball. So I would say it should sort of maybe inverse or something that the ball, so it's like black refracted a bit on the white one so you can still see it. Yeah, that'll be better professional look.  You don't know that your sort of progress of your account is inside of the level 1, like your streaks and shits like that. Like, can we design this somehow better? I don't know how, but let's brainstorm a little bit on that one, because I think that would be good to do. And generally, so I would brainstorm there and again run Granola meeting and the flow. If this checks what Yannick has in mind, is this like better polish than we used to have before? Yeah. And after we all do all of these changes, we call it LangBang 0.2.0. So they also know like this is actually totally a bit revamped version of the experience.
