"""Cuts the designer's sprite sheet ("Mondlicht" atlas) into the TGA textures
of the moonlight look (style "night").

The sheet is 1024 x 1024 px, an 8 x 8 grid of 128 px cells, one part per
cell (see the design briefing). White parts are tinted in the game.

Usage (from the repository root):
    python tools/import_designer_atlas.py <path to Totemruf-Mondlicht-Atlas.png>
Writes 32-bit TGA files (power-of-two sizes) to Totemruf/Media/.
"""
import os
import sys

from PIL import Image

OUT = os.path.join(os.path.dirname(__file__), "..", "Totemruf", "Media")
CELL = 128
# Cells 3 and 4 (icon rims) are drawn by generate_media.moon_parts() instead:
# scaled down, the designer's rims became thinner than one screen pixel.

# cell number (1-based) -> (texture name, output size, how to cut)
#   "fit":  crop to the visible part and fit it into a square of `size`
#   "wide": like "fit", but into a 2:1 box of `size` x `size`/2 (bar segment)
#   "cell": keep the whole cell (soft glows reach to the cell edge)
PARTS = {
    1: ("Frame-Night", 128, "fit"),
    2: ("Frame-NightPlain", 128, "fit"),
    5: ("TileGlow", 128, "cell"),
    6: ("RoundGlow", 128, "cell"),
    7: ("TileSelect", 64, "fit"),
    8: ("RoundSelect", 64, "fit"),
    10: ("PipEmpty", 32, "fit"),
    11: ("Pip", 32, "fit"),
    13: ("Segment", 64, "wide"),
    15: ("KeyBadge", 32, "fit"),
    16: ("ArrowUp", 32, "fit"),
    17: ("ArrowDown", 32, "fit"),
    19: ("CooldownRound", 64, "fit"),
}
ARC_CELL = 12        # one ring segment at the top; turned into Arc1..Arc5
ARC_SEGMENTS = 5


def cell(sheet, n):
    x, y = ((n - 1) % 8) * CELL, ((n - 1) // 8) * CELL
    return sheet.crop((x, y, x + CELL, y + CELL))


def fit(img, size, ratio=1):
    """Crops to the visible part, centers it in a box of ratio `ratio`
    (width : height) and scales it to `size` x `size` / ratio."""
    box = img.getchannel("A").getbbox()
    if not box:
        raise SystemExit("empty cell")
    part = img.crop(box)
    w = max(part.width, part.height * ratio)
    h = w / ratio
    frame = Image.new("RGBA", (int(w), int(h)), (0, 0, 0, 0))
    frame.paste(part, ((int(w) - part.width) // 2, (int(h) - part.height) // 2))
    return frame.resize((size, size // ratio), Image.LANCZOS)


def save(img, name):
    img.save(os.path.join(OUT, name + ".tga"))
    print(name, img.size)


def main(path):
    sheet = Image.open(path).convert("RGBA")
    if sheet.size != (8 * CELL, 8 * CELL):
        raise SystemExit("expected a 1024 x 1024 sheet, got %s" % (sheet.size,))
    for n, (name, size, how) in PARTS.items():
        img = cell(sheet, n)
        if how == "fit":
            img = fit(img, size)
        elif how == "wide":
            img = fit(img, size, 2)
        else:
            img = img.resize((size, size), Image.LANCZOS)
        save(img, name)
    # ring segments: the top segment turned clockwise by 72 degrees each,
    # around the cell center (the ring is centered in its cell)
    arc = cell(sheet, ARC_CELL)
    for i in range(ARC_SEGMENTS):
        save(arc.rotate(-i * 360 / ARC_SEGMENTS, resample=Image.BICUBIC), "Arc%d" % (i + 1))


if __name__ == "__main__":
    if len(sys.argv) != 2:
        raise SystemExit(__doc__)
    main(sys.argv[1])
