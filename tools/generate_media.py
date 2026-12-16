"""Generates the self-made textures of the "Runenkreis" theme.

Usage (from the repository root):  python tools/generate_media.py
Writes 32-bit uncompressed TGA files (power-of-two sizes) to Totemruf/Media/.
Ring geometry must match Client/Ring.lua: frame 256 units, inner radius 40,
outer radius 120 -> on the 512 px ring texture: inner 80 px, outer 240 px.
"""
import math
import os
import random

from PIL import Image, ImageChops, ImageDraw, ImageFilter

import element_icons

OUT = os.path.join(os.path.dirname(__file__), "..", "Totemruf", "Media")
SS = 4  # supersampling factor

BRONZE_LIGHT = (222, 178, 104)
BRONZE = (160, 112, 52)
BRONZE_DARK = (82, 54, 24)
STONE = (46, 41, 34)
STONE_DARK = (24, 21, 18)
GOLD = (255, 205, 90)


def save(img, name):
    os.makedirs(OUT, exist_ok=True)
    img.save(os.path.join(OUT, name + ".tga"))


def canvas(size):
    return Image.new("RGBA", (size * SS, size * SS), (0, 0, 0, 0))


def finish(img, size):
    return img.resize((size, size), Image.LANCZOS)


def circle(draw, *args, **kw):
    """circle(draw, c, r) around (c, c) or circle(draw, x, y, r)."""
    x, y, r = (args[0], args[0], args[1]) if len(args) == 2 else args
    draw.ellipse((x - r, y - r, x + r, y + r), **kw)


def annulus_mask(size, c, r_in, r_out):
    m = Image.new("L", (size, size), 0)
    d = ImageDraw.Draw(m)
    circle(d, c, r_out, fill=255)
    circle(d, c, r_in, fill=0)
    return m


def radial_gradient(size, c, r0, r1, col0, col1):
    img = Image.new("RGBA", (size, size))
    px = img.load()
    for y in range(size):
        for x in range(size):
            t = (math.hypot(x - c, y - c) - r0) / max(1, r1 - r0)
            t = min(1, max(0, t))
            px[x, y] = tuple(int(col0[i] + (col1[i] - col0[i]) * t) for i in range(3)) + (255,)
    return img


def vertical_gradient(w, h, top, bottom):
    img = Image.new("RGBA", (w, h))
    d = ImageDraw.Draw(img)
    for y in range(h):
        t = y / max(1, h - 1)
        d.line([(0, y), (w, y)], fill=tuple(int(top[i] + (bottom[i] - top[i]) * t) for i in range(3)) + (255,))
    return img


