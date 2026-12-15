"""Check full Deck iPhone stills. Requires Pillow.

python3 scripts/check-frost.py level-before.jpg level-after.jpg talk-dir exp-dir hello.jpg
Use -onboardingStep 2. Capture a full sway of -talk -talkBang idle as idle-*.jpg, then still-*.jpg
with -reduceMotion. Capture the first gain with -reset -topics food -jump clip -manual
at native scale as normal-*.jpg and reduced-*.jpg, the latter with -reduceMotion.
"""

import sys
from itertools import groupby
from pathlib import Path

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


def frames(folder, name):
    paths = sorted(folder.glob(f"{name}-*.jpg"), key=lambda p: int(p.stem.split("-")[-1]))
    if len(paths) < 3:
        raise SystemExit(f"Missing {name} sequence in {folder}")
    return paths


def gradient(line):
    blue, white, warm = (line[int(len(line) * position)] for position in (0.12, 0.5, 0.88))
    return blue[2] - blue[0] > 90 and min(white) > 220 and warm[0] - warm[2] > 90


def check_gain(folder):
    # Two words seen, with the mini deck: the bar runs from x=270 to x=764.
    for mode in ("normal", "reduced"):
        found = False
        for path in frames(folder, mode):
            with Image.open(path) as image:
                line = list(image.crop((270, 252, 764, 253)).getdata())
            if max(line[8]) < 200:
                continue
            ahead = line[70:]
            blue = [x for x, (r, _, b) in enumerate(ahead) if b - r > 60]
            warm = [x for x, (r, _, b) in enumerate(ahead) if r - b > 60]
            if mode == "reduced" and (blue or warm):
                raise SystemExit(f"EXP moved under Reduce Motion in {path}")
            if blue and warm and max(blue) < min(warm):
                found |= any(min(pixel) > 210 for pixel in ahead[max(blue):min(warm)])
        if mode == "normal" and not found:
            raise SystemExit("No blue, white and orange reflection ahead of the EXP fill")
        filled = round(len(line) / 10)
        if not gradient(line[:filled]) or abs(sum(max(p) > 180 for p in line) - filled) > 2:
            raise SystemExit(f"EXP did not settle at 10% in {mode}")


def reflection(frame):
    # The permanent rim is warm on the left. The moving streak has the opposite order.
    pixels = frame.load()
    hits = 0
    for y in range(205, 417):
        for x in range(170, 300):
            if min(pixels[x, y]) < 200:
                continue
            left, right = pixels[x - 9, y], pixels[x + 9, y]
            if left[2] - left[0] > 68 and right[0] - right[2] > 60:
                hits += 1
    return hits > 20


def check(before, after, talk, exp, hello):
    old, new = rows(before), rows(after)
    if len(old) != 5 or len(new) != 5 or any(abs(a - b) > 2 for x, y in zip(old, new) for a, b in zip(x, y)):
        raise SystemExit(f"Level rows or Continue moved: {old} to {new}")
    if after.getpixel((350, 800))[0] > 16:
        raise SystemExit("Level choice still has a light background")

    # The onboarding track is shared with EXP. Step two ends near x=148.
    fill = list(after.crop((86, 105, 148, 106)).getdata())
    empty = after.crop((154, 104, 386, 112))
    if not gradient(fill) or max(ImageStat.Stat(empty).mean) > 65:
        raise SystemExit("The settled progress bar has the wrong fill")
    # The last row used to end on a hard cut at y=554, above the wordmark.
    if max(hello.crop((75, 544, 402, 554)).convert("L").getdata()) > 15:
        raise SystemExit("The bottom welcome pills reach the clipping edge")
    check_gain(exp)

    model = (145, 156, 335, 460)
    sequence = frames(talk, "idle")
    idle = screen(sequence[-1])
    if not any(reflection(screen(path)) for path in sequence):
        raise SystemExit("The reflection never crossed the face of the glass")
    reduced = frames(talk, "still")
    still, later = screen(reduced[-3]), screen(reduced[-1])
    for frame in (idle, still):
        pixels = frame.crop(model).getdata()
        if min(sum(r - b > 42 for r, _, b in pixels), sum(b - r > 42 for r, _, b in pixels)) < 400:
            raise SystemExit("Talk is missing a warm or cool glass edge")
    if reflection(still) or max(ImageStat.Stat(ImageChops.difference(still.crop(model), later.crop(model))).mean) > 1:
        raise SystemExit("The idle model moves with Reduce Motion enabled")
    print("Level geometry, EXP sweep and fill, Talk glass and Reduce Motion passed.")


if __name__ == "__main__":
    if len(sys.argv) != 6:
        raise SystemExit(__doc__)
    check(screen(sys.argv[1]), screen(sys.argv[2]), Path(sys.argv[3]), Path(sys.argv[4]), screen(sys.argv[5]))
