# The quiz stays with the clip

The learner has just heard a word. Keeping the last frame in sight gives them a face and a situation to remember it by. The picture draws back to make room for four meanings. Five short marks where the two meet count the questions. Replay sits beside the question.

The illustration would give away “tasty”, so the word card returns only after a choice. The old card stayed over the next speaker for two seconds. It now leaves before the next clip starts. The gold burst belongs to the round when a card reaches Legendary.

![The Bang mark, new word, clip, question and answer](round.jpg)

![The hands-free tip, a dot in flight and the highlight on これ](playback.jpg)

On the first clip the learner needs to know why the picture repeats. The old tip said "Each bang plays twice, then the next one comes. Turn it off under the dots, in More." There were two sets of dots on screen. "Each clip plays twice. Turn it off in More." fits beside EXP. The first two stills show live playback. The third freezes `real-12` at 1.95 seconds to check the highlight. Its timing is an estimate from the recording.

## What to look for

- One white button carries the main action. In Watch, Words and Talk that same shape moves behind the selected label. The cuts between tabs echo the join on the quiz. Each tab has a 44-point tap target, following [Apple's button guidance](https://developer.apple.com/design/human-interface-guidelines/buttons).
- The clip count used to sit between the video and the controls. Moving it under the Japanese word gives the picture 16 more points. The dots count hearings. The number counts clips left.
- Red and blue spread from the strokes of the mark. On a tab change the colour passes once. The spoken word changes instantly, because fading the text and its background through grey made both disappear for a moment. [Meet Liquid Glass](https://developer.apple.com/videos/play/wwdc2025/219/) informed the decision to keep the optical effects away from reading surfaces.
- The small Banger button is reachable without knowing the gesture. A double tap on the picture likes the clip, a single tap pauses it, and the button can undo the like.

## Against the two briefs

The opening clip waits for the illustrated card and its voice. Ten familiar clips follow. The first beginner round repeats 美味しい in all ten. Each of five checks plays first, then offers four meanings. The four dictionary tabs, progress, EXP and new word count stay available during study. The count sits at the end of the level row, an intentional departure from the line below it in the narrative.

The material still has limits. At the top placement, each of the seven possible opening words has only one clip where everything else is familiar. The clips come from Wikimedia Commons. Bangers and reports stay local, so they cannot change another learner's feed. The dictionary lacks pitch for 88 words, and 28 lines use the system voice.

## Synthetic learners

These are scripted paths through the app and the round engine. They check what happens after a gesture or an answer. They cannot tell us whether someone would discover the gesture.

- Hands-free: watch the opening clip and ten more, miss the first check, answer four correctly and let the next word arrive. `CoreLoopUITests.testAWholeRound` checks the feedback and exact score.
- In a hurry: throw the first clip away before it counts. The deck still has ten clips left. Pull down to get the first one back. `testAnEarlySwipePutsTheClipBackWithoutGivingCredit` checks both gestures.
- Looking something up: pause, visit Words and come back. `testPauseSurvivesAVisitToWords` caught a bug where the clip restarted on return.
- Learning from a miss: get 美味しい wrong in round one. In round two, answer it correctly after the new word. `StudyRoundTests.testMissedWordComesBackAfterTheNextNewWord` checks the review flag and EXP.

## Watch, Words and Talk

![The three active states of the tab bar](navigation.jpg)

![Moving the count into the hand, before and after](hand-pair.jpg)

## Simulator comparison

Earlier Swift build on the left, revised build on the right.

![The clip and navigation](feed-pair.jpg)

![The five questions](quiz-pair.jpg)

![The new word and its main button](card-pair.jpg)

![The translation above the scrubber](landscape-pair.jpg)

![The score and next word](end-pair.jpg)

![The paper collection](words-pair.jpg)

![The call button above Talk](talk-pair.jpg)
