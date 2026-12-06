"""Zeichnet die Nachrichtensprecherin als gemaltes Porträt (eigene Grafik, keine fremden Bilder).

Ausgabe: assets/images/news/anchor_*.png (Grundbild, Mund halb und ganz offen, Augen zu).
Technik: Formen in vierfacher Auflösung, weiche Schatten per Gaußfilter, am Ende verkleinert
(glatte Kanten). Aufruf: python3 tools/art/news_anchor.py
"""
import math
import os
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

W, H = 600, 720
S = 4
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "images", "news")

SKIN = (231, 188, 160)
SKIN_DARK = (196, 140, 112)
SKIN_LIGHT = (246, 214, 192)
HAIR = (58, 36, 26)
HAIR_DARK = (34, 21, 15)
HAIR_LIGHT = (112, 74, 52)
BLAZER = (30, 52, 88)
BLAZER_DARK = (17, 31, 55)
BLAZER_LIGHT = (52, 80, 122)
BLOUSE = (236, 240, 245)


def P(x, y):
    return (x * S, y * S)


def bez(p0, p1, p2, p3, n=40):
    pts = []
    for i in range(n + 1):
        t = i / n
        a = (1 - t) ** 3
        b = 3 * (1 - t) ** 2 * t
        c = 3 * (1 - t) * t * t
        d = t ** 3
        pts.append((a * p0[0] + b * p1[0] + c * p2[0] + d * p3[0], a * p0[1] + b * p1[1] + c * p2[1] + d * p3[1]))
    return pts


def path(*segs):
    """Glatter Umriss aus mehreren Bezier-Stücken (Designkoordinaten)."""
    pts = []
    for s in segs:
        pts += bez(*s)
    return [P(x, y) for x, y in pts]


def layer():
    return Image.new("RGBA", (W * S, H * S), (0, 0, 0, 0))


def mask_of(poly):
    m = Image.new("L", (W * S, H * S), 0)
    ImageDraw.Draw(m).polygon(poly, fill=255)
    return m


def soft(img, r):
    return img.filter(ImageFilter.GaussianBlur(r * S))


def paint(base, color, mask, alpha=1.0):
    """Farbe durch eine (weiche) Maske auftragen."""
    col = Image.new("RGBA", base.size, color + (0,))
    a = np.asarray(mask, dtype=np.float32) * alpha
    col.putalpha(Image.fromarray(a.clip(0, 255).astype(np.uint8)))
    return Image.alpha_composite(base, col)


def clip(mask, clip_mask):
    a = np.asarray(mask, dtype=np.float32) * np.asarray(clip_mask, dtype=np.float32) / 255.0
    return Image.fromarray(a.astype(np.uint8))


def ellipse_mask(cx, cy, rx, ry, blur=0.0):
    m = Image.new("L", (W * S, H * S), 0)
    ImageDraw.Draw(m).ellipse([P(cx - rx, cy - ry), P(cx + rx, cy + ry)], fill=255)
    return soft(m, blur) if blur else m


def grad_mask(shape_mask, x0, y0, x1, y1, a0=1.0, a1=0.0):
    """Linearer Verlauf von (x0,y0) nach (x1,y1), beschnitten auf shape_mask."""
    yy, xx = np.mgrid[0:H * S, 0:W * S].astype(np.float32) / S
    dx, dy = x1 - x0, y1 - y0
    t = ((xx - x0) * dx + (yy - y0) * dy) / (dx * dx + dy * dy)
    t = t.clip(0, 1)
    a = (a0 + (a1 - a0) * t) * np.asarray(shape_mask, dtype=np.float32)
    return Image.fromarray(a.clip(0, 255).astype(np.uint8))


def strokes(img, curves, colors, width, blur=0.0, alpha=255):
    lay = layer()
    d = ImageDraw.Draw(lay)
    for pts, col in zip(curves, colors):
        d.line([P(x, y) for x, y in pts], fill=col + (alpha,), width=max(1, int(width * S)), joint="curve")
    if blur:
        lay = soft(lay, blur)
    return Image.alpha_composite(img, lay)


