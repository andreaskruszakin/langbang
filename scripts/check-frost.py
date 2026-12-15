"""Check full Deck iPhone stills. Requires Pillow.

python3 scripts/check-frost.py level-before.jpg level-after.jpg talk-dir exp-dir hello.jpg
Use -onboardingStep 2. Capture a full sway of -talk -talkBang idle as idle-*.jpg, then still-*.jpg
with -reduceMotion. Capture the first gain with -reset -topics food -jump clip -manual
at native scale as normal-*.jpg and reduced-*.jpg, the latter with -reduceMotion.
Optionally pass a sixth folder of 12 fps frames for -jump clip -freezeAt 1.2 -manual
-sticker fiveInARow -count 5 as burst-*.jpg and with -reduceMotion as quiet-*.jpg.

python3 scripts/check-frost.py trail streak.png
On the first food clip, crop the streak between the English line and the dot
just as the dot crosses below the scrubber. Keep the dot itself out of the crop.

python3 scripts/check-frost.py progress level.png speaking.png quiet.png
Use original iPhone 17 Pro PNGs at -onboardingStep 2 and -reset -topics food
-jump clip -freezeAt 0.48 and 1.28. Use -reduceMotion for the settled fill.

python3 scripts/check-frost.py gain exp-dir
Check just the first EXP gain in normal-*.jpg and reduced-*.jpg as described above.

python3 scripts/check-frost.py panel progress.png
Use a native iPhone 17 Pro screenshot of Your progress with the daily goal met,
at level 2 with 40 EXP remaining. Both cards must be visible.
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
    warm, white, cool = (line[int(len(line) * position)] for position in (0.12, 0.5, 0.88))
    return 25 < warm[0] - warm[2] < 150 and min(white) > 205 and 25 < cool[2] - cool[0] < 150


def check_panel(path):
    with Image.open(path) as image:
        if image.size != (1206, 2622):
            raise SystemExit("Use a native iPhone 17 Pro PNG.")
        # A completed daily bar would give a second long, bright horizontal run.
        rows = list(image.convert("RGB").crop((123, 1270, 1083, 1660)).getdata())
    lines = [rows[i:i + 960] for i in range(0, len(rows), 960)]
    bands = [list(group) for bright, group in groupby(lines, lambda row: sum(max(p) > 170 for p in row) > 700)
             if bright]
    if len(bands) != 1:
        raise SystemExit(f"Expected only the level bar, found {len(bands)} bars")
    row = bands[0][len(bands[0]) // 2]
    # Level 2 starts at 300 and ends at 600. 560 EXP fills 260/300 of the track.
    fill = row[:832]
    if not gradient(fill) or abs(sum(max(p) > 170 for p in row) - len(fill)) > 3:
        raise SystemExit("Wrong level fill or edge colours")
    core = fill[8:-8]
    jump = max(abs(a - b) for left, right in zip(core, core[1:]) for a, b in zip(left, right))
    if jump > 5 or any(max(p) - min(p) > 150 for p in core):
        raise SystemExit(f"Hard stripe or saturated edge in the fill, largest RGB step {jump}")
    print(f"One level bar, 40 EXP remaining, largest RGB step {jump}.")


def check_gain(folder):
    # One day, two words seen. The right end stays clear of the mini deck.
    for mode in ("normal", "reduced"):
        highlights = []
        for path in frames(folder, mode):
            with Image.open(path) as image:
                line = list(image.crop((240, 252, 615, 253)).getdata())
            if max(line[8]) < 200:
                continue
            if any(max(p) > 130 for p in line[42:]):
                raise SystemExit(f"Reflection lit unearned EXP in {path}")
            if max(line[34]) > 180:
                highlights.append(min(line[33]))
        if not highlights or (max(highlights) - min(highlights) > 30) != (mode == "normal"):
            raise SystemExit(f"Unexpected reflection in {mode} mode")
        filled = round(len(line) / 10)
        if not gradient(line[:filled]) or abs(sum(max(p) > 180 for p in line) - filled) > 2:
            raise SystemExit(f"EXP did not settle at 10% in {mode}")


def crest(frame):
    # Track the white core itself. The narrow highlights around the bevel and
    # the glass dots are too small to count as a pass across the model.
    rows = [i // frame.width for i, pixel in enumerate(frame.getdata()) if min(pixel) > 229]
    return sum(rows) / len(rows) if len(rows) > 1200 else None


def check_burst(folder):
    # Sample only while the sticker is visible. An earlier animation left the shards
    # hidden behind it, then flashed them all together as the sticker disappeared.
    for name in ("burst", "quiet"):
        landed = lit = 0
        for path in frames(folder, name):
            with Image.open(path) as image:
                frame = image.convert("RGB").resize((402, 874))
            if sum(min(p) > 155 for p in frame.crop((149, 257, 254, 329)).getdata()) < 3000:
                continue
            sides = [p for x in (0, 308) for p in frame.crop((x, 170, x + 94, 430)).getdata()]
            if sum(map(max, sides)) / len(sides) >= 55:
                continue
            landed += 1
            bright = [p for p in sides if max(p) > 138]
            if name == "quiet" and len(bright) > 20:
                raise SystemExit("Fragments appeared with Reduce Motion")
            if (sum(min(p) > 168 for p in bright) > 100 and
                    min(sum(r - b > 53 for r, _, b in bright), sum(b - r > 53 for r, _, b in bright)) > 75):
                lit += 1
        if not landed or (name == "burst" and lit < 2):
            raise SystemExit(f"{name}: {lit} frames with split light over {landed} sticker frames")
        print(f"{name}: {lit} frames with split light over {landed} sticker frames")


def check_trail(path):
    with Image.open(path) as image:
        strip = image.convert("RGB")
    lit = 0
    for y in range(strip.height):
        row = [strip.getpixel((x, y)) for x in range(strip.width)]
        warm = next((x for x, (r, _, b) in enumerate(row) if r - b > 80), strip.width)
        cool = next((x for x in reversed(range(strip.width)) if row[x][2] - row[x][0] > 80), 0)
        if any(min(pixel) > 155 for pixel in row[warm + 1:cool]):
            lit += 1
    if lit < strip.height / 2:
        raise SystemExit(f"Only {lit}/{strip.height} rows have a white trail between warm and cool edges.")
    print(f"Split light in {lit}/{strip.height} trail rows.")


def check_progress(level, speaking, quiet):
    def rail(image, y):
        # The empty end has no halo. Exclude the buttons on either side.
        spans = groupby(range(200, 1050), key=lambda x: max(image.getpixel((x, y))) > 20)
        width = max((len(list(span)) for visible, span in spans if visible), default=0)
        height = sum(max(image.getpixel((540, row))) > 20 for row in range(y - 16, y + 17))
        return width, height

    level, speaking, quiet = (Image.open(path).convert("RGB") for path in (level, speaking, quiet))
    if any(im.size != (1206, 2622) for im in (level, speaking, quiet)):
        raise SystemExit("Use native iPhone 17 Pro PNGs.")
    onboarding, feed = rail(level, 270), rail(quiet, 252)
    if onboarding != (816, 9) or feed != (375, 9):
        raise SystemExit(f"Unexpected track sizes in pixels: onboarding {onboarding}, feed {feed}")
    if not gradient(list(level.crop((216, 270, 376, 271)).getdata())):
        raise SystemExit("Missing or oversaturated edge colour at step two")
    for image, lit in ((speaking, True), (quiet, False)):
        centre = image.getpixel((634, 1694))
        if (lit and max(centre) > 50) or (not lit and min(centre) < 205):
            raise SystemExit(f"Missing dot on the {'white' if lit else 'dark'} subtitle")
        edge = list(image.crop((622, 1682, 646, 1706)).getdata())
        if min(max(r - b for r, _, b in edge), max(b - r for r, _, b in edge)) < 100:
            raise SystemExit("The dot lost a refracted edge")
    print("Onboarding spans 272 points, Watch 125. Both are 3 points thick. Both dots have split edges.")


def check(before, after, talk, exp, hello):
    old, new = rows(before), rows(after)
    if len(old) != 5 or len(new) != 5 or any(abs(a - b) > 2 for x, y in zip(old, new) for a, b in zip(x, y)):
        raise SystemExit(f"Level rows or Continue moved: {old} to {new}")
    if after.getpixel((350, 800))[0] > 16:
        raise SystemExit("Level choice still has a light background")

    # The bar fills the space between Back and the flame.
    fill = list(after.crop((86, 107, 148, 108)).getdata())
    empty = after.crop((154, 106, 404, 109))
    if not gradient(fill) or max(ImageStat.Stat(empty).mean) > 65:
        raise SystemExit("The settled progress bar has the wrong fill")
    # The last row used to end on a hard cut at y=554, above the wordmark.
    if max(hello.crop((75, 544, 402, 554)).convert("L").getdata()) > 15:
        raise SystemExit("The bottom welcome pills reach the clipping edge")
    check_gain(exp)

    model = (145, 156, 335, 460)
    sequence = frames(talk, "idle")
    idle = screen(sequence[-1])
    positions = [y for path in sequence if (y := crest(screen(path).crop(model))) is not None]
    if not positions or max(positions) - min(positions) < 120:
        raise SystemExit("The bright crest never travelled between the two dots")
    reduced = frames(talk, "still")
    still, later = screen(reduced[-3]), screen(reduced[-1])
    for frame in (idle, still):
        pixels = frame.crop(model).getdata()
        if min(sum(r - b > 42 for r, _, b in pixels), sum(b - r > 42 for r, _, b in pixels)) < 400:
            raise SystemExit("Talk is missing a warm or cool glass edge")
    if crest(still.crop(model)) is None:
        raise SystemExit("Reduce Motion lost the stationary highlight")
    if max(ImageStat.Stat(ImageChops.difference(still.crop(model), later.crop(model))).mean) > 1:
        raise SystemExit("The idle model moves with Reduce Motion enabled")
    print("Level geometry, EXP sweep and fill, Talk glass and Reduce Motion passed.")


if __name__ == "__main__":
    if len(sys.argv) == 3 and sys.argv[1] == "panel":
        check_panel(sys.argv[2])
        sys.exit(0)
    if len(sys.argv) == 3 and sys.argv[1] == "gain":
        check_gain(Path(sys.argv[2]))
        print("The reflection moves only in normal mode. Both fills settle at 10%.")
        sys.exit(0)
    if len(sys.argv) == 5 and sys.argv[1] == "progress":
        check_progress(*sys.argv[2:])
        sys.exit(0)
    if len(sys.argv) == 3 and sys.argv[1] == "trail":
        check_trail(sys.argv[2])
        sys.exit(0)
    if len(sys.argv) not in (6, 7):
        raise SystemExit(__doc__)
    check(screen(sys.argv[1]), screen(sys.argv[2]), Path(sys.argv[3]), Path(sys.argv[4]), screen(sys.argv[5]))
    if len(sys.argv) == 7:
        check_burst(Path(sys.argv[6]))
