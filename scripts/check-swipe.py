"""Check two simulator captures of testFrostFollowsTheFingerAndClearsOnCancel.

python3 scripts/check-swipe.py before.png held.png [first-cut-*.png]
Use the full Deck iPhone screen at rest and during the 68pt hold. Optional captures
cover the first hands-free cut between the two food speakers. Requires Pillow.
"""

import sys

from PIL import Image, ImageChops, ImageStat


def sharp_edges(image, top):
    # Across the chip, translation and progress line, count abrupt vertical changes.
    band = image.convert("L").crop((50, top, 480, top + 165))
    delta = ImageChops.difference(band.crop((0, 0, 430, 164)), band.crop((0, 1, 430, 165)))
    return sum(delta.histogram()[25:]) / (430 * 164)


def check(before, held):
    if before.size != held.size or abs(before.width / before.height - 529 / 1150) > 0.002:
        raise SystemExit("Use matching full-screen captures from the Deck iPhone simulator.")
    before, held = [im.convert("RGB").resize((529, 1150), Image.Resampling.LANCZOS) for im in (before, held)]
    row = (20, 84, 508, 132)
    change = ImageChops.difference(before.crop(row), held.crop(row))
    header = max(ImageStat.Stat(change).mean)
    # The gesture moves the captions 89 pixels at this scale.
    rest, swipe = sharp_edges(before, 719), sharp_edges(held, 630)
    print(f"Header change: {header:.2f}/255. Sharp edges: {rest:.2%} at rest, {swipe:.2%} held.")
    if rest < 0.03 or swipe > rest / 4:
        raise SystemExit("Expected a sharp caption at rest and frost across the held card.")
    if header > 1:
        raise SystemExit("The moving card changed the level row.")
    # The food fixture has two different speakers queued. Neither exposed edge
    # should be the flat grey placeholder that used to sit behind the player.
    bands = [before.crop((46, 899, 480, 903)), before.crop((54, 909, 475, 914)),
             held.crop((36, 818, 492, 888))]
    if any(ImageStat.Stat(band.convert("L")).stddev[0] < 3 for band in bands):
        raise SystemExit("Missing video behind the front card.")
    hand = (30, 935, 350, 1000)
    if max(ImageStat.Stat(ImageChops.difference(before.crop(hand), held.crop(hand))).mean) > 1:
        raise SystemExit("The word card moved with the speaker.")


if __name__ == "__main__":
    if len(sys.argv) < 3:
        raise SystemExit(__doc__)
    with Image.open(sys.argv[1]) as before, Image.open(sys.argv[2]) as held:
        check(before, held)
    for path in sys.argv[3:]:
        with Image.open(path) as frame:
            # The bottom of the cropped preview used to appear on an empty grey card.
            face = frame.convert("L").resize((529, 1150)).crop((48, 260, 480, 550))
            if ImageStat.Stat(face).stddev[0] < 8:
                raise SystemExit(f"Missing picture during the first cut: {path}")
