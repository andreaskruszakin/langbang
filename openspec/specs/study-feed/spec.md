# Study feed Specification

## Purpose

Let a learner watch Japanese clips, look up individual words and check what they remember without leaving the round.

## Requirements

### Requirement: Keep the study palette across the app
Onboarding, Watch, Your cards, dictionary sheets and clip controls SHALL use dark surfaces. Lookups inside a clip SHALL keep the white paper of the subtitle preview. The fourteen onboarding steps MUST keep their layout, wording and actions.

#### Scenario: Choose a level
- **WHEN** the learner selects a level
- **THEN** the selected row and Continue use dark ink on white and the controls stay in their original positions

#### Scenario: Open the welcome screen
- **WHEN** the available height cannot fit all seven rows at their usual spacing
- **THEN** only whole rows appear and a gap separates the last row from the wordmark

#### Scenario: Earn a sticker
- **WHEN** a sticker lands over the clip
- **THEN** the earned shape has a frosted rim that also appears on the shelf, while locked slots show a dashed outline

#### Scenario: A sticker lands
- **WHEN** the sticker hits the screen
- **THEN** pieces of Bang's strokes and dots scatter behind it with split colours, clear of the caption. Reduce Motion skips the burst.

### Requirement: Light the speaking character
Hello and Talk SHALL share Bang's frosted glass. A curved band of white light SHALL split into warm and cool streaks across the strokes and dots. Voice level SHALL brighten the reflection without changing mouth timing. The app icon SHALL keep the same silhouette and show the light at rest.

#### Scenario: Open Talk with Reduce Motion
- **WHEN** the idle character is on screen with Reduce Motion enabled
- **THEN** both coloured edges remain visible and the reflection stays still

### Requirement: Give a first-time learner a complete round
The app SHALL start "We just met" with です regardless of topic. Reset progress MUST clear the previous placement and let the learner choose again.

#### Scenario: Start with no Japanese
- **WHEN** a learner selects "We just met" and watches the full first round
- **THEN** one introduction and ten more clips use です, and five checks ask about meanings without testing names

#### Scenario: Start over
- **WHEN** the learner confirms Reset progress in Settings
- **THEN** the previous deck and progress are cleared and playback preferences stay. The welcome screen appears first. “Let’s bang” opens language selection, then Continue opens the level choices.

### Requirement: Follow a swipe with frosted glass
The video, subtitles, translation and scrubber SHALL frost together as the learner drags up. The card MUST stay below the level and words-seen row. Reduce Motion MUST skip the refraction and the travelling light on the EXP bar.

#### Scenario: Hold a clip partway through an upward swipe
- **WHEN** the learner holds the moving card below the throw threshold
- **THEN** the entire card refracts together, playback pauses and the header stays on the same black background as at rest

#### Scenario: Pull the card and let it return
- **WHEN** a learner pulls a clip up and releases it below the throw threshold
- **THEN** the frost recedes and the same clip rests in its original position

### Requirement: Revisit an earlier speaker
A downward swipe SHALL bring the previous clip in the same round back from above. The glass SHALL clear as it lands. A visit to an earlier clip MUST leave the learner's place, queue, dots, words seen and EXP unchanged. Reduce Motion MUST skip the glass and slide.

#### Scenario: Revisit a skipped clip
- **WHEN** a learner skips a clip, swipes back and watches it past 80 percent
- **THEN** the replay earns nothing and the scheduled second chance stays in its place

#### Scenario: Release a short pull
- **WHEN** the learner lets go below the threshold without a flick
- **THEN** the earlier clip recedes and the current clip keeps its playhead and pause state

#### Scenario: Start of the round
- **WHEN** the learner pulls down on the first clip
- **THEN** the deck stays on that clip

### Requirement: Carry one word through the deck
The feed SHALL preview the first frames of up to two upcoming clips in playback order. Only the active clip may play or count. The opening card SHALL settle into the hand below the clip and keep its illustration and word there across speaker changes.

#### Scenario: Move to the next speaker
- **WHEN** a swipe or hands-free playback advances the deck
- **THEN** the next video keeps its prepared display layer and crop, and the word stays in place with its collected examples

