"""Draws the element pictures: earth, fire, water and air.

Used by tools/generate_media.py. Every element is drawn once at high
resolution and written in two versions:
    Symbol-<element>   the bare symbol with a soft glow (ring, set editor)
    Element-<element>  a painted square icon like a spell icon, for places
                       where an icon is cut out by a mask (open ring styles,
                       bar tiles)
Coordinates are on a 128 x 128 grid, light falls from the upper left.
"""
import math
import random

from PIL import Image, ImageChops, ImageDraw, ImageFilter

GRID = 128
S = 6                # supersampling
BIG = GRID * S

#: glow of the symbol, and center / edge of the painted ground
COLORS = {
    "earth": ((236, 178, 78), (128, 84, 34), (28, 17, 8)),
    "fire": ((255, 122, 36), (140, 40, 12), (30, 7, 5)),
    "water": ((84, 172, 255), (24, 84, 158), (5, 14, 38)),
    "air": ((110, 240, 222), (22, 112, 116), (4, 24, 32)),
}


# Helpers -----------------------------------------------------------------------

def layer():
    return Image.new("RGBA", (BIG, BIG), (0, 0, 0, 0))


def blank():
    return Image.new("L", (BIG, BIG), 0)


def blur(img, radius):
    return img.filter(ImageFilter.GaussianBlur(radius * S))


def curve(start, *segments):
    """Points of a path of cubic Bezier segments (x1, y1, x2, y2, x, y)."""
    points, (x0, y0) = [start], start
    for x1, y1, x2, y2, x3, y3 in segments:
        for i in range(1, 41):
            t = i / 40
            u = 1 - t
            points.append((u ** 3 * x0 + 3 * u * u * t * x1 + 3 * u * t * t * x2 + t ** 3 * x3,
                           u ** 3 * y0 + 3 * u * u * t * y1 + 3 * u * t * t * y2 + t ** 3 * y3))
        x0, y0 = x3, y3
    return points


def shape(points):
    mask = blank()
    ImageDraw.Draw(mask).polygon([(x * S, y * S) for x, y in points], fill=255)
    return mask


