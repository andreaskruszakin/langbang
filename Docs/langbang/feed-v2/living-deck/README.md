# One word through the round

Iteration. Keep the lesson order, playback rules and scoring. Change how the feed carries
one word from the opening card through different speakers to the first question.

1. Behind the current clip, show stills from the next two clips in playback order. Pulling
   lifts each one a place. A cancelled pull returns both. Only the front clip can earn credit.
2. The opening card settles under the video. Its drawing, Japanese word and collected examples
   stay in place as speakers change. A new example lands once per qualifying clip.
3. On the first replay, hide the drawing and meaning. When the clip ends, the card opens to
   four choices. Reveal the drawing after the answer. Keep the same order under Reduce Motion.

> I would say this is really brilliant. Let's do those in the order you described, the 1, 2, and 3. I think this is really good to have this consistent experience.

## Check the handoff

Use `CoreLoopUITests/testFrostFollowsTheFingerAndClearsOnCancel` on the Deck iPhone.
Capture the food clip before and during the 68pt hold, then the first hands-free cut from
`testHandsFreeStartsOnAndMoreTurnsItOff`. With Pillow installed, run
`python3 scripts/check-swipe.py before.png held.png first-cut-*.png`. The check catches
blank preview edges, a moving hand, sharp captions under the frost and an empty frame
between speakers. It uses the framing of these two clips.

## Before and after

The previous build is on the left. Both sides use the same phone and clip.

![The next speaker under a 68pt pull](swipe.jpg)
![The opening word in the hand below the video](hand.jpg)
![The speaker at the end of the first replay](check.jpg)

In hands-free playback, the word and the earned dot stay put as the next speaker comes forward.

![First clip, frosted exit and next clip](automatic.jpg)

The illustration stays hidden through the replay and question. It returns after the answer.

![Face down, four meanings, then the word card](recall.jpg)