#### Scenario: Prepare a clip while watching
- **WHEN** a second clip waits behind the current one
- **THEN** it prepares its first frame while paused, earns no credit and accepts no gestures until it reaches the front

#### Scenario: Reach the last clip
- **WHEN** the next page is a check
- **THEN** no clip appears behind the last speaker

### Requirement: Keep the clip when changing tabs
The app SHALL keep the active clip when the learner switches between Watch, Talk and Settings, in that order. Every tab SHALL expose its selection and a rectangular tap area at least 44 points high. Only the white selection SHALL have a cutout on each short side.

#### Scenario: Switch tabs
- **WHEN** the learner selects Talk or Settings
- **THEN** the ticket and its cutouts follow the selection inside a fixed bar. Reduce Motion switches the selection without a slide or glint.

#### Scenario: Look up a word between clips
- **WHEN** a learner visits Talk and Settings without changing topics, then returns to Watch
- **THEN** the same clip is in front and the bar leaves the study and call controls clear

#### Scenario: Leave a paused clip
- **WHEN** a learner pauses the picture, opens the card collection and returns to Watch
- **THEN** the clip stays paused until the learner taps it again

#### Scenario: Show a word or a question
- **WHEN** a new word, a question or the round score takes the screen
- **THEN** the tab bar stays hidden until the watch feed returns

### Requirement: Count clips that the learner watched
The feed SHALL show the number of clips left beside the round's word. A clip MUST reach 80 percent before it earns EXP.

#### Scenario: Swipe away the opening clip too soon
- **WHEN** a learner skips the opening clip before it counts
- **THEN** the feed puts it back in the deck once, keeps the remaining count at ten and awards no EXP for that swipe

#### Scenario: Repeat one clip
- **WHEN** a clip containing the word plays ten times or the speaker repeats it
- **THEN** it contributes one example and 10 EXP in the round, even if it returns in the deck

#### Scenario: Earn an example
- **WHEN** a new example counts
- **THEN** the subtitle dot, flying dot and filled slot share the Like star's split light. The trail tapers from a white centre with warm and cool edges into the picture. Empty slots stay grey. Reduce Motion fills the slot without the flight or trail.

#### Scenario: Reach the checks with fewer than ten examples
- **WHEN** the deck ends with fewer than ten distinct clips containing the word
- **THEN** the checks still begin and use clips the learner watched

### Requirement: Explain the current round
The card under the clip SHALL show round details on tap, with the word, meaning, number of distinct examples, remaining clips, expected questions and a way to look up the word.

#### Scenario: Look up the round's word
- **WHEN** the learner opens the dictionary from round details
- **THEN** playback stays paused until both sheets close, and a deliberate pause survives dismissal

### Requirement: Keep cards in the learning loop
The word counter and Your progress SHALL both open Your cards over the paused feed. Both views SHALL use the same glass background and preserve the clip's playback state.

#### Scenario: Follow a word from a clip to its dictionary entry
- **WHEN** a learner opens the counter, filters cards, picks one and opens the dictionary
- **THEN** closing the dictionary returns to the filtered drawer, and closing that drawer returns to the same clip

#### Scenario: Find cards from the streak
- **WHEN** a learner opens the flame and selects Your cards
- **THEN** the grid opens in the same drawer and Back returns to progress

### Requirement: Separate exposure from recall
Words seen SHALL count distinct words encountered, excluding proper names. Words recalled SHALL count each word answered correctly at least once. Placement, seeing a word and marking it known MUST NOT earn recall credit.

#### Scenario: Start from zero
- **WHEN** a learner watches all eleven introductory clips without answering a check
- **THEN** the five distinct terms count as seen, none as recalled, and the eleven names count towards neither total

### Requirement: Show EXP in the level row
The level row SHALL show the full award in place. Its mini deck SHALL open Your cards. EXP and onboarding SHALL blend the sticker's warm and cool edges into a pale centre without stripes. A reflection SHALL cross only the completed part once per gain. Reduce Motion SHALL skip the sweep and preserve the colours.