# ---------------------------------------------------------------------------
# Formen (Designkoordinaten 600 x 720)
# ---------------------------------------------------------------------------
CX = 300
FACE = path(
    ((300, 158), (366, 158), (398, 206), (398, 266)),     # Stirn rechts zur Schläfe
    ((398, 266), (399, 330), (384, 370), (356, 402)),     # Wange rechts
    ((356, 402), (334, 426), (316, 436), (300, 437)),     # Kinn rechts
    ((300, 437), (284, 436), (266, 426), (244, 402)),     # Kinn links
    ((244, 402), (216, 370), (201, 330), (202, 266)),     # Wange links
    ((202, 266), (202, 206), (234, 158), (300, 158)),     # Schläfe links zur Stirn
)
NECK = path(((272, 390), (274, 440), (268, 468), (240, 492)), ((240, 492), (290, 514), (316, 514), (360, 492)),
            ((360, 492), (332, 468), (326, 440), (328, 390)))
BODY = path(((262, 462), (200, 488), (120, 512), (78, 560)), ((78, 560), (40, 610), (30, 680), (24, 720)),
            ((24, 720), (200, 720), (400, 720), (576, 720)), ((576, 720), (570, 680), (560, 610), (522, 560)),
            ((522, 560), (480, 512), (400, 488), (338, 462)))
BLOUSE_V = path(((262, 494), (274, 540), (290, 590), (300, 612)), ((300, 612), (310, 590), (326, 540), (338, 494)),
                ((338, 494), (320, 506), (280, 506), (262, 494)))
LAPEL_L = path(((246, 480), (240, 540), (262, 610), (300, 660)), ((300, 660), (286, 600), (270, 545), (262, 492)),
               ((262, 492), (256, 489), (250, 485), (246, 480)))
LAPEL_R = [(2 * CX * S - x, y) for x, y in LAPEL_L]
HAIR_BACK = path(((300, 118), (400, 112), (452, 200), (446, 300)), ((446, 300), (442, 390), (462, 450), (440, 500)),
                 ((440, 500), (410, 512), (380, 500), (366, 470)), ((366, 470), (352, 430), (300, 440), (234, 470)),
                 ((234, 470), (220, 500), (190, 512), (160, 500)), ((160, 500), (138, 450), (158, 390), (154, 300)),
                 ((154, 300), (148, 200), (200, 112), (300, 118)))
# Scheitel links, Haar fällt über die Stirn nach rechts
HAIR_FRONT_L = path(((262, 124), (214, 134), (190, 200), (196, 290)), ((196, 290), (200, 350), (192, 410), (180, 460)),
                    ((180, 460), (168, 420), (166, 330), (172, 250)), ((172, 250), (180, 170), (214, 124), (262, 124)),
                    ((262, 124), (250, 160), (236, 196), (212, 246)), ((212, 246), (214, 200), (236, 150), (262, 124)))
# Seitenscheitel: das Haar fällt in einem weichen Bogen über die Stirn nach rechts
HAIR_FRONT_R = path(((258, 122), (346, 108), (424, 160), (430, 262)), ((430, 262), (436, 340), (426, 420), (418, 466)),
                    ((418, 466), (406, 400), (404, 320), (396, 270)), ((396, 270), (386, 236), (360, 214), (320, 210)),
                    ((320, 210), (290, 208), (258, 196), (240, 214)), ((240, 214), (244, 176), (250, 146), (258, 122)))


def hair_strands(region_mask, n, seed, origin, spread, length, curl, colors, width, alpha):
    rnd = random.Random(seed)
    curves = []
    cols = []
    for _ in range(n):
        ox = origin[0] + rnd.uniform(-spread[0], spread[0])
        oy = origin[1] + rnd.uniform(-spread[1], spread[1])
        ln = length * rnd.uniform(0.7, 1.15)
        side = 1 if ox > CX else -1
        cv = curl * rnd.uniform(0.6, 1.3) * side
        p0 = (ox, oy)
        p1 = (ox + cv * 0.4, oy + ln * 0.3)
        p2 = (ox + cv, oy + ln * 0.7)
        p3 = (ox + cv * 0.7, oy + ln)
        curves.append(bez(p0, p1, p2, p3, 24))
        cols.append(rnd.choice(colors))
    lay = strokes(layer(), curves, cols, width, blur=0.35, alpha=alpha)
    a = np.asarray(lay, dtype=np.float32)
    a[..., 3] *= np.asarray(region_mask, dtype=np.float32) / 255.0
    return Image.fromarray(a.astype(np.uint8))


