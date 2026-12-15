# A: One menu under the dots

Iteration. The first menu hid Hands-free behind a second menu that repeated four
actions. Now the switch comes first. Replay starts the clip again. Slower changes
the speed at the current frame. Subtitles shows all three choices. Like, Share and
Report sit below them. Topics stays in Settings because changing it starts a new round.

The [exercise plan](../../exercise-v1/PLAN.md#screens) calls the Like action Banger.
The [study flow audit](../../exercise-v1/STUDY-FLOW-AUDIT.md#line-by-line) lists
the steps that teach and test a word. It doesn't list liking a clip. A like stays
on the phone and earns no EXP. The menu shows Liked and lets you undo it.

The mark uses the same Metal pass as the [sticker fragments](../refracted-light/README.md).
Double tap the picture and the mark lands under your finger. The menu puts it
near the centre of the clip. An undo or another double tap on a liked clip stays quiet.

## One button beside the word

A v2 keeps the two rows. One 100 by 62 point button takes the space of the two
44-point circles and the 12-point gap. Either end opens the same menu. The word,
its drawing and all ten dots stay in place.

The white ticket moves between Watch, Words and Talk. The two small cuts travel
with it, leaving the dark bar and the rectangular tap areas intact.

Before left, after right. Same clip and playback position.

![One wide button replaces the two circles](ticket-tabs.png)
![Like moves into the menu beside Share and Report](ticket-menu.png)
![The selected ticket on Watch, Words and Talk](ticket-states.png)

The same menu before and after a like. Tap Liked to undo it.

![Like and Liked in the bottom row of clip tools](ticket-like.png)

### Requests for A v2

> AV2, and I assume the components of, I would maybe just keep the fire the same red as we added. Okay, and don't combine this like a tab above it. Okay, it's just, so keep the fire as is, I don't care. I like this tabs with this cutouts. I would still work on these buttons more. [Image: 75259.png; ref=image_8c09e205-6d8a-43fd-98f9-4229475e9c6c]

> I think we need even a like button. Again, it doesn't serve any function. Why should it be there? Okay, so I would just instead make one large button for the 3 dots, and that's it, to be honest.

> Okay, then we can keep the like, just maybe in some better format. I don't know.

## Request

> The A menu indeed. Of course, refine it a little bit, but I think it's really great. [Image: 33693.png; ref=image_a3e3af89-301d-4827-8dcc-8c552f8d1e53]  Mark, that's short for like. Is that also in the flow? If that is there in the flow and it's important, again, when it pops out of the screen because you liked it, make it also refract that like the exclamation marks when the sticker pops up. I think that would be super cool.

## Before and after

Same iPhone 17 Pro simulator, same food clip at 0.48 seconds. Previous build on
the left, A on the right.

![The first tap on the dots](menu.jpg)
![Close-up of the mark during a double tap](like.jpg)

## Panels inside the front card

The menu used to reach past the clip onto the next card. The menu, Report and word
preview now sit 10 points inside the clip. Subtracting that gap from the clip's
28-point radius gives each panel an 18-point radius. The bottom curves share a centre.

Before above, after below. The menu and the word preview now end on the same line.

![Menu and word preview on the same paused frame](panels.jpg)

To check the edges on an iPhone 17 Pro simulator, launch with
`-reset -muted -topics food -jump clip -freezeAt 0.48`. Add `-more` for the first
capture and `-dictionary` for the second. Run `python3 scripts/check-clip-panels.py tools.png word.png`
on the original PNGs with Pillow installed.

Like used to flash two exclamation marks. Now the button and the flash use the same
star. The small star splits the light over a shorter distance so its tips stay separate.
Before on the left, after on the right.

![Double tap on the same clip, about 90 milliseconds into the flash](like-star.jpg)

### Request

> Here, like, all the menus concentrically fit within the feed card with their corners and padding, as well as the ones from text, like preview, you know, like the dictionary when you click on the text, the same one also does the same, you know. So it looks really good. The like one, I mean it's a star, but it was supposed to be in this, like, exactly this dithered way, right? This is not dithered, but, you know, this, like, refractory way.
