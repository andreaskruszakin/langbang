"""Check full Deck iPhone stills. Requires Pillow.

python3 scripts/check-frost.py level-before.jpg level-after.jpg idle.jpg still-1.jpg still-2.jpg
Use -onboardingStep 2, then -talk -talkBang idle. Capture the last pair with
-reduceMotion, after the launch mark has left.
"""

import sys
from itertools import groupby

from PIL import Image, ImageChops, ImageStat


def screen(path):
    with Image.open(path) as image:
        return image.convert("RGB").resize((478, 1040))


def rows(image):
    # The right side of each level row has no text. Include the disabled Continue button.
    grey = image.convert("L")
    ground = grey.getpixel((350, 800))
    bands = groupby(range(345, 1020), key=lambda y: abs(grey.getpixel((350, y)) - ground) > 6)
    return [(ys[0], ys[-1]) for filled, band in bands if filled and len(ys := list(band)) > 20]


def check(before, after, idle, still, later):
    old, new = rows(before), rows(after)
    if len(old) != 5 or len(new) != 5 or any(abs(a - b) > 2 for x, y in zip(old, new) for a, b in zip(x, y)):
        raise SystemExit(f"Level rows or Continue moved: {old} to {new}")
    if after.getpixel((350, 800))[0] > 16:
        raise SystemExit("Level choice still has a light background")

    # The onboarding track is shared with EXP. Step two ends near x=148.
    edge = after.crop((126, 104, 148, 112))
    empty = after.crop((154, 104, 386, 112))
    if not any(b - r > 24 for r, _, b in edge.getdata()) or max(ImageStat.Stat(empty).mean) > 65:
        raise SystemExit("Missing shimmer tip or light beyond the earned fill")

    model = (145, 156, 335, 460)
    for frame in (idle, still):
        pixels = frame.crop(model).getdata()
        if min(sum(r - b > 42 for r, _, b in pixels), sum(b - r > 42 for r, _, b in pixels)) < 400:
            raise SystemExit("Talk is missing a warm or cool glass edge")
    if max(ImageStat.Stat(ImageChops.difference(still.crop(model), later.crop(model))).mean) > 1:
        raise SystemExit("The idle model moves with Reduce Motion enabled")
    print("Level geometry, fill boundary, Talk glass and Reduce Motion passed.")


if __name__ == "__main__":
    if len(sys.argv) != 6:
        raise SystemExit(__doc__)
    check(*(screen(path) for path in sys.argv[1:]))