def build(mouth_open=0.0, eyes_closed=False):
    img = layer()
    # Haare hinten
    hb = mask_of(HAIR_BACK)
    img = paint(img, HAIR_DARK, hb)
    img = Image.alpha_composite(img, hair_strands(hb, 260, 1, (300, 160), (130, 40), 330, 30, [HAIR, HAIR_DARK, HAIR_LIGHT], 2.2, 150))

    # Körper: Blazer mit Licht von links oben
    body = mask_of(BODY)
    img = paint(img, BLAZER, body)
    img = paint(img, BLAZER_LIGHT, grad_mask(soft(body, 6), 80, 520, 320, 700, 0.55, 0.0))
    img = paint(img, BLAZER_DARK, grad_mask(soft(body, 6), 540, 560, 360, 700, 0.6, 0.0))
    # Falten an den Armen
    img = strokes(img, [bez((110, 560), (100, 610), (96, 660), (92, 720)), bez((490, 560), (500, 610), (504, 660), (508, 720))],
                  [BLAZER_DARK, BLAZER_DARK], 6, blur=4, alpha=160)
    # Hals mit Schatten unter dem Kinn
    neck = mask_of(NECK)
    img = paint(img, SKIN_DARK, neck)
    img = paint(img, SKIN, grad_mask(soft(neck, 4), 300, 520, 300, 430, 0.9, 0.2))
    # Bluse
    bl = mask_of(BLOUSE_V)
    img = paint(img, BLOUSE, bl)
    img = paint(img, (190, 198, 210), grad_mask(soft(bl, 3), 300, 480, 300, 610, 0.0, 0.5))
    img = paint(img, (120, 80, 70), clip(soft(ellipse_mask(300, 470, 60, 22), 10), neck), 0.45)
    # Revers
    for lap in (LAPEL_L, LAPEL_R):
        lm = mask_of(lap)
        img = paint(img, BLAZER_DARK, lm)
        img = paint(img, BLAZER_LIGHT, grad_mask(soft(lm, 2), 250, 480, 290, 640, 0.5, 0.0))
    # Kette
    chain = bez((262, 488), (275, 540), (325, 540), (338, 488), 60)
    img = strokes(img, [chain], [(214, 178, 96)], 1.6, blur=0.3)
    d = ImageDraw.Draw(img)
    d.ellipse([P(296, 528), P(304, 538)], fill=(226, 190, 104, 255))

    # Gesicht
    face = mask_of(FACE)
    face_soft = soft(face, 1.2)
    img = paint(img, SKIN, face_soft)
    # Rundung: Ränder dunkler, Mitte heller
    yy, xx = np.mgrid[0:H * S, 0:W * S].astype(np.float32) / S
    r = np.sqrt(((xx - 300) / 95) ** 2 + ((yy - 300) / 140) ** 2)
    edge = (np.clip((r - 0.55) / 0.5, 0, 1) ** 1.6) * np.asarray(face_soft, dtype=np.float32)
    img = paint(img, SKIN_DARK, Image.fromarray(edge.astype(np.uint8)), 0.85)
    img = paint(img, SKIN_LIGHT, clip(soft(ellipse_mask(300, 225, 55, 40), 18), face), 0.55)   # Stirn
    img = paint(img, SKIN_LIGHT, clip(soft(ellipse_mask(302, 330, 8, 30), 6), face), 0.25)    # Nasenrücken
    img = paint(img, (226, 132, 122), clip(soft(ellipse_mask(250, 342, 26, 18), 14), face), 0.45)  # Wangen
    img = paint(img, (226, 132, 122), clip(soft(ellipse_mask(350, 342, 26, 18), 14), face), 0.45)
    # Augenhöhlen
    for ex in (258, 342):
        img = paint(img, SKIN_DARK, clip(soft(ellipse_mask(ex, 284, 30, 16), 9), face), 0.55)
    # Haaransatz-Schatten
    img = paint(img, (120, 80, 60), clip(soft(mask_of(HAIR_FRONT_R), 8), face), 0.5)
    img = paint(img, (120, 80, 60), clip(soft(mask_of(HAIR_FRONT_L), 8), face), 0.5)

    # Augenbrauen: viele feine Härchen
    rnd = random.Random(7)
    brows = []
    cols = []
    for side in (-1, 1):
        for i in range(110):
            t = i / 109
            x = 300 + side * (18 + 46 * t)
            y = 258 - 8 * math.sin(t * math.pi * 0.9) + 2 * t
            ln = 6 - 3 * t
            brows.append([(x + rnd.uniform(-1, 1), y + rnd.uniform(-1.5, 1.5)), (x + side * ln, y - 2 + rnd.uniform(-1, 1))])
            cols.append(rnd.choice([HAIR, HAIR_DARK, HAIR_LIGHT]))
    img = strokes(img, brows, cols, 1.7, blur=0.35, alpha=230)

    # Augen
    for side in (-1, 1):
        ex = 300 + side * 42
        ey = 286
        if eyes_closed:
            lid = bez((ex - 22, ey), (ex - 10, ey + 7), (ex + 10, ey + 7), (ex + 22, ey), 30)
            img = paint(img, SKIN_DARK, clip(soft(ellipse_mask(ex, ey - 2, 22, 9), 3), face), 0.5)
            img = strokes(img, [lid], [HAIR_DARK], 2.6, blur=0.4)
            continue
        white = path(((ex - 22, ey + 1), (ex - 12, ey - 12), (ex + 12, ey - 12), (ex + 22, ey - 1)),
                     ((ex + 22, ey - 1), (ex + 12, ey + 9), (ex - 12, ey + 9), (ex - 22, ey + 1)))
        wm = mask_of(white)
        img = paint(img, (238, 232, 228), wm)
        img = paint(img, (190, 170, 165), grad_mask(wm, ex, ey - 12, ex, ey + 4, 0.7, 0.0))
        # Iris mit dunklem Rand, Pupille, Lichtpunkt
        ix = ex + side * -2
        iris = clip(ellipse_mask(ix, ey - 1, 10, 10), wm)
        img = paint(img, (92, 62, 40), iris)
        img = paint(img, (150, 108, 64), clip(ellipse_mask(ix, ey + 2, 6, 6, 1.5), wm), 0.8)
        img = paint(img, (30, 20, 14), clip(soft(ellipse_mask(ix, ey - 1, 10.5, 10.5), 0.4), wm), 0.0)
        ring = Image.fromarray((np.asarray(iris, dtype=np.float32) - np.asarray(ellipse_mask(ix, ey - 1, 8.5, 8.5), dtype=np.float32)).clip(0, 255).astype(np.uint8))
        img = paint(img, (40, 26, 18), ring, 0.8)
        img = paint(img, (12, 8, 6), clip(ellipse_mask(ix, ey - 1, 4.2, 4.2), wm))
        img = paint(img, (255, 255, 255), clip(ellipse_mask(ix + 3, ey - 5, 2.2, 2.2), wm), 0.95)
        # Oberlid, Wimpern, Lidfalte, Unterlid
        upper = bez((ex - 23, ey + 1), (ex - 12, ey - 13), (ex + 12, ey - 13), (ex + 23, ey - 1), 30)
        img = strokes(img, [upper], [HAIR_DARK], 2.8, blur=0.3)
        lashes = []
        for k in range(12):
            t = (k + 1) / 13
            x, y = bez((ex - 23, ey + 1), (ex - 12, ey - 13), (ex + 12, ey - 13), (ex + 23, ey - 1), 12)[int(t * 12)]
            lashes.append([(x, y), (x + side * (2 + 4 * t) - side * 2, y - 5)])
        img = strokes(img, lashes, [HAIR_DARK] * len(lashes), 1.2, blur=0.2)
        crease = bez((ex - 20, ey - 8), (ex - 10, ey - 20), (ex + 12, ey - 20), (ex + 22, ey - 8), 30)
        img = strokes(img, [crease], [SKIN_DARK], 1.6, blur=0.8, alpha=200)
        lower = bez((ex - 20, ey + 3), (ex - 10, ey + 10), (ex + 10, ey + 10), (ex + 20, ey + 1), 30)
        img = strokes(img, [lower], [SKIN_DARK], 1.4, blur=0.6, alpha=170)

    # Nase: Schatten seitlich und unten, Nasenlöcher
    img = paint(img, SKIN_DARK, clip(soft(mask_of(path(((290, 296), (284, 320), (278, 345), (282, 360)), ((282, 360), (288, 356), (292, 330), (296, 298)))), 4), face), 0.4)
    img = paint(img, SKIN_DARK, clip(soft(ellipse_mask(300, 364, 18, 6), 3), face), 0.6)
    for nx in (290, 310):
        img = paint(img, (120, 70, 58), clip(soft(ellipse_mask(nx, 361, 4.5, 2.6), 1), face), 0.8)
    img = paint(img, SKIN_LIGHT, clip(soft(ellipse_mask(302, 352, 6, 5), 2), face), 0.7)

    # Mund
    my = 392
    op = mouth_open
    if op > 0:
        inner = path(((276, my), (288, my - 2), (312, my - 2), (324, my)),
                     ((324, my), (314, my + 6 + 14 * op), (286, my + 6 + 14 * op), (276, my)))
        img = paint(img, (70, 24, 28), mask_of(inner))
        img = paint(img, (240, 236, 230), clip(ellipse_mask(300, my + 1, 16, 3 + 1.5 * op), mask_of(inner)), 0.9)  # Zähne
    upper = path(((272, my), (284, my - 10), (294, my - 8), (300, my - 5)), ((300, my - 5), (306, my - 8), (316, my - 10), (328, my)),
                 ((328, my), (314, my + 1), (286, my + 1), (272, my)))
    img = paint(img, (178, 86, 90), soft(mask_of(upper), 0.6))
    ly = my + 2 + 14 * op
    lower = path(((274, ly - 1), (288, ly + 1), (312, ly + 1), (326, ly - 1)),
                 ((326, ly - 1), (318, ly + 14), (282, ly + 14), (274, ly - 1)))
    lm = soft(mask_of(lower), 0.6)
    img = paint(img, (196, 100, 104), lm)
    img = paint(img, (236, 170, 170), clip(soft(ellipse_mask(300, ly + 6, 10, 3), 2), lm), 0.6)
    img = strokes(img, [bez((272, my), (288, my + 2), (312, my + 2), (328, my), 30)], [(110, 50, 52)], 1.6, blur=0.5)
    img = paint(img, SKIN_DARK, clip(soft(ellipse_mask(300, ly + 22, 16, 5), 4), face), 0.4)   # unter der Lippe

    # Ohrringe
    for ex in (206, 394):
        d = ImageDraw.Draw(img)
        d.ellipse([P(ex - 5, 340), P(ex + 5, 350)], fill=(226, 190, 104, 255))
        d.ellipse([P(ex - 2, 341), P(ex + 1, 344)], fill=(255, 240, 200, 255))

    # Haare vorne mit Strähnen und Glanz
    for poly, seed, org in ((HAIR_FRONT_R, 3, (300, 140)), (HAIR_FRONT_L, 5, (230, 140))):
        hm = soft(mask_of(poly), 0.8)
        img = paint(img, HAIR, hm)
        img = Image.alpha_composite(img, hair_strands(hm, 320, seed, org, (70, 20), 320, 50, [HAIR, HAIR_DARK, HAIR_LIGHT, (140, 96, 66)], 1.8, 170))
        img = paint(img, (150, 108, 78), clip(soft(ellipse_mask(320, 168, 60, 16), 10), hm), 0.55)
    return img.resize((W, H), Image.LANCZOS)


def main():
    os.makedirs(OUT, exist_ok=True)
    frames = {"anchor_base": build(), "anchor_mouth1": build(0.45), "anchor_mouth2": build(1.0), "anchor_blink": build(eyes_closed=True)}
    for name, im in frames.items():
        im.save(os.path.join(OUT, name + ".png"), optimize=True)
        print(name, im.size)


if __name__ == "__main__":
    main()
