"""Draw the static navigation rail from scratch. Run with python -I.
The two bars share a center crop. Cosmetic frame pieces are independent.
"""
from pathlib import Path
from random import Random

from PIL import Image

OUT = Path(__file__).resolve().parents[3] / "assets/images/bamboo_rail.png"
W, H = 4096, 18
rail = Image.new("RGBA", (W, H))
rng = Random(137)
colors = dict(zip("0123456789abcd", (
    "102b26", "173f33", "235a3e", "367649", "539339", "7eb844",
    "a6d65a", "daf385", "f9ffbd", "4a301c", "985623", "d48a32",
    "f5be57", "fff1a0",
)))


def run(x, y, length, color):
    rail.paste("#" + colors[color], (x, y, x + length, y + 1))


def stamp(x, y, sprite, direction=1):
    for dy, row in enumerate(sprite):
        for dx, color in enumerate(row):
            if color != ".":
                run(x + direction * dx, y + dy, 1, color)


# One long stalk with uneven longitudinal highlights and shaded fibres.
for y, color in enumerate("013567665544332110"):
    run(0, y, W, color)
for y, color in [(3, "6"), (5, "8"), (7, "5"), (9, "6"), (11, "3"), (13, "2")]:
    x = rng.randrange(8)
    while x < W:
        size = rng.randrange(4, 25)
        run(x, y, size, color)
        x += size + rng.randrange(8, 40)

joint = (
    "000000000", "012343210", "027876420", "036765310",
    "125765210", "125654210", "124654210", "124543210",
    "124543210", "124543210", "123432210", "123432110",
    "123321110", "012321100", "012321100", "001211000",
    "000100000", "000000000",
)
leaf = (
    "...........00000", "........0006770.", ".....000676550..",
    "...0067765440...", "..0566654330....", ".0455433300.....",
    "033333000.......", "000000..........",
)
# Offset neighbouring nodes so the short phone crop never looks like tiles.
for side in [-1, 1]:
    x = W // 2 + side * 55
    index = 0
    while 0 < x < W:
        stamp(x - 4, 0, joint)
        if index % 3 == 0:
            stamp(x + 2 * side, 2, leaf, side)
            stamp(x + 2 * side, 9, leaf[::-1], side)
        index += 1
        x += side * rng.randrange(66, 102)

# A narrow woven binding anchors the screen midpoint above Menu.
for y in range(H):
    run(W // 2 - 10, y, 20, "9")
    for x in range(-8, 8):
        shade = "9bcdcba9"[(x + (y // 2 if x < 0 else -y // 2)) % 8]
        if y in (0, 17):
            shade = "9"
        elif y in (1, 14, 15, 16):
            shade = "a" if shade != "9" else "9"
        run(W // 2 + x, y, 1, shade)
rail.save(OUT, optimize=True)
