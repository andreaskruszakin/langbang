# Frost on the whole card

The previous swipe bent the picture but left the subtitles and progress line in focus.
The clip also slid behind the level and word count. Now the top of the deck cuts off the
moving card, and the same glass covers everything inside it.

Both sides show a 68pt pull on the same frame. Before on the left, after on the right.

![A held swipe before and after](swipe.jpg)

The app icon keeps the two Bangs from the original drawing. A pale centre separates the dots
from the red and blue trails when iOS shrinks the image.

![Original and frosted icon artwork](../../icon/frost-pair.jpg)
![Both builds on the same simulator Home Screen](../../icon/home-pair.jpg)

## Check the swipe

Run `CoreLoopUITests/testFrostFollowsTheFingerAndClearsOnCancel` on the Deck iPhone.
Take full-screen PNGs with `xcrun simctl io booted screenshot` before the drag and during
the 1.8 second hold. With Pillow installed, run `python3 scripts/check-swipe.py before.png held.png`.
It checks for sharp text left on the moving card and for video bleeding through the header.
The simulator test also checks the caption and both header buttons after cancellation.

## Requests

> You swipe, this sort of shader goes over all of the content of the card. [Image: 60846.png; ref=image_31a80508-ae31-4309-b797-a0bca7027080] How the level with word scene was above the main cards feed, so it didn't need like an overlay.

> Much in the same frost, the logo of LangBang on the App Store as well, so it seems updated as well.
