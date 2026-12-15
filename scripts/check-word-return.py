"""Check the collapse of 美味しい on an iPhone 17 Pro. Requires Pillow.

Launch with -reset -muted -topics food -jump clip -manual -freezeAt 0.48.
Record tapping 美味しい and Done. Pass the frames from the open card through
the settled subtitle, in order: python3 scripts/check-word-return.py frame-*.png
"""

import sys

from PIL import Image, ImageStat


def check(paths):
    opened = moving = landed = False
    for path in paths:
        with Image.open(path) as source:
            frame = source.convert("L").resize((600, 1304))
        paper = frame.crop((55, 717, 545, 989))
        bright = sum(paper.histogram()[225:]) / (paper.width * paper.height)
        if bright > 0.8:
            opened = True
        if not opened:
            continue
        # The old transition left a solid white rectangle covering the Japanese.
        chip = ImageStat.Stat(frame.crop((179, 841, 311, 912)))
        if chip.mean[0] > 235 and chip.stddev[0] < 10:
            raise SystemExit(f"Blank subtitle during collapse: {path}")
        moving |= 0.2 < bright < 0.8
        landed |= moving and bright < 0.15 and chip.stddev[0] > 50
    if not landed:
        raise SystemExit("Expected the open preview, a partial collapse and a legible subtitle.")


if __name__ == "__main__":
    check(sys.argv[1:])