def noise(size, amount, seed):
    rnd = random.Random(seed)
    n = Image.new("L", (size // 4, size // 4))
    n.putdata([128 + rnd.randint(-amount, amount) for _ in range(n.width * n.height)])
    return n.resize((size, size), Image.BILINEAR).filter(ImageFilter.GaussianBlur(2))


def apply_noise(img, n):
    r, g, b, a = img.split()
    shade = n.point(lambda v: v - 128)
    out = []
    for ch in (r, g, b):
        out.append(ImageChops.add(ch, shade.point(lambda v: v if v < 128 else 0)))
    return Image.merge("RGBA", (*out, a))


def ring():
    size = 512 * SS
    c = size / 2
    s = SS
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))

    stone = radial_gradient(size // 8, size / 16, 80 * s / 8, 240 * s / 8, (60, 54, 45), STONE_DARK).resize((size, size), Image.BILINEAR)
    stone = apply_noise(stone, noise(size, 18, 1))
    img.paste(stone, (0, 0), annulus_mask(size, c, 80 * s, 240 * s))

    bronze_outer = radial_gradient(size // 8, size / 16, 236 * s / 8, 254 * s / 8, BRONZE_LIGHT, BRONZE_DARK).resize((size, size), Image.BILINEAR)
    img.paste(bronze_outer, (0, 0), annulus_mask(size, c, 238 * s, 252 * s))
    d = ImageDraw.Draw(img)
    circle(d, c, 252 * s, outline=BRONZE_DARK + (255,), width=3 * s)
    circle(d, c, 238 * s, outline=BRONZE_DARK + (255,), width=2 * s)
    circle(d, c, 245 * s, outline=BRONZE_LIGHT + (160,), width=1 * s)

    # inner disc and bronze band
    center = radial_gradient(size // 8, size / 16, 0, 72 * s / 8, (52, 46, 38), (28, 24, 20)).resize((size, size), Image.BILINEAR)
    center = apply_noise(center, noise(size, 12, 2))
    m = Image.new("L", (size, size), 0)
    circle(ImageDraw.Draw(m), c, 72 * s, fill=255)
    img.paste(center, (0, 0), m)
    bronze_inner = radial_gradient(size // 8, size / 16, 70 * s / 8, 84 * s / 8, BRONZE_DARK, BRONZE_LIGHT).resize((size, size), Image.BILINEAR)
    img.paste(bronze_inner, (0, 0), annulus_mask(size, c, 72 * s, 82 * s))
    d = ImageDraw.Draw(img)
    circle(d, c, 82 * s, outline=BRONZE_DARK + (255,), width=2 * s)
    circle(d, c, 72 * s, outline=BRONZE_DARK + (255,), width=2 * s)

    # (the cardinal diamonds were replaced by the element gems, see gems())
    for angle in ():
        a = math.radians(angle)
        x, y = c + math.sin(a) * 247 * s, c - math.cos(a) * 247 * s
        r = 13 * s
        pts = [(x, y - r), (x + r * 0.75, y), (x, y + r), (x - r * 0.75, y)]
        rot = [(x + (px - x) * math.cos(a) - (py - y) * math.sin(a), y + (px - x) * math.sin(a) + (py - y) * math.cos(a)) for px, py in pts]
        d.polygon(rot, fill=BRONZE_LIGHT + (255,), outline=BRONZE_DARK + (255,), width=2 * s)
        circle(d, x, y, 3 * s, fill=GOLD + (255,))
    save(finish(img, 512), "Ring")


DARK = (14, 14, 14)
DARK_LINE = (62, 62, 62)


def ring_dark(plain=False):
    """Flat dark style: near-black disc with thin grey rims; plain=True
    draws the rims dark as well (option "no border")."""
    size = 512 * SS
    c = size / 2
    s = SS
    line = (0, 0, 0) if plain else DARK_LINE
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    circle(d, c, 252 * s, fill=DARK + (232,))
    circle(d, c, 252 * s, outline=(0, 0, 0, 255), width=3 * s)
    circle(d, c, 248 * s, outline=line + (255,), width=1 * s)
    circle(d, c, 82 * s, outline=(0, 0, 0, 255), width=3 * s)
    circle(d, c, 79 * s, outline=line + (255,), width=1 * s)
    save(finish(img, 512), "Ring-DarkPlain" if plain else "Ring-Dark")


def icon_ring_dark(plain=False):
    """Flat dark style: thin light grey ring around round icons (like the
    rim of the ring); plain=True: a dark ring that only hides the icon edge."""
    size = 128 * SS
    c = size / 2
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    band = (10, 10, 10) if plain else (120, 120, 120)
    img.paste(Image.new("RGBA", (size, size), band + (255,)), (0, 0), annulus_mask(size, c, 55 * SS, 60 * SS))
    d = ImageDraw.Draw(img)
    circle(d, c, 61 * SS, outline=(0, 0, 0, 255), width=2 * SS)
    circle(d, c, 54 * SS, outline=(0, 0, 0, 200), width=1 * SS)
    save(finish(img, 128), "IconRing-DarkPlain" if plain else "IconRing-Dark")


def plate_dark():
    """Flat dark style: name plate without bronze and diamonds."""
    w, h = 256 * SS, 64 * SS
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    inset = 14 * SS
    d.rectangle((inset, 10 * SS, w - inset, h - 10 * SS), fill=DARK + (235,), outline=(0, 0, 0, 255), width=2 * SS)
    d.rectangle((inset + 2 * SS, 12 * SS, w - inset - 2 * SS, h - 12 * SS), outline=DARK_LINE + (255,), width=1 * SS)
    save(img.resize((256, 64), Image.LANCZOS), "Plate-Dark")


def wedge(n):
    size = 256 * SS
    c = size / 2
    r_in, r_out = 41 * SS, 119 * SS
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    mask = Image.new("L", (size, size), 0)
    d = ImageDraw.Draw(mask)
    half = 180 / n
    if n == 1:
        circle(d, c, r_out, fill=255)
    else:
        # PIL angles: 0 = right, clockwise. Our 0 = up -> -90.
        d.pieslice((c - r_out, c - r_out, c + r_out, c + r_out), -90 - half, -90 + half, fill=255)
    circle(d, c, r_in, fill=0)
    glow = radial_gradient(size // 4, size / 8, r_in / 4, r_out / 4, (190, 130, 30), (255, 225, 130)).resize((size, size), Image.BILINEAR)
    alpha = mask.point(lambda v: int(v * 0.82))
    img.paste(glow, (0, 0), alpha)
    edge = mask.filter(ImageFilter.FIND_EDGES).filter(ImageFilter.MaxFilter(9))
    edge = ImageChops.multiply(edge, mask.filter(ImageFilter.MaxFilter(13)))
    img.paste(Image.new("RGBA", (size, size), (255, 225, 140, 255)), (0, 0), edge.filter(ImageFilter.GaussianBlur(3)))
    save(finish(img, 256), "Wedge%d" % n)


def gradient_shape(size, mask, top, bottom):
    grad = vertical_gradient(size, size, top, bottom)
    out = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    out.paste(grad, (0, 0), mask)
    return out


def with_outline(shape_mask, fill_img, outline, width):
    size = shape_mask.width
    out = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    out.paste(Image.new("RGBA", (size, size), outline + (255,)), (0, 0), shape_mask.filter(ImageFilter.MaxFilter(width * 2 + 1)))
    out.alpha_composite(fill_img)
    shadow = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    shadow.paste(Image.new("RGBA", (size, size), (0, 0, 0, 150)), (0, 0), shape_mask.filter(ImageFilter.MaxFilter(width * 4 + 1)).filter(ImageFilter.GaussianBlur(width * 2)))
    shadow.alpha_composite(out)
    return shadow


def element_pictures():
    """Symbols and painted icons of the elements, drawn in element_icons.py."""
    for key in element_icons.DRAW:
        save(element_icons.symbol(key), "Symbol-" + key)
        save(element_icons.icon(key), "Element-" + key)


def lock():
    size = 64 * SS
    s = size / 64
    m = Image.new("L", (size, size), 0)
    d = ImageDraw.Draw(m)
    d.arc((18 * s, 6 * s, 46 * s, 38 * s), 180, 360, fill=255, width=int(6 * s))
    d.line([(21 * s, 22 * s), (21 * s, 30 * s)], fill=255, width=int(6 * s))
    d.line([(43 * s, 22 * s), (43 * s, 30 * s)], fill=255, width=int(6 * s))
    d.rounded_rectangle((12 * s, 28 * s, 52 * s, 58 * s), radius=5 * s, fill=255)
    img = gradient_shape(size, m, (235, 225, 200), (130, 120, 100))
    dd = ImageDraw.Draw(img)
    circle(dd, 32 * s, 40 * s, 4 * s, fill=(40, 34, 28, 255))
    dd.line([(32 * s, 42 * s), (32 * s, 50 * s)], fill=(40, 34, 28, 255), width=int(3 * s))
    save(finish(with_outline(m, img, (30, 26, 20), int(2 * s)), 64), "Lock")


def icon_ring():
    size = 128 * SS
    c = size / 2
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    band = radial_gradient(size // 4, size / 8, 50 * SS / 4, 62 * SS / 4, BRONZE_LIGHT, BRONZE_DARK).resize((size, size), Image.BILINEAR)
    img.paste(band, (0, 0), annulus_mask(size, c, 52 * SS, 62 * SS))
    d = ImageDraw.Draw(img)
    circle(d, c, 62 * SS, outline=BRONZE_DARK + (255,), width=2 * SS)
    circle(d, c, 52 * SS, outline=BRONZE_DARK + (255,), width=2 * SS)
    save(finish(img, 128), "IconRing")


def plate():
    w, h = 256 * SS, 64 * SS
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    inset = 14 * SS
    d.rounded_rectangle((inset, 8 * SS, w - inset, h - 8 * SS), radius=8 * SS, fill=(30, 26, 22, 235), outline=BRONZE + (255,), width=3 * SS)
    d.rounded_rectangle((inset + 5 * SS, 13 * SS, w - inset - 5 * SS, h - 13 * SS), radius=5 * SS, outline=BRONZE_DARK + (255,), width=1 * SS)
    for x in (inset, w - inset):
        r = 10 * SS
        y = h / 2
        d.polygon([(x, y - r), (x + r * 0.8, y), (x, y + r), (x - r * 0.8, y)], fill=BRONZE_LIGHT + (255,), outline=BRONZE_DARK + (255,), width=2 * SS)
    save(img.resize((256, 64), Image.LANCZOS), "Plate")



ELEMENT_GLOW = {
    "earth": (255, 200, 80),
    "water": (90, 180, 255),
    "air": (90, 240, 230),
    "fire": (255, 130, 40),
}


def load(name):
    return Image.open(os.path.join(OUT, name + ".tga")).convert("RGBA")


def add_glow(img, color, radius, strength=1.0):
    alpha = img.split()[3].filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.GaussianBlur(radius))
    alpha = alpha.point(lambda v: min(255, int(v * strength)))
    glow = Image.new("RGBA", img.size, color + (0,))
    glow.putalpha(alpha)
    glow.alpha_composite(img)
    return glow


def mouse_icon():
    size = 64 * SS
    s = SS
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    col = BRONZE_LIGHT + (255,)
    d.rounded_rectangle((20 * s, 18 * s, 44 * s, 58 * s), radius=12 * s, outline=col, width=3 * s)
    d.line([(32 * s, 18 * s), (32 * s, 32 * s)], fill=col, width=2 * s)
    d.line([(20 * s, 32 * s), (44 * s, 32 * s)], fill=col, width=2 * s)
    d.rounded_rectangle((29 * s, 22 * s, 35 * s, 29 * s), radius=2 * s, fill=GOLD + (255,))
    for x0, x1 in ((24, 21), (32, 32), (40, 43)):
        d.line([(x0 * s, 13 * s), (x1 * s, 6 * s)], fill=GOLD + (255,), width=3 * s)
    save(add_glow(finish(img, 64), (255, 200, 80), 2, 0.8), "Mouse")


def rune_engraving():
    size = 64 * SS
    s = SS
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    tri = [(32 * s, 8 * s), (56 * s, 52 * s), (8 * s, 52 * s)]
    inner = [(32 * s, 24 * s), (44 * s, 46 * s), (20 * s, 46 * s)]
    shift = 2 * s
    d.polygon([(x + shift, y + shift) for x, y in tri], outline=(120, 105, 85, 150), width=3 * s)
    d.polygon(tri, outline=(12, 10, 8, 220), width=3 * s)
    d.polygon(inner, outline=(12, 10, 8, 200), width=2 * s)
    d.line([(32 * s, 24 * s), (32 * s, 52 * s)], fill=(12, 10, 8, 200), width=2 * s)
    save(finish(img, 64), "Rune")


def panel():
    """Settings window background, 512x512 (two-column window, ~600x480 in game)."""
    w, h = 512 * SS, 512 * SS
    s = SS
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    stone = Image.new("RGBA", (w, h), (30, 27, 23, 245))
    stone = apply_noise(stone, noise(w, 10, 5).resize((w, h)))
    m = Image.new("L", (w, h), 0)
    ImageDraw.Draw(m).rounded_rectangle((4 * s, 4 * s, w - 4 * s, h - 4 * s), radius=10 * s, fill=245)
    img.paste(stone, (0, 0), m)
    d = ImageDraw.Draw(img)
    d.rounded_rectangle((4 * s, 4 * s, w - 4 * s, h - 4 * s), radius=10 * s, outline=BRONZE + (255,), width=4 * s)
    d.rounded_rectangle((10 * s, 10 * s, w - 10 * s, h - 10 * s), radius=7 * s, outline=BRONZE_DARK + (255,), width=1 * s)
    for x, y in ((8, 8), (w / s - 8, 8), (8, h / s - 8), (w / s - 8, h / s - 8)):
        r = 9 * s
        d.polygon([(x * s, y * s - r), (x * s + r, y * s), (x * s, y * s + r), (x * s - r, y * s)], fill=BRONZE_LIGHT + (255,), outline=BRONZE_DARK + (255,), width=2 * s)
    save(img.resize((512, 512), Image.LANCZOS), "Panel")


def section_header():
    w, h = 256 * SS, 32 * SS
    s = SS
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rectangle((14 * s, 4 * s, w - 4 * s, h - 6 * s), fill=(44, 38, 31, 230))
    d.line([(14 * s, h - 6 * s), (w - 4 * s, h - 6 * s)], fill=BRONZE + (255,), width=2 * s)
    d.line([(14 * s, 4 * s), (w - 4 * s, 4 * s)], fill=BRONZE_DARK + (255,), width=1 * s)
    r = 9 * s
    d.polygon([(10 * s, h / 2 - r), (10 * s + r, h / 2), (10 * s, h / 2 + r), (10 * s - r, h / 2)], fill=BRONZE_LIGHT + (255,), outline=BRONZE_DARK + (255,), width=2 * s)
    save(img.resize((256, 32), Image.LANCZOS), "Header")


def card(selected):
    size = 128 * SS
    s = SS
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle((6 * s, 6 * s, size - 6 * s, size - 6 * s), radius=6 * s, fill=(26, 23, 20, 235), outline=(BRONZE if not selected else GOLD) + (255,), width=(2 if not selected else 3) * s)
    img = finish(img, 128)
    if selected:
        img = add_glow(img, (255, 190, 60), 4, 1.0)
    save(img, "CardSelected" if selected else "Card")


def checkbox():
    size = 32 * SS
    s = SS
    box = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(box)
    d.rounded_rectangle((3 * s, 3 * s, 29 * s, 29 * s), radius=4 * s, fill=(26, 23, 20, 255), outline=BRONZE_LIGHT + (255,), width=2 * s)
    save(finish(box, 32), "CheckBox")
    mark = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(mark)
    d.line([(8 * s, 16 * s), (14 * s, 23 * s), (25 * s, 8 * s)], fill=GOLD + (255,), width=4 * s, joint="curve")
    save(add_glow(finish(mark, 32), (255, 190, 60), 1.5, 1.0), "CheckMark")
    # finer tick for the options (the first one looked heavy on large screens)
    thin = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(thin)
    d.line([(9 * s, 16.5 * s), (14 * s, 22 * s), (24 * s, 9.5 * s)], fill=GOLD + (255,), width=int(2.4 * s), joint="curve")
    save(add_glow(finish(thin, 32), (255, 190, 60), 1.0, 0.6), "CheckMarkThin")


def slider_parts():
    w, h = 256 * SS, 16 * SS
    s = SS
    track = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(track)
    d.rounded_rectangle((2 * s, 3 * s, w - 2 * s, h - 3 * s), radius=5 * s, fill=(18, 16, 14, 255), outline=BRONZE + (255,), width=2 * s)
    save(track.resize((256, 16), Image.LANCZOS), "SliderTrack")
    fill = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    grad = vertical_gradient(w, h, (255, 220, 120), (190, 120, 30))
    m = Image.new("L", (w, h), 0)
    ImageDraw.Draw(m).rounded_rectangle((4 * s, 5 * s, w - 4 * s, h - 5 * s), radius=3 * s, fill=255)
    fill.paste(grad, (0, 0), m)
    save(fill.resize((256, 16), Image.LANCZOS), "SliderFill")
    size = 32 * SS
    thumb = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(thumb)
    c = size / 2
    r = 13 * s
    d.polygon([(c, c - r), (c + r, c), (c, c + r), (c - r, c)], fill=BRONZE_LIGHT + (255,), outline=BRONZE_DARK + (255,), width=2 * s)
    d.polygon([(c, c - r / 2), (c + r / 2, c), (c, c + r / 2), (c - r / 2, c)], fill=GOLD + (255,))
    save(finish(thumb, 32), "SliderThumb")


LOGO = os.path.join(os.path.dirname(__file__), "..", "logo", "PNG")
GEM_COLORS = {"earth": (255, 190, 60), "water": (60, 140, 255), "air": (60, 220, 200), "fire": (255, 110, 30)}


def logos():
    """Totemruf logo (supplied artwork in logo/PNG) as game textures."""
    def src(kind, size):
        return Image.open(os.path.join(LOGO, "Totemruf-%s-%d.png" % (kind, size))).convert("RGBA")
    save(src("Maske", 256), "Logo-Mask")
    save(src("Wappen", 256), "Logo-Crest")
    save(src("Kompakt", 64), "Logo-Compact")
    # glowing eyes of the mask for the call animation: the cyan pixels, blurred
    mask = src("Maske", 256)
    px = mask.load()
    m = Image.new("L", mask.size, 0)
    mp = m.load()
    for y in range(mask.height):
        for x in range(mask.width):
            cr, cg, cb, ca = px[x, y]
            if ca > 0 and cg > 170 and cb > 170 and cr < 150:
                mp[x, y] = 255
    m = m.filter(ImageFilter.MaxFilter(9)).filter(ImageFilter.GaussianBlur(8))
    glow = Image.new("RGBA", mask.size, (90, 255, 245, 0))
    glow.putalpha(m)
    save(glow, "Logo-MaskEyes")


def gems():
    """Element gems (as on the crest) for the four cardinal points of the ring,
    each already turned to face the ring center."""
    for i, key in enumerate(("earth", "water", "air", "fire")):
        color = GEM_COLORS[key]
        w, h = 46 * SS, 30 * SS
        img = Image.new("RGBA", (64 * SS, 64 * SS), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        ox, oy = 9 * SS, 17 * SS
        d.polygon([(ox, oy), (ox + w, oy), (ox + w - 8 * SS, oy + h), (ox + 8 * SS, oy + h)], fill=BRONZE_DARK + (255,))
        d.polygon([(ox + 3 * SS, oy + 3 * SS), (ox + w - 3 * SS, oy + 3 * SS), (ox + w - 10 * SS, oy + h - 3 * SS), (ox + 10 * SS, oy + h - 3 * SS)], fill=BRONZE_LIGHT + (255,))
        d.polygon([(ox + 7 * SS, oy + 6 * SS), (ox + w - 7 * SS, oy + 6 * SS), (ox + w - 13 * SS, oy + h - 6 * SS), (ox + 13 * SS, oy + h - 6 * SS)], fill=tuple(int(c * 0.65) for c in color) + (255,))
        d.polygon([(ox + 9 * SS, oy + 7 * SS), (ox + w - 9 * SS, oy + 7 * SS), (ox + w - 12 * SS, oy + 13 * SS), (ox + 12 * SS, oy + 13 * SS)], fill=tuple(min(255, int(c * 1.15 + 40)) for c in color) + (255,))
        img = finish(img, 64).rotate(-i * 90, resample=Image.BICUBIC)
        save(add_glow(img, color, 3, 0.9), "Gem-" + key)


def waves():
    """Sound waves next to the mask (bar handle) and expanding wave ring (call animation)."""
    size = 64 * SS
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    for r in (14, 24):
        d.arc((4 * SS - r * SS, 32 * SS - r * SS, 4 * SS + r * SS, 32 * SS + r * SS), -50, 50, fill=BRONZE_LIGHT + (255,), width=5 * SS)
    save(finish(img, 64), "Waves")
    size = 256 * SS
    ring_img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    m = annulus_mask(size, size / 2, 104 * SS, 120 * SS).filter(ImageFilter.GaussianBlur(5 * SS))
    ring_img.paste(Image.new("RGBA", (size, size), (140, 255, 240, 255)), (0, 0), m)
    save(finish(ring_img, 256), "WaveRing")


def selection_parts():
    """Selected state for option buttons: a gold variant of the plate and a
    gold outline for list entries / input fields."""
    w, h = 256 * SS, 64 * SS
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    inset = 14 * SS
    glow = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ImageDraw.Draw(glow).rounded_rectangle((inset, 8 * SS, w - inset, h - 8 * SS), radius=8 * SS,
                                           outline=GOLD + (200,), width=6 * SS)
    img.alpha_composite(glow.filter(ImageFilter.GaussianBlur(4 * SS)))
    d.rounded_rectangle((inset, 8 * SS, w - inset, h - 8 * SS), radius=8 * SS, fill=(58, 44, 22, 240),
                        outline=GOLD + (255,), width=3 * SS)
    d.rounded_rectangle((inset + 5 * SS, 13 * SS, w - inset - 5 * SS, h - 13 * SS), radius=5 * SS,
                        outline=(255, 235, 170, 140), width=1 * SS)
    for x in (inset, w - inset):
        r = 10 * SS
        y = h / 2
        d.polygon([(x, y - r), (x + r * 0.8, y), (x, y + r), (x - r * 0.8, y)], fill=GOLD + (255,),
                  outline=BRONZE_DARK + (255,), width=2 * SS)
    save(img.resize((256, 64), Image.LANCZOS), "PlateSelected")

    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle((3 * SS, 3 * SS, w - 3 * SS, h - 3 * SS), radius=7 * SS, fill=GOLD + (34,),
                        outline=GOLD + (255,), width=2 * SS)
    save(img.resize((256, 64), Image.LANCZOS), "ListSelected")


def keycap():
    """Small key plate for the key labels on ring segments and bar buttons."""
    w, h = 64 * SS, 32 * SS
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle((2 * SS, 2 * SS, w - 2 * SS, h - 2 * SS), radius=8 * SS,
                        fill=(16, 14, 12, 235), outline=BRONZE_LIGHT + (255,), width=3 * SS)
    d.line([(9 * SS, 7 * SS), (w - 9 * SS, 7 * SS)], fill=(255, 235, 180, 70), width=2 * SS)
    save(img.resize((64, 32), Image.LANCZOS), "KeyCap")


def info_icon():
    """Small round bronze "i" for the explanations in the settings window."""
    size = 32 * SS
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    c = size / 2
    circle(d, c, 14 * SS, fill=(34, 29, 23, 255), outline=BRONZE_LIGHT + (255,), width=2 * SS)
    circle(d, c, 8.5 * SS - 0.5 * SS, fill=None)
    circle(d, c, c - 9 * SS, 2.2 * SS, fill=GOLD + (255,))
    d.rounded_rectangle((c - 2 * SS, c - 3 * SS, c + 2 * SS, c + 9 * SS), radius=1 * SS, fill=GOLD + (255,))
    save(finish(img, 32), "Info")


def timer_parts():
    """Duration display (design T-B): soft dot for the arc, glow ring for the
    standing totem (both white, tinted in game) and a plate for the time."""
    size = 32 * SS
    dot = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    m = Image.new("L", (size, size), 0)
    circle(ImageDraw.Draw(m), size / 2, 9 * SS, fill=255)
    m = m.filter(ImageFilter.GaussianBlur(4 * SS))
    dot.paste(Image.new("RGBA", (size, size), (255, 255, 255, 255)), (0, 0), m)
    save(finish(dot, 32), "ArcDot")

    size = 128 * SS
    ring_img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    m = annulus_mask(size, size / 2, 50 * SS, 58 * SS).filter(ImageFilter.GaussianBlur(4 * SS))
    core = annulus_mask(size, size / 2, 52 * SS, 56 * SS)
    m = ImageChops.lighter(m, core)
    ring_img.paste(Image.new("RGBA", (size, size), (255, 255, 255, 255)), (0, 0), m)
    save(finish(ring_img, 128), "ActiveRing")


def bar_preview():
    """Theme card preview of the bar: element row with the earth totems above."""
    size = 512
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    colors = [ELEMENT_GLOW[k] for k in ("earth", "fire", "water", "air")]

    def frame(x0, y0, x1, y1):
        d.rounded_rectangle((x0, y0, x1, y1), radius=14, fill=(16, 13, 11, 240), outline=(205, 166, 90, 255), width=6)

    def tile(x, y, s, color, symbol=None):
        d.rectangle((x - 4, y - 4, x + s + 4, y + s + 4), fill=(8, 8, 8, 255), outline=(120, 110, 95, 255), width=3)
        d.rectangle((x, y, x + s, y + s), fill=tuple(int(c * 0.5) for c in color) + (255,))
        if symbol:
            img.alpha_composite(load("Symbol-" + symbol).resize((s, s), Image.LANCZOS), (x, y))

    frame(20, 300, 492, 430)
    for i, (key, color) in enumerate(zip(("earth", "fire", "water", "air"), colors)):
        tile(44 + i * 100, 322, 80, color, key)
    d.rounded_rectangle((40, 318, 128, 406), radius=4, outline=(255, 215, 80, 255), width=5)
    frame(20, 130, 460, 270)
    for i in range(4):
        tile(44 + i * 104, 156, 84, (170, 150, 110))
    save(img.resize((128, 128), Image.LANCZOS), "Theme-bar")


def minimap_icon():
    """Minimap button / addon list icon: the four element symbols on a dark disc."""
    size = 64 * SS
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    c = size / 2
    circle(d, c, 31 * SS, fill=(30, 26, 22, 255), outline=BRONZE + (255,), width=2 * SS)
    img = finish(img, 64)
    for key, (x, y) in (("earth", (32, 15)), ("water", (49, 32)), ("air", (32, 49)), ("fire", (15, 32))):
        sym = load("Symbol-" + key).resize((26, 26), Image.LANCZOS)
        img.alpha_composite(sym, (x - 13, y - 13))
    save(img, "MinimapIcon")


def dash():
    img = Image.new("RGBA", (16, 4), (0, 0, 0, 0))
    ImageDraw.Draw(img).rectangle((0, 0, 9, 3), fill=(255, 215, 120, 255))
    save(img, "Dash")
    save(img.rotate(90, expand=True), "DashV")


def theme_previews():
    """Small preview images for the theme cards in the settings window."""
    for theme in ("runes",):
        img = load("Ring").copy()
        d = ImageDraw.Draw(img)
        for i in range(4):
            a = math.radians(45 + i * 90)
            d.line([(256 + math.sin(a) * 82, 256 - math.cos(a) * 82), (256 + math.sin(a) * 238, 256 - math.cos(a) * 238)], fill=(60, 40, 18, 255), width=6)
        for i, key in enumerate(("earth", "water", "air", "fire")):
            a = math.radians(i * 90)
            x, y = 256 + math.sin(a) * 160, 256 - math.cos(a) * 160
            if theme == "runes":
                sym = load("Symbol-" + key).resize((120, 120), Image.LANCZOS)
                img.alpha_composite(sym, (int(x - 60), int(y - 60)))
            else:
                tile = Image.new("RGBA", (104, 104), tuple(int(c * 0.45) for c in ELEMENT_GLOW[key]) + (255,))
                ImageDraw.Draw(tile).rectangle((0, 0, 103, 103), outline=BRONZE_LIGHT + (255,), width=4)
                tile.alpha_composite(load("Symbol-" + key).resize((96, 96), Image.LANCZOS), (4, 4))
                img.alpha_composite(tile, (int(x - 52), int(y - 52)))
        if theme == "runes":
            img.alpha_composite(load("Logo-Mask").resize((120, 120), Image.LANCZOS), (196, 196))
            for i, key in enumerate(("earth", "water", "air", "fire")):
                a = math.radians(i * 90)
                gx, gy = 256 + math.sin(a) * 236, 256 - math.cos(a) * 236
                img.alpha_composite(load("Gem-" + key).resize((72, 72), Image.LANCZOS), (int(gx - 36), int(gy - 36)))
        save(img.resize((128, 128), Image.LANCZOS), "Theme-" + theme)

def circle_mask():
    """Round cut for spell icons (SetMask / mask textures use the alpha).
    Own file: the WoW Forever client has no TempPortraitAlphaMask."""
    size = 128
    img = Image.new("RGBA", (size * SS, size * SS), (255, 255, 255, 0))
    ImageDraw.Draw(img).ellipse((SS * 2, SS * 2, size * SS - SS * 2, size * SS - SS * 2), fill=(255, 255, 255, 255))
    save(finish(img, size), "CircleMask")


ROUND_CROP = 0.08  # Blizzard icons carry a dark rim of about this share


def circle_mask_inset():
    """Like CircleMask, but the circle starts ROUND_CROP inside the edge: the
    dark rim drawn into every icon falls outside. The client forbids tex
    coords on masked textures, so the icon is drawn larger instead
    (ns.RoundIcon, factor 1 / (1 - 2 * ROUND_CROP))."""
    size = 128
    inset = int(round(size * SS * ROUND_CROP))
    img = Image.new("RGBA", (size * SS, size * SS), (255, 255, 255, 0))
    ImageDraw.Draw(img).ellipse((inset, inset, size * SS - inset, size * SS - inset), fill=(255, 255, 255, 255))
    save(finish(img, size), "CircleMaskInset")


def scroll_parts():
    """Scroll bar of the settings window: bronze capsule thumb (variant C)
    and the small diamond caps of the rail (variant A)."""
    w, h = 16 * SS, 64 * SS
    thumb = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    grad = vertical_gradient(w, h, (255, 220, 130), (170, 110, 40))
    m = Image.new("L", (w, h), 0)
    ImageDraw.Draw(m).rounded_rectangle((2 * SS, 1 * SS, w - 2 * SS, h - 1 * SS), radius=6 * SS, fill=255)
    thumb.paste(grad, (0, 0), m)
    ImageDraw.Draw(thumb).rounded_rectangle((2 * SS, 1 * SS, w - 2 * SS, h - 1 * SS), radius=6 * SS,
                                            outline=(110, 70, 25, 255), width=SS)
    save(thumb.resize((16, 64), Image.LANCZOS), "ScrollThumb")
    s = 16 * SS
    cap = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    c = s / 2
    ImageDraw.Draw(cap).polygon([(c, 2 * SS), (s - 2 * SS, c), (c, s - 2 * SS), (2 * SS, c)],
                                fill=(170, 130, 70, 255), outline=(90, 65, 30, 255))
    save(cap.resize((16, 16), Image.LANCZOS), "ScrollCap")


def radio():
    """Round choice mark (one of several options): ring + gold dot."""
    size = 32 * SS
    s = SS
    ring = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    ImageDraw.Draw(ring).ellipse((4 * s, 4 * s, 28 * s, 28 * s), fill=(26, 23, 20, 255), outline=BRONZE_LIGHT + (255,), width=2 * s)
    save(finish(ring, 32), "Radio")
    dot = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    grad = vertical_gradient(size, size, (255, 226, 140), (200, 135, 40))
    m = Image.new("L", (size, size), 0)
    ImageDraw.Draw(m).ellipse((10 * s, 10 * s, 22 * s, 22 * s), fill=255)
    dot.paste(grad, (0, 0), m)
    save(add_glow(finish(dot, 32), (255, 190, 60), 1.0, 0.6), "RadioDot")


# Style "night": night blue surfaces, thin gold lines, rounded corners ---------

NIGHT_BG = (11, 16, 25)
NIGHT_PANEL = (17, 23, 36)
NIGHT_BUTTON = (26, 34, 52)
NIGHT_LINE = (119, 97, 68)
NIGHT_GOLD = (255, 218, 139)
NIGHT_AMBER = (74, 58, 32)
NIGHT_FIELD = (9, 13, 21)


def night_ring(plain=False):
    """Ring: night blue disc, thin gold rims outside and around the center
    (plain=True: option "no border", rims in the color of the disc)."""
    size = 512 * SS
    c = size / 2
    s = SS
    line = NIGHT_BG if plain else NIGHT_LINE
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    circle(d, c, 252 * s, fill=NIGHT_BG + (236,))
    circle(d, c, 251 * s, outline=line + (255,), width=3 * s)
    circle(d, c, 82 * s, fill=NIGHT_PANEL + (245,))
    circle(d, c, 81 * s, outline=line + (255,), width=2 * s)
    save(finish(img, 512), "Ring-NightPlain" if plain else "Ring-Night")


def night_icon_ring(plain=False):
    """Thin gold ring around round icons (plain=True: a dark ring that only
    hides the icon edge)."""
    size = 128 * SS
    c = size / 2
    band = NIGHT_BG if plain else NIGHT_LINE
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    img.paste(Image.new("RGBA", (size, size), band + (255,)), (0, 0), annulus_mask(size, c, 56 * SS, 60 * SS))
    d = ImageDraw.Draw(img)
    circle(d, c, 61 * SS, outline=(0, 0, 0, 255), width=2 * SS)
    circle(d, c, 55 * SS, outline=(0, 0, 0, 180), width=1 * SS)
    save(finish(img, 128), "IconRing-NightPlain" if plain else "IconRing-Night")


def night_plate(selected=False):
    """Button / name plate: rounded night blue (selected: amber with gold)."""
    w, h = 256 * SS, 64 * SS
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    inset = 6 * SS
    box = (inset, 8 * SS, w - inset, h - 8 * SS)
    if selected:
        d.rounded_rectangle(box, radius=8 * SS, fill=NIGHT_AMBER + (250,), outline=NIGHT_GOLD + (255,), width=3 * SS)
    else:
        d.rounded_rectangle(box, radius=8 * SS, fill=NIGHT_BUTTON + (245,), outline=(64, 74, 96, 255), width=2 * SS)
    save(img.resize((256, 64), Image.LANCZOS), "PlateSelected-Night" if selected else "Plate-Night")


def night_panel():
    """Settings window background."""
    w = h = 512 * SS
    s = SS
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle((4 * s, 4 * s, w - 4 * s, h - 4 * s), radius=12 * s, fill=NIGHT_BG + (248,),
                        outline=NIGHT_LINE + (255,), width=3 * s)
    save(img.resize((512, 512), Image.LANCZOS), "Panel-Night")


def night_header():
    """Section header: no plate, only a thin gold line below the heading
    (left 40 px = cap, the rest is stretched)."""
    w, h = 256 * SS, 32 * SS
    s = SS
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.line([(12 * s, h - 4 * s), (w, h - 4 * s)], fill=NIGHT_LINE + (255,), width=2 * s)
    save(img.resize((256, 32), Image.LANCZOS), "Header-Night")


def night_controls():
    """Check box, tick, radio, slider, card, scroll bar, list selection, key cap."""
    size = 32 * SS
    s = SS
    box = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    ImageDraw.Draw(box).rounded_rectangle((4 * s, 4 * s, 28 * s, 28 * s), radius=5 * s, fill=NIGHT_FIELD + (255,),
                                          outline=NIGHT_LINE + (255,), width=2 * s)
    save(finish(box, 32), "CheckBox-Night")
    tick = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    ImageDraw.Draw(tick).line([(9 * s, 16.5 * s), (14 * s, 22 * s), (24 * s, 9.5 * s)], fill=NIGHT_GOLD + (255,),
                              width=int(2.6 * s), joint="curve")
    save(finish(tick, 32), "CheckMarkThin-Night")
    ring_img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    ImageDraw.Draw(ring_img).ellipse((4 * s, 4 * s, 28 * s, 28 * s), fill=NIGHT_FIELD + (255,),
                                     outline=NIGHT_LINE + (255,), width=2 * s)
    save(finish(ring_img, 32), "Radio-Night")
    dot = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    ImageDraw.Draw(dot).ellipse((10 * s, 10 * s, 22 * s, 22 * s), fill=NIGHT_GOLD + (255,))
    save(finish(dot, 32), "RadioDot-Night")

    w, h = 256 * SS, 16 * SS
    track = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ImageDraw.Draw(track).rounded_rectangle((2 * s, 5 * s, w - 2 * s, h - 5 * s), radius=3 * s,
                                            fill=(30, 38, 56, 255), outline=(50, 60, 82, 255), width=1 * s)
    save(track.resize((256, 16), Image.LANCZOS), "SliderTrack-Night")
    fill = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ImageDraw.Draw(fill).rounded_rectangle((3 * s, 6 * s, w - 3 * s, h - 6 * s), radius=2 * s, fill=(150, 118, 64, 255))
    save(fill.resize((256, 16), Image.LANCZOS), "SliderFill-Night")
    thumb = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    ImageDraw.Draw(thumb).ellipse((7 * s, 7 * s, 25 * s, 25 * s), fill=NIGHT_GOLD + (255,),
                                  outline=(60, 44, 20, 255), width=2 * s)
    save(finish(thumb, 32), "SliderThumb-Night")

    size = 128 * SS
    for selected in (False, True):
        img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
        ImageDraw.Draw(img).rounded_rectangle(
            (6 * s, 6 * s, size - 6 * s, size - 6 * s), radius=8 * s,
            fill=(NIGHT_BUTTON if selected else NIGHT_PANEL) + (240,),
            outline=(NIGHT_GOLD if selected else (52, 62, 84)) + (255,), width=(3 if selected else 2) * s)
        save(finish(img, 128), "CardSelected-Night" if selected else "Card-Night")

    w, h = 16 * SS, 64 * SS
    thumb = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ImageDraw.Draw(thumb).rounded_rectangle((4 * s, 1 * s, w - 4 * s, h - 1 * s), radius=4 * s, fill=(150, 118, 64, 255))
    save(thumb.resize((16, 64), Image.LANCZOS), "ScrollThumb-Night")
    cap = Image.new("RGBA", (16 * SS, 16 * SS), (0, 0, 0, 0))
    ImageDraw.Draw(cap).ellipse((5 * s, 5 * s, 11 * s, 11 * s), fill=NIGHT_LINE + (255,))
    save(cap.resize((16, 16), Image.LANCZOS), "ScrollCap-Night")

    w, h = 256 * SS, 64 * SS
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ImageDraw.Draw(img).rounded_rectangle((3 * s, 3 * s, w - 3 * s, h - 3 * s), radius=7 * s, fill=NIGHT_GOLD + (30,),
                                          outline=NIGHT_GOLD + (255,), width=2 * s)
    save(img.resize((256, 64), Image.LANCZOS), "ListSelected-Night")

    w, h = 64 * SS, 32 * SS
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ImageDraw.Draw(img).rounded_rectangle((2 * s, 2 * s, w - 2 * s, h - 2 * s), radius=7 * s,
                                          fill=NIGHT_FIELD + (240,), outline=NIGHT_LINE + (255,), width=2 * s)
    save(img.resize((64, 32), Image.LANCZOS), "KeyCap-Night")


def night_frame(plain=False):
    """Nine-slice source for bar and rows: rounded night blue box with a
    gold line (32 px; Client/Skin.lua cuts it at 12 px). plain=True: no line."""
    size = 32 * SS
    s = SS
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    ImageDraw.Draw(img).rounded_rectangle((1 * s, 1 * s, size - 1 * s, size - 1 * s), radius=8 * s,
                                          fill=NIGHT_PANEL + (232,),
                                          outline=(NIGHT_PANEL if plain else NIGHT_LINE) + (255,), width=2 * s)
    save(finish(img, 32), "Frame-NightPlain" if plain else "Frame-Night")


# Moonlight look (style "night", designer draft "Mondlicht") ------------------------------
# Most parts come from the designer's sheet (tools/import_designer_atlas.py);
# these are the ones the sheet does not have.
MOON_PANEL = (16, 21, 33)
MOON_LINE = (122, 102, 72)


def moon_parts():
    """SquareMaskInset / TileMaskInset: square and rounded icon masks.
    TileRim / RoundRim: white rim on exactly that edge (square) or circle,
    tinted in game; thick enough to read at 36-40 px (the designer's rims
    were too thin after scaling).
    PillRed: plate behind "too far". SegmentEmpty: empty Maelstrom bar
    segment."""
    s = SS
    size = 64 * SS
    # icon masks (alpha): the dark rim of every game icon (ROUND_CROP) falls
    # outside; the client forbids tex coords on masked textures, so the icon
    # is drawn larger (Skin.MaskedIcon). The rounded mask matches TileRim.
    inset = int(round(size * ROUND_CROP))
    inner = size - 2 * inset
    for name, radius in (("SquareMaskInset", 0), ("TileMaskInset", 10 * s * inner / size)):
        mask = Image.new("RGBA", (size, size), (255, 255, 255, 0))
        ImageDraw.Draw(mask).rounded_rectangle((inset, inset, size - inset, size - inset), radius=radius,
                                               fill=(255, 255, 255, 255))
        save(finish(mask, 64), name)
    rim = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    ImageDraw.Draw(rim).rounded_rectangle((1 * s, 1 * s, size - 1 * s, size - 1 * s), radius=10 * s,
                                          outline=(255, 255, 255, 255), width=5 * s)
    save(finish(rim, 64), "TileRim")
    ring = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    ImageDraw.Draw(ring).ellipse((1 * s, 1 * s, size - 1 * s, size - 1 * s), outline=(255, 255, 255, 255), width=5 * s)
    save(finish(ring, 64), "RoundRim")
    pw, ph = 64 * SS, 32 * SS
    pill = Image.new("RGBA", (pw, ph), (0, 0, 0, 0))
    ImageDraw.Draw(pill).rounded_rectangle((2 * s, 4 * s, pw - 2 * s, ph - 4 * s), radius=10 * s,
                                           fill=(48, 16, 16, 235), outline=(200, 90, 80, 255), width=int(1.5 * s))
    save(pill.resize((64, 32), Image.LANCZOS), "PillRed")
    seg = Image.new("RGBA", (64 * SS, 32 * SS), (0, 0, 0, 0))
    ImageDraw.Draw(seg).rounded_rectangle((2 * s, 3 * s, 62 * s, 29 * s), radius=8 * s, fill=(28, 36, 54, 255),
                                          outline=(70, 82, 106, 255), width=int(1.5 * s))
    save(seg.resize((64, 32), Image.LANCZOS), "SegmentEmpty")



def night_media():
    night_ring()
    night_ring(plain=True)
    night_icon_ring()
    night_icon_ring(plain=True)
    night_frame(plain=True)
    night_plate()
    night_plate(True)
    night_panel()
    night_header()
    night_controls()
    night_frame()


# Open looks (styles "native" and "mist", Core/Looks.lua) -------------------------------
# "native" imitates the dark game interface: near-black frames with a faint
# light line, like minimap, action slots and cast bar. "mist" has no frames,
# only soft shade and thin arcs.
UI_BLACK = (12, 12, 13)
UI_LINE = (46, 46, 50)


def radial_alpha(size, stops, color=(0, 0, 0)):
    """Image in one color whose alpha follows the distance from the center:
    `stops` = [(radius in px, alpha 0..255), ...], smooth in between."""
    c = (size - 1) / 2
    img = Image.new("RGBA", (size, size))
    px = img.load()
    for y in range(size):
        for x in range(size):
            r = math.hypot(x - c, y - c)
            a = stops[-1][1]
            if r <= stops[0][0]:
                a = stops[0][1]
            else:
                for (r0, a0), (r1, a1) in zip(stops, stops[1:]):
                    if r <= r1:
                        t = (r - r0) / max(1e-6, r1 - r0)
                        a = a0 + (a1 - a0) * t * t * (3 - 2 * t)
                        break
            px[x, y] = color + (int(a),)
    return img


def open_rings():
    """Ring-Native: black ring like the minimap (radius 88-100 of the 256
    unit frame, 2 px per unit) over a faint shade. Ring-Mist: shade only."""
    size = 512
    img = radial_alpha(size, [(0, 46), (120, 40), (178, 70), (200, 90), (216, 0)])
    big = size * SS
    ring = Image.new("RGBA", (big, big), (0, 0, 0, 0))
    ring.paste(UI_BLACK + (255,), (0, 0, big, big), annulus_mask(big, big / 2, 177 * SS, 199 * SS))
    d = ImageDraw.Draw(ring)
    circle(d, big / 2, 195 * SS, outline=UI_LINE + (255,), width=int(1.6 * SS))
    circle(d, big / 2, 180 * SS, outline=(28, 28, 31, 255), width=int(1.6 * SS))
    img.alpha_composite(finish(ring, size))
    save(img, "Ring-Native")
    save(radial_alpha(size, [(0, 118), (90, 108), (180, 70), (254, 0)]), "Ring-Mist")


def arc_part(n, name, r_in, r_out, gap, glow):
    """White arc over one of n segments, centered on "up" (tinted and turned
    in game, like the wedges): radius r_in..r_out, `gap` degrees free at both
    ends, `glow` = strength of the soft light around it."""
    size = 256
    big = size * SS
    c = big / 2
    mask = Image.new("L", (big, big), 0)
    d = ImageDraw.Draw(mask)
    half = 180 / n - gap
    box = (c - r_out * SS, c - r_out * SS, c + r_out * SS, c + r_out * SS)
    if n == 1:
        d.ellipse(box, fill=255)
    else:
        d.pieslice(box, -90 - half, -90 + half, fill=255)
    circle(d, c, r_in * SS, fill=0)
    line = mask.resize((size, size), Image.LANCZOS)
    soft = line.filter(ImageFilter.GaussianBlur(3.2)).point(lambda v: min(255, int(v * glow)))
    img = Image.new("RGBA", (size, size), (255, 255, 255, 0))
    img.putalpha(ImageChops.lighter(line, soft))
    save(img, "%s%d" % (name, n))


def open_icons():
    """Frames, masks and swipes of the icons. Round frames share the layout
    of IconRing.tga: an icon of 42 units in a frame of 56 units."""
    size = 128
    big = size * SS
    c = big / 2
    # IconRing-Native: minimap button; the icon edge falls into a soft shadow
    img = radial_alpha(size, [(37, 0), (47, 215), (59, 215), (63.5, 0)])
    ring = Image.new("RGBA", (big, big), (0, 0, 0, 0))
    ring.paste(UI_BLACK + (255,), (0, 0, big, big), annulus_mask(big, c, 47 * SS, 58.5 * SS))
    circle(ImageDraw.Draw(ring), c, 57.5 * SS, outline=UI_LINE + (255,), width=int(1.4 * SS))
    img.alpha_composite(finish(ring, size))
    save(img, "IconRing-Native")
    # IconRing-Mist: no frame, only a dark breath around the icon
    save(radial_alpha(size, [(34, 0), (46, 120), (63, 0)]), "IconRing-Mist")
    # TimeArc: swipe texture of the duration arc, inside the native frame
    ring = Image.new("RGBA", (big, big), (255, 255, 255, 0))
    circle(ImageDraw.Draw(ring), c, 55.5 * SS, outline=(255, 255, 255, 255), width=int(4.6 * SS))
    save(finish(ring, size), "TimeArc")
    # icon masks, see circle_mask_inset for the inset
    edge = size * (0.5 - ROUND_CROP)
    save(radial_alpha(size, [(edge * 0.80, 255), (edge, 0)], (255, 255, 255)), "MistMaskInset")
    inset = big * ROUND_CROP
    inner = big - 2 * inset
    mask = Image.new("RGBA", (big, big), (255, 255, 255, 0))
    ImageDraw.Draw(mask).rounded_rectangle((inset, inset, big - inset, big - inset), radius=inner * 0.12,
                                           fill=(255, 255, 255, 255))
    save(finish(mask, size), "SlotMaskInset")
    # SlotShape: the same corners without inset (cooldown swipe, highlight)
    small = 64 * SS
    shape = Image.new("RGBA", (small, small), (255, 255, 255, 0))
    ImageDraw.Draw(shape).rounded_rectangle((0, 0, small - 1, small - 1), radius=small * 0.12, fill=(255, 255, 255, 255))
    save(finish(shape, 64), "SlotShape")
    # SlotFrame: 46 units around a slot of 40 units; black edge, dark inner shade
    u = big / 46
    outer = Image.new("L", (big, big), 0)
    ImageDraw.Draw(outer).rounded_rectangle((0.6 * u, 0.6 * u, 45.4 * u, 45.4 * u), radius=6.5 * u, fill=255)
    hole = Image.new("L", (big, big), 0)
    ImageDraw.Draw(hole).rounded_rectangle((3.6 * u, 3.6 * u, 42.4 * u, 42.4 * u), radius=4.4 * u, fill=255)
    soft = Image.new("L", (big, big), 0)
    ImageDraw.Draw(soft).rounded_rectangle((5.2 * u, 5.2 * u, 40.8 * u, 40.8 * u), radius=4 * u, fill=255)
    shade = ImageChops.multiply(ImageChops.invert(soft.filter(ImageFilter.GaussianBlur(1.6 * u))), outer)
    frame = Image.new("RGBA", (big, big), UI_BLACK + (0,))
    frame.putalpha(ImageChops.lighter(shade.point(lambda v: int(v * 0.8)), ImageChops.multiply(ImageChops.invert(hole), outer)))
    ImageDraw.Draw(frame).rounded_rectangle((1.5 * u, 1.5 * u, 44.5 * u, 44.5 * u), radius=5.8 * u,
                                            outline=(34, 34, 37, 255), width=int(0.6 * u))
    save(finish(frame, size), "SlotFrame")


def open_bars():
    """SoftShade: dark breath behind the frameless bar. BarGlow: golden light
    around the full Maelstrom bar. MaelArc1..5 / MaelArcBack / MaelArcGlow:
    the arc right of the character (64 x 256 units, 2 px per unit; circle of
    radius 150, MaelArc1 at the bottom)."""
    w, h = 256, 64
    shade = Image.new("L", (w, h), 0)
    ImageDraw.Draw(shade).rounded_rectangle((26, 18, w - 26, h - 18), radius=14, fill=150)
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    img.putalpha(shade.filter(ImageFilter.GaussianBlur(9)))
    save(img, "SoftShade")
    glow = Image.new("L", (w, h), 0)
    ImageDraw.Draw(glow).rounded_rectangle((12, 18, w - 12, h - 18), radius=6, fill=255)
    img = Image.new("RGBA", (w, h), (255, 255, 255, 0))
    img.putalpha(glow.filter(ImageFilter.GaussianBlur(6)))
    save(img, "BarGlow")

    s = 2 * SS  # px per unit while drawing
    w, h = 64 * s, 256 * s
    radius, span, gap, thick = 150, 96, 2.6, 8
    cx, cy = (64 - 6 - radius) * s, h / 2  # center of the circle, left of the frame

    def piece(a0, a1, extra):
        """Band between two angles (degrees, 0 = right, counted upwards) with round ends."""
        mask = Image.new("L", (w, h), 0)
        d = ImageDraw.Draw(mask)
        t = thick / 2 + extra
        for i in range(161):
            a = math.radians(a0 + (a1 - a0) * i / 160)
            circle(d, cx + math.cos(a) * (radius - 4) * s, cy - math.sin(a) * (radius - 4) * s, t * s, fill=255)
        return mask

    step = span / 5
    cap = math.degrees((thick / 2) / radius)  # the round ends stay inside the segment
    back = Image.new("L", (w, h), 0)
    lit = Image.new("L", (w, h), 0)
    for i in range(5):
        a0, a1 = -span / 2 + i * step + gap / 2 + cap, -span / 2 + (i + 1) * step - gap / 2 - cap
        mask = piece(a0, a1, 0)
        lit = ImageChops.lighter(lit, mask)
        back = ImageChops.lighter(back, piece(a0, a1, 1.4))
        img = Image.new("RGBA", (w, h), (255, 255, 255, 0))
        img.putalpha(mask)
        save(img.resize((128, 512), Image.LANCZOS), "MaelArc%d" % (i + 1))
    img = Image.new("RGBA", (w, h), (10, 10, 12, 0))
    img.putalpha(ImageChops.lighter(back.point(lambda v: int(v * 0.85)), ImageChops.multiply(back, ImageChops.invert(lit))))
    hollow = img.resize((128, 512), Image.LANCZOS)
    hollow.putalpha(hollow.getchannel("A").point(lambda v: int(v * 0.78)))
    save(hollow, "MaelArcBack")
    soft = lit.resize((128, 512), Image.LANCZOS).filter(ImageFilter.GaussianBlur(7))
    img = Image.new("RGBA", (128, 512), (255, 255, 255, 0))
    img.putalpha(soft)
    save(img, "MaelArcGlow")


def open_media():
    open_rings()
    open_icons()
    open_bars()
    for n in range(1, 13):
        arc_part(n, "ArcNative", 83.5, 86.5, 3, 0.35)
        arc_part(n, "ArcMist", 117, 119.2, 4, 0.75)


if __name__ == "__main__":
    open_media()
    night_media()
    radio()
    scroll_parts()
    circle_mask()
    circle_mask_inset()
    ring()
    ring_dark()
    ring_dark(plain=True)
    icon_ring_dark()
    icon_ring_dark(plain=True)
    plate_dark()
    for n in range(1, 13):
        wedge(n)
    element_pictures()
    lock()
    icon_ring()
    plate()
    print("written to", os.path.abspath(OUT))
    mouse_icon()
    rune_engraving()
    logos()
    gems()
    waves()
    timer_parts()
    selection_parts()
    info_icon()
    keycap()
    panel()
    section_header()
    card(False)
    card(True)
    checkbox()
    slider_parts()
    dash()
    theme_previews()
    bar_preview()
    print("done")
