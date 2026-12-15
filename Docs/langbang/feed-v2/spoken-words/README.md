# Look up what you heard

Iteration. The speaker says 美味しそうな, which means “tasty-looking”. The old sheet
opened on 美味しい, “tasty”. A tap now pauses the clip and opens the word as spoken.
Full dictionary still opens the headword and four tabs.

## B: The subtitle becomes a card

> I don't know how it looks like because, you know, you press this on the screen and how this should open, like within the screen as like this overlay, or like how, how better this can look like. Like, do we have some inspiration from Mobbin maybe or something?

> I do like B

The first preview repeated the whole sentence above the word. In B the chip itself
opens into a white card, leaving the speaker in place. Swipe sideways or tap an arrow
to move along the line. Swipe down, tap Done or tap the picture to return. If you
paused the clip yourself, it stays paused.

The picker used a 280 ms opening, a 33 pt word, 8% dimming and 21 pt corners.
That version closed in 150 ms. Reduce Motion skips the flight.

![First preview and B on the same frame of the rice ball clip](card.jpg)

The [study flow audit](../../exercise-v1/STUDY-FLOW-AUDIT.md#line-by-line) records a
“Unique Words Seen” counter below the level bar. Putting the count beside the bar was
our choice. The mini deck gives a correct answer somewhere to land. The count changes
only on a first encounter.

The welcome screen fits whole rows in the height available above the wordmark. Bang
has a softer edge. The blue, white and orange fill spans the progress earned so far,
even when Reduce Motion switches off the travelling light.

## Request

> So the dictionary preview should be totally different when I press on the words that are spoken. I think that is not showing the right details. I think it's too dense information. It should be more minimal, more cleaner, easier to digest. So, you know, the word we are learning that they are speaking or other words, I think that is important. On the feed, when I press like and there's like this pop-up, I think this can be better embedded into the experience. Maybe just like half-half is the questionnaire, right? Maybe that sort of like shrinks the video a bit and it's sort of, I don't know. I have no idea actually. The word scene, I think, can be improved. If the cards fly in there, maybe there's the deck, mini deck of the cards there on top. I don't know. I don't know, like, was this information written in the flow guide that we need to show word scene, or this is our invention? [Image: 8983.png; ref=image_3f11f1a4-7673-4d8a-ae55-1c341f5f9560] Whole bar filling should be like this gradient vibe, not, not, you know, like a little bit. [Image: 12486.png; ref=image_83487235-d9de-49b9-87ff-ed3a3d12ce6f] Find this a bit better because right now it's a bit too much, you know, and it's not that great. [Image: 24747.png; ref=image_4ecee9d9-4cc0-48a1-b979-24002a0ceb70] Live is also generally cut off below that. Make sure it's fixed.

## Before and after

Previous release left, first working preview right. Both use the same iPhone simulator.
These captures predate the final card landing and the higher contrast quiz subtitles.

![The form in the sentence](phrase.jpg)
![A word from the opening clip](word.jpg)
![The first question](quiz.jpg)
![The collection counter and first 10 EXP](feed.jpg)
![The last row of the welcome screen](hello.jpg)
![The level step](level.jpg)
![Building the first round](bar.jpg)

## B v2: The dictionary stays inside the clip

The old close left a blank white rectangle over the word. The card now carries the Japanese
back to the selected subtitle in 260 ms. The player holds that frame until the card lands.
Before above, after below. Each row shows the preview, the return and the subtitle.

![Closing the preview on 美味しい](collapse.jpg)

Full dictionary grows from the bottom edge of the preview to the top inset of the clip.
Back or a pull on its header returns to the preview. Done goes straight to the subtitle.
The four tabs use the same entries as Your words. Before left, after right.

![Full dictionary on the same paused clip](entry-in-clip.jpg)

The old downward drag exposed a black gap. Now the previous speaker comes back through
the glass. The round remembers where you left off. Even if you skipped a clip early,
going back to watch it earns nothing. Its scheduled second chance still counts.

![Halfway through the same downward drag, before left and after right](return-glass.jpg)

The dot leaves the top corner of the word and lands in the next empty slot. It catches
the strongest light halfway there. The split narrows as it lands so each dot stays
distinct from its neighbour. Before above, after below.

![The subtitle marker, the flying dot and the first earned dot](glass-dots.jpg)

### Requests

> Also, the closing animation back to the text button when you just open it, like the word card, should be smoother. Just like it opens smoothly, it should collapse smoothly. Because right now it collapses from white to dark and it's like this weird transition. It should be more smooth. And when you expand the dictionary, it shouldn't pull up from the bottom. It should sort of expand already the card that's open within the feed window. So I think it's a more nicely thought out experience there. So add like backwards animation of the shimmer when I then want to come back to the previous, let's say, reel or something. Because I think that that would be cool, cooler that way. Yeah, I think that would be pretty much better. So, you know, and that doesn't like say recount the word again into that ball or something. You can go back if you want to. But it doesn't add any word scene to it or something. It's just if you want to see the previous video again from the package, you know, I think that would be cool. And then it's like reverse the refractory shimmer animation on the cards.

> I would make this like flying dot the same sort of refracted shimmer like we do the others, and the ball next to the learning word with that same look as well. [Image: 18092.png; ref=image_2406642b-f773-4c99-9a3c-48fd5efce3de]

## The dot leaves a trail of light

The old trail showed bright dots where the short strokes overlapped. One tapered shape
now follows the dot's arc. The same shader splits the light on both, with a white centre
that fades towards the tail. The flight still takes 680 ms.

Before left, after right. Both captures show the first example of 美味しい just below
the scrubber. `python3 scripts/check-frost.py trail streak.png` checks the trail alone,
between the English subtitle and the dot.

![The two coloured strokes and the new trail](refracted-trail.png)

> These streaks as well, the same refractory light, so it matches the dots too.
