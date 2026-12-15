# What I missed in the LangBang assignment

15 December 2026. My notes after the second submission.

On 8 December I wrote down what to leave out of the design exercise. The full app was on
that list. The next evening I sent Jannik a full app.

I think the range of what I built and the taste in the details bought me a second chance.
I wouldn't plan another assignment around getting one.

**Next time, I'll spend the extra day on the part they're hiring me to figure out.**

## The role was bigger than the exercise

On our first call we talked about owning design across a whole product, down to how it
would look in a video. I showed Jannik a native iPhone app and tools I'd built. He'd
already seen how much ground I could cover.

The exercise he sent on 9 December gave me a narrower question. Someone opens LangBang
with about as much energy as it takes to scroll through Reels. What would make them stay
long enough to recognise a word the next time someone says it?

I had a head start. Before the brief arrived I'd already built a feed, saved words,
stickers and a voice call. Each extra screen was easy to justify on its own. I never
asked whether I'd rather have that screen or another afternoon to try three different
ways to watch a sentence.

Jannik had given me four days ideally, up to a week. I submitted the day I got the
brief. That's the decision I'd change first. I could have kept the speed and used the
remaining days to be much harder on the work.

## What Jannik wanted to see

On 14 December Jannik singled out the cards, the small animations and the haptics.
Seeing so much of the app working gave him a sense of my range. He also called the
feed "rock solid basic" and pointed straight at the awkward controls along the top.
He wanted to see what I'd do with my attention on the feed alone. He acknowledged
that he could have made that boundary clearer.

The useful distinction was where I had permission to invent. Lucas had worked out the
study sequence. Introduce one word, play its clip, follow with ten clips containing no
new words, then replay five clips as questions. Portrait and landscape both had to
work. The team wanted help with motivation. That left a lot of room inside one screen.

I could have asked this on the first call:

> If you only had a minute to judge my work, which interaction would you want to try
> twice? And which parts of the prototype have you already settled?

## The idea was in my first notes

On the first call I told Jannik about my Dutch. I often know the words and still have
to stop and think about where the verb goes. That evening I wrote down an idea for
LangBang: let a familiar word come back inside a different sentence.

The [first content audit](exercise-v1/STUDY-FLOW-AUDIT.md) found that 85 of 124
content words appeared in just one clip. At that point the app could play the ten
follow-ups in the right order without saying the new word again. I could have spent
a week polishing the card and still had that problem.

We fixed the early examples before the first submission. The second pass made the
return itself visible. In the beginner round, eleven clips use です. The next card
teaches 美味しい. Then a cook says 美味しいです. The little drawings arrive as he says
each part, and the two subtitles join. *It's delicious.*

<p>
  <img width="48%" src="0.2.0/comeback.gif" alt="The two cards meet above 美味しいです">
  <img width="22%" src="0.2.0/returning.jpg" alt="The cook returns in the quiz with the drawings hidden">
  <img width="22%" src="0.2.0/remembered.jpg" alt="The card for です returns after the answer">
</p>

My favourite decision is when the drawings disappear. In the quiz, the same cook says
the same line. If the familiar picture appears, I've given away the answer. It comes
back only after the learner picks a meaning. The same animation that helps you learn
can spoil the question a minute later. That's where taste mattered most to me.

## Where I'd spend the polish

- **On the thing someone does fifty times.** I took the right-hand stack of buttons
  down to [one menu beside the word](feed-v2/clip-controls/README.md). The speaker
  gets the space back. Like is still a double tap away.
- **On what the effect tells you.** The [dot](feed-v2/recall/README.md) carries light
  from a subtitle to the card when a clip counts. Watch the same clip ten times and
  you still earn one dot. Without that rule, the animation makes a false promise.
- **On getting back.** The [dictionary](feed-v2/spoken-words/README.md) expands out
  of the word you touched. Close it and you're back with the same speaker. You can
  even swipe back a clip without changing the score. I want that freedom when I'm
  trying to catch what someone just said.

Jannik used Instagram and TikTok to explain how little branding a familiar interface
needs. Orb gave us another way to think about the toolbar. The question I'd take
from those references is whether someone could recognise my feed with the logo covered.

## The demo timed out at three minutes

On 10 December Jannik had to ask for a better way to open the work. The browser demo
ran in a small frame and cut out after three minutes. By 12 December he and Lucas
could both run it through TestFlight. For the second submission, even the reset path
needed a check: it used to skip Welcome and language selection.

In the [finished walkthrough](0.2.0/README.md), the cook appears at **3:12**. That's
twelve seconds past the limit on the first demo. I'd open the review with that clip
and the question at **5:04**.
The full seven minutes can sit behind it for anyone who wants to try the rest.

## The next four-day assignment

1. **Before I start**, send back one sentence naming the interaction they'll judge,
   what I'll keep fixed and what I'm leaving out. Ask who will open it and on what device.
2. **Day one**, build the smallest working example with real content. For LangBang
   that means finding a clip for each word and a third where someone uses both.
3. **Day two**, try three versions of that interaction. Use the same
   speaker and words in each. Pick the one that makes the next move obvious.
4. **Day three**, put it in someone's hand and stay quiet. Watch where they hesitate,
   replay or lose their place. Spend the rest of the day there.
5. **Day four**, open the exact link on a fresh phone and on one with old progress.
   Lead with a minute of the strongest work. Keep the full build available. An extra
   feature earns time only if removing it makes the answer harder to see.

Jannik also asked how I'd know a design worked after launch. For this one I'd compare
the joined cards with plain subtitles, keeping the clips and quiz identical. I'd count
how many beginners recognise です in a different speaker's sentence the next day,
without the drawing. I'd report how many came back to take that check separately.
The recording shows the interaction. Whether it helps people remember is still open.

## What I used

The 7 December research and interview prep, saved Granola notes from the 8 December
intro and 14 December feedback calls, my first product notes, the 9 December exercise
package, the 10 and 12 December delivery notes and the visual references from the
second round. The [original plan](exercise-v1/PLAN.md), [comeback study](feed-v2/comeback/README.md)
and [two recordings](0.2.0/README.md#the-previous-version-beside-020) show how the work changed.
This is my read of the exercise. The notes end before a hiring decision.