def shrunk(img, factor):
    """The picture smaller in the middle (room for the glow)."""
    inner = int(BIG * factor)
    out = Image.new(img.mode, img.size)
    out.paste(img.resize((inner, inner), Image.LANCZOS), ((BIG - inner) // 2, (BIG - inner) // 2))
    return out


def scaled(mask, factor):
    return mask.point(lambda v: int(min(255, v * factor)))


def fill(mask, color):
    img = Image.new("RGBA", (BIG, BIG), color + (0,))
    img.putalpha(mask)
    return img


def gradient(mask, stops):
    """Vertical gradient inside `mask`; stops = [(y, color), ...] on the grid."""
    column = Image.new("RGB", (1, BIG))
    for y in range(BIG):
        gy = y / S
        color = stops[-1][1]
        if gy <= stops[0][0]:
            color = stops[0][1]
        else:
            for (a, ca), (b, cb) in zip(stops, stops[1:]):
                if a <= gy <= b:
                    t = (gy - a) / (b - a)
                    color = tuple(int(p + (q - p) * t) for p, q in zip(ca, cb))
                    break
        column.putpixel((0, y), color)
    img = column.resize((BIG, BIG)).convert("RGBA")
    img.putalpha(mask)
    return img


def relief(img, mask, size, light, dark):
    """Rounds a flat shape: bright edge at the upper left, shade at the lower right."""
    soft = blur(mask, size)
    d = int(size * S)
    for sign, color, strength in ((1, (255, 255, 255), light), (-1, (0, 0, 0), dark)):
        edge = ImageChops.subtract(mask, ImageChops.offset(soft, sign * d, sign * d))
        img.alpha_composite(fill(ImageChops.multiply(scaled(edge, strength), mask), color))
    return img


# Symbols -----------------------------------------------------------------------

def fire():
    outer = shape(curve((64, 120), (38, 120, 19, 102, 19, 78), (19, 60, 31, 53, 31, 36), (40, 43, 45, 52, 46, 63),
                        (53, 46, 47, 26, 68, 6), (65, 27, 77, 35, 85, 52), (89, 47, 91, 41, 90, 33),
                        (103, 46, 109, 61, 109, 78), (109, 102, 90, 120, 64, 120)))
    middle = shape(curve((64, 117), (47, 117, 35, 104, 35, 89), (35, 73, 53, 66, 58, 42), (66, 53, 70, 62, 73, 73),
                         (77, 70, 80, 66, 81, 60), (90, 70, 94, 79, 94, 89), (94, 105, 81, 117, 64, 117)))
    core = shape(curve((65, 114), (55, 114, 48, 106, 48, 97), (48, 85, 60, 80, 63, 66), (71, 78, 82, 85, 82, 97),
                       (82, 107, 75, 114, 65, 114)))
    img = gradient(outer, [(8, (255, 150, 40)), (60, (240, 84, 18)), (118, (168, 26, 10))])
    img = relief(img, outer, 3, 0.55, 0.5)
    img.alpha_composite(fill(scaled(ImageChops.multiply(blur(middle, 4), outer), 0.7), (255, 150, 30)))
    img.alpha_composite(gradient(blur(middle, 0.5), [(44, (255, 206, 84)), (116, (255, 140, 26))]))
    img.alpha_composite(fill(scaled(ImageChops.multiply(blur(core, 3), middle), 0.8), (255, 232, 140)))
    img.alpha_composite(gradient(blur(core, 0.7), [(68, (255, 246, 196)), (114, (255, 226, 120))]))
    return img, outer


def water():
    drop = shape(curve((66, 7), (70, 33, 100, 53, 100, 83), (100, 105, 84, 121, 64, 121),
                       (44, 121, 28, 105, 28, 83), (28, 55, 60, 38, 66, 7)))
    img = gradient(drop, [(10, (186, 236, 255)), (55, (70, 160, 240)), (120, (14, 62, 160))])
    # a wave inside, its water lighter towards the bottom
    wave = shape([(0, 128)] + [(x, 82 - 8 * math.sin((x - 24) / 80 * 2 * math.pi)) for x in range(0, 129)] + [(128, 128)])
    inside = ImageChops.multiply(wave, drop.filter(ImageFilter.MinFilter(5)))
    img.alpha_composite(gradient(scaled(inside, 0.8), [(74, (40, 128, 226)), (121, (96, 214, 255))]))
    crest = ImageChops.subtract(wave, ImageChops.offset(wave, 0, int(2.6 * S)))
    img.alpha_composite(fill(scaled(ImageChops.multiply(crest, drop), 0.85), (214, 246, 255)))
    img = relief(img, drop, 4, 0.5, 0.65)
    # reflection on the upper left
    shine = shape(curve((56, 42), (46, 54, 37, 64, 38, 79), (42, 78, 45, 74, 46, 70), (48, 60, 55, 53, 56, 42)))
    img.alpha_composite(fill(scaled(blur(shine, 0.6), 0.9), (255, 255, 255)))
    return img, drop


def air():
    mask = blank()
    draw = ImageDraw.Draw(mask)

    def gust(x0, y0, x1, r, turn, width):
        """A line that swells and curls up into a spiral; turn 1 = up, -1 = down."""
        path = [(x0 + (x1 - x0) * i / 60, y0 + 3.5 * turn * math.sin(math.pi * i / 60)) for i in range(61)]
        for i in range(1, 121):
            t = i / 120
            angle = math.radians(90 - 400 * t)
            radius = r * (1 - 0.62 * t)
            # the center moves along, so that the radius shrinks without a step
            path.append((x1 + math.cos(angle) * radius, y0 - turn * (r - math.sin(angle) * radius)))
        # dense dots make a smooth stroke of changing width
        for i, ((ax, ay), (bx, by)) in enumerate(zip(path, path[1:])):
            t = i / (len(path) - 1)
            w = width * (0.16 + 0.84 * math.sin(math.pi * min(1, t * 1.25 + 0.02) ** 0.8) ** 0.7 if t < 0.75
                         else 0.16 + 0.84 * math.sin(math.pi * 0.957 ** 0.8) ** 0.7)
            w = max(w, width * 0.16 + width * 0.55 * t * (1.3 - t))
            for k in range(6):
                f = k / 6
                x, y = (ax + (bx - ax) * f) * S, (ay + (by - ay) * f) * S
                draw.ellipse((x - w * S, y - w * S, x + w * S, y + w * S), fill=255)

    gust(8, 57, 72, 21, 1, 5.4)
    gust(20, 75, 97, 15, 1, 4.8)
    gust(12, 91, 64, 13, -1, 4.4)
    img = gradient(mask, [(14, (236, 255, 250)), (62, (128, 238, 222)), (118, (36, 158, 168))])
    return relief(img, mask, 1.6, 0.6, 0.45), mask


def earth():
    img, full = layer(), blank()

    def face(points, top, bottom):
        mask = shape(points)
        ys = [p[1] for p in points]
        img.alpha_composite(gradient(mask, [(min(ys), top), (max(ys), bottom)]))
        full.paste(255, (0, 0), mask)

    # the smaller peak behind, then the main one: light side, shaded side
    face([(93, 44), (70, 112), (94, 112), (89, 88), (97, 66)], (214, 158, 84), (132, 84, 36))
    face([(93, 44), (97, 66), (89, 88), (94, 112), (123, 112), (112, 84), (104, 70)], (128, 82, 40), (74, 44, 20))
    face([(54, 14), (36, 46), (29, 70), (5, 112), (54, 112), (47, 88), (59, 64), (51, 42)], (250, 206, 124), (172, 112, 46))
    face([(54, 14), (51, 42), (59, 64), (47, 88), (54, 112), (101, 112), (84, 80), (78, 56), (67, 40)],
         (156, 102, 48), (84, 50, 22))
    # folds in the rock
    for points, color, alpha in (
            ([(29, 70), (36, 80), (24, 112), (5, 112)], (255, 224, 150), 70),
            ([(51, 42), (43, 62), (47, 88), (59, 64)], (120, 72, 28), 80),
            ([(78, 56), (70, 78), (80, 112), (101, 112), (84, 80)], (40, 22, 8), 90),
            ([(97, 66), (104, 88), (94, 112), (89, 88)], (40, 22, 8), 70)):
        img.alpha_composite(fill(shape(points).point(lambda v, a=alpha: v * a // 255), color))
    # snow: bright on the light side, bluish in the shade
    face([(54, 14), (36, 46), (41, 43), (44, 50), (49, 41), (51, 42)], (255, 255, 255), (236, 232, 224))
    face([(54, 14), (51, 42), (56, 50), (61, 42), (67, 51), (72, 47), (67, 40)], (206, 214, 232), (150, 160, 190))
    face([(93, 44), (86, 64), (91, 60), (95, 67), (97, 66)], (250, 250, 250), (224, 220, 214))
    face([(93, 44), (97, 66), (101, 63), (104, 70)], (180, 188, 208), (146, 154, 180))
    return relief(img, full, 1.6, 0.5, 0.4), full


DRAW = {"earth": earth, "fire": fire, "water": water, "air": air}


# Output ------------------------------------------------------------------------

def symbol(element):
    """The bare symbol: thin dark edge and a soft glow in the element color."""
    img, mask = (shrunk(part, 0.84) for part in DRAW[element]())
    glow_color = COLORS[element][0]
    edge = mask.filter(ImageFilter.MaxFilter(2 * int(1.3 * S) + 1))
    out = fill(scaled(blur(edge, 6), 0.85), glow_color)
    dark = tuple(c // 6 for c in COLORS[element][1])
    out.alpha_composite(fill(scaled(blur(edge, 0.5), 0.95), dark))
    out.alpha_composite(img)
    return out.resize((GRID, GRID), Image.LANCZOS)


def icon(element):
    """Painted square icon: the symbol in front of a glowing ground."""
    img, _ = DRAW[element]()
    glow_color, center, rim = COLORS[element]
    # ground: light behind the symbol that falls off to the corners
    spot = Image.radial_gradient("L").resize((BIG, BIG), Image.BICUBIC)
    out = Image.composite(Image.new("RGB", (BIG, BIG), rim), Image.new("RGB", (BIG, BIG), center),
                          spot.point(lambda v: min(255, int(v * 1.45)))).convert("RGBA")
    # drifting light, always the same
    rnd = random.Random(element)
    haze = blank()
    draw = ImageDraw.Draw(haze)
    for _ in range(26):
        x, y, r = rnd.uniform(0, BIG), rnd.uniform(0, BIG), rnd.uniform(6, 20) * S
        draw.ellipse((x - r * 1.6, y - r * 0.6, x + r * 1.6, y + r * 0.6), fill=rnd.randint(30, 90))
    out.alpha_composite(fill(scaled(blur(haze, 7), 0.55), glow_color))
    small = shrunk(img, 0.72 if element == "earth" else 0.80)
    cut = small.getchannel("A")
    out.alpha_composite(fill(scaled(blur(cut, 9), 0.75), glow_color))
    out.alpha_composite(fill(scaled(ImageChops.offset(blur(cut, 2), int(1.5 * S), int(2 * S)), 0.75), (0, 0, 0)))
    out.alpha_composite(small)
    return out.resize((GRID, GRID), Image.LANCZOS)