#### Scenario: Finish a clip
- **WHEN** a clip earns 10 EXP
- **THEN** the level label briefly reads "+10 EXP" without covering the picture and the unearned track stays grey throughout the reflection

#### Scenario: Read the first gain after the reflection passes
- **WHEN** the first 10 EXP have landed
- **THEN** the first tenth has a pale centre between a warm edge and a cool edge, and the rest stays grey

#### Scenario: Move from onboarding to Watch
- **WHEN** a learner advances through onboarding, sees the plan being built and starts the feed on the same phone
- **THEN** all three tracks are three points thick. The onboarding header fills the space between Back and the flame with a 12-point gap at each end. The plan uses its original 198-point track.

### Requirement: Find progress from Watch
Watch SHALL show the current streak beside the word count. The flame and the level bar SHALL open the same progress sheet, with the streak, daily goal, EXP to the next level, learning totals and stickers.

#### Scenario: Read today's rounds
- **WHEN** the learner opens progress before finishing the daily goal
- **THEN** the week shows the goal and any completed rounds in words. Only the level has a bar.

#### Scenario: Exceed the daily goal
- **WHEN** a learner with a one-round goal finishes two rounds and has 560 EXP
- **THEN** the week shows "2 rounds today" and a check beside "Goal met". The level still reads "40 EXP to level 3" and the bar shows 260 of 300 EXP.

#### Scenario: Check the streak and return
- **WHEN** a learner taps the flame, opens the calendar and dismisses both sheets
- **THEN** the clip pauses under the refracted glass and returns at the same position with its previous playback state and no extra credit

#### Scenario: Open progress with Reduce Motion
- **WHEN** a learner opens progress with Reduce Motion enabled
- **THEN** the sheet keeps its stationary highlight and the paused clip stays clear

### Requirement: Read while watching
The feed SHALL highlight words in time with speech, skip punctuation and keep the sentence translation above the playback control in full subtitle mode.

#### Scenario: The speaker reaches the new word
- **WHEN** the new word's subtitle turns white during playback
- **THEN** its dot stays in the same corner with a dark centre and split colour edges. Its centre returns to white on the dark subtitle. The dot MUST NOT hint at an answer during a check.

#### Scenario: A pause in a sentence
- **WHEN** the speaker pauses after 唐揚げ in the fried chicken clip
- **THEN** the comma stays dark and これ gets its own turn in the next line

#### Scenario: Read a long sentence in a wide clip
- **WHEN** the sentence wraps below the video
- **THEN** the video makes room for the Japanese, readings, word meanings and full English sentence

### Requirement: Preview what the speaker said
A subtitle tap SHALL pause the clip and expand the tapped word into a card over the picture. The speaker MUST stay in place. The card SHALL show the spoken form, pronunciation and meaning, with controls for audio and the full dictionary. Reduce Motion MUST skip the expansion.

#### Scenario: Look up a changed form
- **WHEN** the learner taps 美味しそうな in the rice ball clip
- **THEN** the preview shows 美味しそうな and “tasty-looking”, and Full dictionary opens 美味しい

#### Scenario: Move through a line
- **WHEN** the learner swipes sideways on the card or taps an arrow
- **THEN** the card moves to the adjacent word in the same line, skipping punctuation and stopping at either end while the deck stays still

#### Scenario: Dismiss a lookup
- **WHEN** the learner swipes the card down, taps Done or taps the picture
- **THEN** the card shrinks into the selected subtitle before playback resumes, and a deliberate pause survives

#### Scenario: Expand the entry
- **WHEN** the learner taps Full dictionary
- **THEN** the same card expands upward inside the clip with its bottom edge fixed and all four dictionary tabs available

#### Scenario: Step back from the entry
- **WHEN** the learner taps Back or pulls down on the entry header
- **THEN** the same spoken word returns in the small card and the clip stays paused

### Requirement: Reach playback controls from one menu
The dots below a clip SHALL pause it and show Hands-free, Replay, Slower, Subtitles, Like, Share and Report once each. Topics SHALL stay in Settings. Dismissing the menu MUST respect a deliberate pause.

