"""Check full-size iPhone 17 Pro stills: python3 scripts/check-clip-panels.py tools.png word.png

Use -reset -muted -topics food -jump clip -freezeAt 0.48 with -more and -dictionary
respectively. The front card spans x=10..392 and ends at y=680 points. The two
cards below it must not contribute to the inset. Requires Pillow.
"""

import sys

from PIL import Image


def outline(path, colour):
    image = Image.open(path).convert("RGB")
    if image.size != (1206, 2622):
        raise SystemExit("Use unscaled iPhone 17 Pro screenshots.")

    def panel(x, y):
        return all(abs(a - b) <= 2 for a, b in zip(image.getpixel((x, y)), colour))

    def edges(y):
        # Start inside the panel so a matching pixel in the video cannot count.
        def gap(side):
            edge = next((x for x in range(150, 28, -1) if not panel(side(x), 3 * y)), 28)
            return (edge + 1) / 3 - 10

        return gap(lambda x: x), gap(lambda x: image.width - 1 - x)

    bottom = next((y for y in range(3 * 653, 3 * 700) if not panel(615, y)), 3 * 700)
    gaps = (*edges(646), 680 - bottom / 3)
    print(f"{path} left, right, bottom: " + ", ".join(f"{v:.1f} pt" for v in gaps))
    if any(abs(v - 10) > 1 for v in gaps):
        raise SystemExit("Panel must sit 10 points inside the front card on all three sides.")
    # Four points above the base, the 18-point continuous corner has turned in by 7.3 points.
    if any(abs(v - 17.3) > 1 for v in edges(666)):
        raise SystemExit("The panel no longer follows the front card's bottom curve.")
    return [gap for y in (653, 659, 663, 666) for gap in edges(y)]


if __name__ == "__main__":
    if len(sys.argv) != 3:
        raise SystemExit(__doc__)
    tools = outline(sys.argv[1], (28, 28, 30))
    word = outline(sys.argv[2], (255, 255, 255))
    if max(abs(a - b) for a, b in zip(tools, word)) > 1.5:
        raise SystemExit("The tools and word preview trace different bottom corners.")