#### Scenario: Tap either end of the dots button
- **WHEN** the learner taps either end of the single 100 by 62 point button beside the word card
- **THEN** the same menu opens. The word card keeps its width and the clip's Like state stays unchanged.

#### Scenario: Change speed or subtitles
- **WHEN** the learner chooses a speed or subtitle mode
- **THEN** the panel closes on the same clip at the same playhead position. Replay alone starts the clip again.

#### Scenario: Report a clip
- **WHEN** the learner chooses Report
- **THEN** the reasons replace the controls in place. Back returns to the controls and a submitted report stays on the phone.

### Requirement: Fit panels inside the front card
The clip menu, Report and the subtitle preview SHALL share a 10-point inset from the front card's sides and bottom. Their bottom corners SHALL share the centres of the card's bottom corners.

#### Scenario: Switch from the menu to a word
- **WHEN** the learner closes the clip menu and taps a subtitle
- **THEN** the word preview follows the same bottom edge and corners, regardless of how many cards remain behind the clip

### Requirement: Keep playback and Banger independent
The clip SHALL distinguish a tap to pause or resume from a double tap to mark a Banger. A new like through either the menu or the picture SHALL show the refracted star once. Reduce Motion MUST hold it still and fade it.

#### Scenario: Like a playing clip twice
- **WHEN** a learner double taps a playing clip twice
- **THEN** it keeps playing and stays marked as a Banger without a second pop or a notice over the clip

#### Scenario: Undo a like
- **WHEN** the learner opens the dots and taps Liked
- **THEN** the menu closes without another star, playback returns to its previous state and the next visit shows Like

### Requirement: Bring back a word in a new sentence
After the introductory round, the planner SHALL alternate examples of the new word with review, aiming for five of each in the ten follow-ups. It SHALL prefer unwatched clips with no unknown words, favouring missed cards and cards heard less recently. When one group runs short the other MAY fill the remaining places.

#### Scenario: Hear two words together
- **WHEN** the learner has met です, then meets 美味しい and hears 美味しいです
- **THEN** each drawing appears as its word is spoken and the two words join above “It's delicious.” Both words remain individually tappable. The moment adds no extra EXP, examples or pauses.

#### Scenario: Recognise the earlier word
- **WHEN** the learner reaches the checks after watching the paired clip
- **THEN** the new word comes first and an earlier card may return even after a correct answer last round. The clip MUST hide the drawings, glosses and translation until the learner answers. A correct answer acknowledges the return, and a miss stays marked for review.

### Requirement: Ask about a clip after it plays
Each check SHALL play a familiar clip with its card face down before showing exactly four meanings, one correct. The subtitle SHALL omit English during the check. The card MUST hide its illustration until the learner answers.

#### Scenario: Listen before choosing
- **WHEN** the first playback finishes
- **THEN** the picture makes room for four answers below it, the tested word stays highlighted and the learner can replay the clip or choose a meaning

#### Scenario: Listen with Reduce Motion on
- **WHEN** the replay ends
- **THEN** the four choices appear without a card turn

#### Scenario: Give feedback
- **WHEN** a learner picks an answer
- **THEN** the correct choice shows a checkmark, a wrong pick shows a cross and the word card clears before the next clip

#### Scenario: Return a familiar word to the deck
- **WHEN** the learner answers correctly with motion enabled
- **THEN** the card returns to the mini deck beside the unique word count, the count stays unchanged and the learner earns 20 EXP

### Requirement: Give a missed word another turn
The next round SHALL test its new word first, then prioritise words missed last round that appeared in clips the learner watched.

#### Scenario: Recognise the word on the second try
- **WHEN** the learner misses 美味しい in round one and answers it correctly in round two
- **THEN** the card loses its "Needs a refresh" label and the learner earns 20 EXP for the correct answer

### Requirement: Reduce motion
The feed SHALL respect Reduce Motion during tab selection, card transitions and answer feedback.

#### Scenario: Navigate with reduced motion
- **WHEN** the learner chooses another tab with Reduce Motion on
- **THEN** the selected label and icon change contrast without a travelling highlight
