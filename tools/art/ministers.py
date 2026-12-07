"""Zeichnet die Porträts der Ministerinnen und Minister (eigene Grafik, keine fremden Bilder).

Gleiche Technik wie die Nachrichtensprecherin (tools/art/news_anchor.py): Formen in vierfacher Auflösung,
weiche Schatten, am Ende verkleinert. Jede Figur hat eigene Haut, Haare, Frisur, Kleidung und Details
(Brille, Bart, Krawatte). Je Figur vier Bilder: Grundbild, Mund halb und ganz offen, Augen zu.

Ausgabe: assets/images/ministers/<id>_{base,mouth1,mouth2,blink}.png
Aufruf: python3 tools/art/ministers.py [id ...]
"""
import math
import os
import random
import sys

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(__file__))
import news_anchor as na  # noqa: E402
from news_anchor import (P, bez, path, layer, mask_of, soft, paint, clip, ellipse_mask, grad_mask, strokes,  # noqa: E402
                         hair_strands, FACE, NECK, BODY, LAPEL_L, LAPEL_R, HAIR_BACK, HAIR_FRONT_L, HAIR_FRONT_R, W, H, S, CX)

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "images", "ministers")


def shade(c, f):
    return tuple(max(0, min(255, int(v * f))) for v in c)


# Hauttöne (mittel, dunkel, hell)
SKINS = {
    "light": ((236, 196, 170), (200, 146, 120), (248, 220, 200)),
    "medium": ((214, 164, 128), (172, 120, 88), (232, 190, 156)),
    "olive": ((200, 152, 112), (156, 108, 76), (222, 178, 140)),
    "dark": ((140, 94, 66), (98, 62, 42), (170, 122, 90)),
}
HAIRS = {
    "brown": ((88, 58, 40), (52, 34, 24), (130, 92, 64)),
    "dark": ((40, 30, 26), (20, 15, 12), (78, 62, 54)),
    "blond": ((196, 160, 100), (150, 116, 66), (226, 198, 140)),
    "grey": ((150, 148, 146), (104, 102, 100), (200, 198, 196)),
    "auburn": ((138, 64, 38), (92, 40, 24), (180, 100, 62)),
    "black": ((24, 22, 24), (8, 8, 10), (60, 58, 64)),
}

# Figuren: Geschlecht, Haut, Haar, Frisur, Anzug, Hemd/Bluse, Krawatte, Brille, Bart, Augenfarbe
PEOPLE = {
    "w1": dict(sex="f", skin="light", hair="blond", style="bob", suit=(150, 38, 52), shirt=(240, 236, 232), glasses=False, eyes=(70, 110, 150)),
    "w2": dict(sex="f", skin="light", hair="grey", style="short_f", suit=(30, 84, 72), shirt=(236, 240, 238), glasses=True, eyes=(92, 62, 40)),
    "w3": dict(sex="f", skin="dark", hair="black", style="long", suit=(96, 40, 92), shirt=(246, 236, 222), glasses=False, eyes=(60, 40, 26)),
    "w4": dict(sex="f", skin="medium", hair="auburn", style="bob", suit=(120, 126, 138), shirt=(30, 40, 56), glasses=False, eyes=(80, 100, 60)),
    "m1": dict(sex="m", skin="light", hair="brown", style="short_m", suit=(26, 40, 70), shirt=(236, 240, 246), tie=(150, 30, 40), glasses=False, beard=False, eyes=(70, 100, 140)),
    "m2": dict(sex="m", skin="light", hair="grey", style="receding", suit=(54, 56, 62), shirt=(226, 234, 246), tie=(40, 80, 150), glasses=True, beard=False, eyes=(92, 62, 40)),
    "m3": dict(sex="m", skin="olive", hair="dark", style="short_m", suit=(36, 36, 40), shirt=(240, 240, 240), tie=(70, 110, 80), glasses=False, beard=True, eyes=(70, 46, 30)),
    "m4": dict(sex="m", skin="dark", hair="black", style="buzz", suit=(40, 52, 84), shirt=(244, 244, 244), tie=(180, 140, 60), glasses=True, beard=False, eyes=(50, 34, 22)),
}


def squash(segs, y0, f):
    """Haar kürzen: alles unterhalb von y0 wird um den Faktor f gestaucht."""
    out = []
    for s in segs:
        out.append(tuple((x, y if y <= y0 else y0 + (y - y0) * f) for x, y in s))
    return out


def raw(segs):
    pts = []
    for s in segs:
        pts += bez(*s)
    return [P(x, y) for x, y in pts]


# Haar-Grundformen als Bezier-Stücke (Designkoordinaten), aus der Sprecherin abgeleitet
BACK_SEGS = [((300, 118), (400, 112), (452, 200), (446, 300)), ((446, 300), (442, 390), (462, 450), (440, 500)),
             ((440, 500), (410, 512), (380, 500), (366, 470)), ((366, 470), (352, 430), (300, 440), (234, 470)),
             ((234, 470), (220, 500), (190, 512), (160, 500)), ((160, 500), (138, 450), (158, 390), (154, 300)),
             ((154, 300), (148, 200), (200, 112), (300, 118))]
FRONT_L_SEGS = [((262, 124), (214, 134), (190, 200), (196, 290)), ((196, 290), (200, 350), (192, 410), (180, 460)),
                ((180, 460), (168, 420), (166, 330), (172, 250)), ((172, 250), (180, 170), (214, 124), (262, 124)),
                ((262, 124), (250, 160), (236, 196), (212, 246)), ((212, 246), (214, 200), (236, 150), (262, 124))]
FRONT_R_SEGS = [((258, 122), (346, 108), (424, 160), (430, 262)), ((430, 262), (436, 340), (426, 420), (418, 466)),
                ((418, 466), (406, 400), (404, 320), (396, 270)), ((396, 270), (386, 236), (360, 214), (320, 210)),
                ((320, 210), (290, 208), (258, 196), (240, 214)), ((240, 214), (244, 176), (250, 146), (258, 122))]

# Männerfrisur: Kappe aus Außenlinie (Schädel) und Haaransatz
CAP_OUT = [((206, 300), (192, 220), (214, 128), (300, 120)), ((300, 120), (386, 128), (408, 220), (394, 300))]
CAP_LINE_SHORT = [((394, 300), (392, 262), (390, 236), (378, 214)), ((378, 214), (350, 190), (290, 196), (250, 192)),
                  ((250, 192), (222, 204), (208, 240), (206, 300))]
CAP_LINE_BUZZ = [((394, 280), (394, 240), (386, 196), (350, 182)), ((350, 182), (320, 176), (280, 176), (250, 182)),
                 ((250, 182), (214, 196), (206, 240), (206, 280))]
# Geheimratsecken: nur Seiten und Hinterkopf
SIDE_L = [((200, 336), (186, 290), (186, 230), (214, 172)), ((214, 172), (220, 168), (228, 168), (232, 174)),
          ((232, 174), (214, 214), (210, 270), (218, 336)), ((218, 336), (212, 340), (204, 340), (200, 336))]
SIDE_R = [tuple((2 * CX - x, y) for x, y in s) for s in SIDE_L]


def neck_shape(male):
    """Natürlicher Hals: breiter als früher (wirkte zu dünn und zu lang)."""
    w = 50 if male else 42
    return path(((300 - w, 380), (300 - w + 2, 432), (300 - w - 2, 462), (300 - w - 26, 490)),
                ((300 - w - 26, 490), (280, 512), (320, 512), (300 + w + 26, 490)),
                ((300 + w + 26, 490), (300 + w + 2, 462), (300 + w - 2, 432), (300 + w, 380)))


def body_shape(male):
    """Schultern: flach abfallend wie bei einem echten Sakko, statt runder Ballonform."""
    sh = 112 if male else 128      # x der Schulterspitze links
    return path(((246, 470), (200, 486), (160, 496), (sh, 508)),
                ((sh, 508), (84, 516), (66, 552), (60, 600)),
                ((60, 600), (56, 650), (52, 690), (50, 720)),
                ((50, 720), (200, 720), (400, 720), (550, 720)),
                ((550, 720), (548, 690), (544, 650), (540, 600)),
                ((540, 600), (534, 552), (516, 516), (600 - sh, 508)),
                ((600 - sh, 508), (440, 496), (400, 486), (354, 470)))


def lighting(img, face, SKIN_DARK, SKIN_LIGHT, male):
    """Licht von links oben: rechte Gesichtshälfte im Schatten, Wangenknochen, Kieferlinie, Schläfen."""
    yy, xx = np.mgrid[0:H * S, 0:W * S].astype(np.float32) / S
    fa = np.asarray(face, dtype=np.float32) / 255.0
    # weicher Verlauf von hell (links) nach dunkel (rechts)
    side = np.clip((xx - 285) / 115, 0, 1) ** 1.3
    img = paint(img, SKIN_DARK, Image.fromarray((side * fa * 255 * 0.42).astype(np.uint8)))
    lit = np.clip((300 - xx) / 110, 0, 1) * np.clip(1 - np.abs(yy - 290) / 140, 0, 1)
    img = paint(img, SKIN_LIGHT, Image.fromarray((lit * fa * 255 * 0.28).astype(np.uint8)))
    # Wangenknochen und Kiefer
    for cx_, a in ((236, 0.18), (366, 0.32)):
        img = paint(img, SKIN_DARK, clip(soft(ellipse_mask(cx_, 372, 16, 34), 16), face), a)
    jaw = 1 - np.asarray(soft(ellipse_mask(300, 318, 92, 104), 22), dtype=np.float32) / 255.0
    img = paint(img, SKIN_DARK, Image.fromarray((jaw * fa * 255 * (0.35 if male else 0.25)).astype(np.uint8)))
    # Schläfen
    for cx_ in (212, 388):
        img = paint(img, SKIN_DARK, clip(soft(ellipse_mask(cx_, 250, 16, 40), 14), face), 0.25)
    # feine Hautstruktur
    rnd = np.random.default_rng(11)
    noise = rnd.normal(0, 1, (H * S // 4, W * S // 4)).astype(np.float32)
    noise = np.asarray(Image.fromarray(((noise * 18) + 128).clip(0, 255).astype(np.uint8)).resize((W * S, H * S), Image.BILINEAR), dtype=np.float32)
    dark = np.clip((128 - noise) / 40, 0, 1) * fa
    img = paint(img, SKIN_DARK, Image.fromarray((dark * 255 * 0.12).astype(np.uint8)))
    return img


def nose(img, face, SKIN_DARK, SKIN_LIGHT, male):
    """Nase mit Schattenseite, Lichtkante auf dem Rücken und Nasenflügeln."""
    w = 1.12 if male else 1.0
    ridge_shadow = path(((306, 290), (312, 318), (316, 340), (318, 356)), ((318, 356), (312, 352), (306, 330), (300, 292)))
    img = paint(img, SKIN_DARK, clip(soft(mask_of(ridge_shadow), 5), face), 0.8)
    img = paint(img, SKIN_LIGHT, clip(soft(mask_of(path(((296, 300), (294, 326), (294, 344), (298, 354)), ((298, 354), (300, 344), (300, 326), (300, 300)))), 3), face), 0.55)
    # Nasenspitze, Flügel, Schatten darunter
    img = paint(img, SKIN_DARK, clip(soft(ellipse_mask(302, 369, 22 * w, 7), 4), face), 0.75)
    for nx, a in ((300 - 17 * w, 0.45), (300 + 17 * w, 0.75)):
        img = paint(img, SKIN_DARK, clip(soft(ellipse_mask(nx, 358, 7 * w, 9), 3), face), a)
    for nx in (300 - 8 * w, 300 + 8 * w):
        img = paint(img, shade(SKIN_DARK, 0.55), clip(soft(ellipse_mask(nx, 364, 4.5 * w, 2.4), 1), face), 0.85)
    img = paint(img, SKIN_LIGHT, clip(soft(ellipse_mask(298, 352, 7, 6), 3), face), 0.6)
    # Nasolabialfalten, angedeutet
    for side, a in ((-1, 0.18), (1, 0.28)):
        img = strokes(img, [bez((300 + side * 24, 362), (300 + side * 34, 376), (300 + side * 36, 392), (300 + side * 34, 402), 20)],
                      [SKIN_DARK], 3.0, blur=3.0, alpha=int(255 * a))
    return img


def build(pp, mouth_open=0.0, eyes_closed=False):
    SKIN, SKIN_DARK, SKIN_LIGHT = SKINS[pp["skin"]]
    HAIR, HAIR_DARK, HAIR_LIGHT = HAIRS[pp["hair"]]
    suit = pp["suit"]
    suit_dark, suit_light = shade(suit, 0.6), shade(suit, 1.45)
    male = pp["sex"] == "m"
    style = pp["style"]
    seed = sum(ord(ch) for ch in pp.get("_id", "x"))
    img = layer()

    # Haare hinten (nur lange Frisuren)
    if style in ("long", "bob", "short_f"):
        segs = BACK_SEGS if style == "long" else squash(BACK_SEGS, 300, 0.42 if style == "bob" else 0.08)
        hb = mask_of(raw(segs))
        img = paint(img, HAIR_DARK, hb)
        img = Image.alpha_composite(img, hair_strands(hb, 240, seed, (300, 160), (130, 40), 330 if style == "long" else 200, 30,
                                                     [HAIR, HAIR_DARK, HAIR_LIGHT], 2.2, 150))

    # Körper
    body = mask_of(body_shape(male))
    img = paint(img, suit, body)
    img = paint(img, suit_light, grad_mask(clip(soft(body, 6), body), 90, 510, 300, 700, 0.35, 0.0))
    img = paint(img, suit_dark, grad_mask(clip(soft(body, 6), body), 560, 540, 340, 700, 0.65, 0.0))
    # Ärmelnähte und Falten
    img = strokes(img, [bez((118, 512), (108, 580), (106, 650), (104, 720)), bez((482, 512), (492, 580), (494, 650), (496, 720))],
                  [suit_dark, suit_dark], 5, blur=3, alpha=150)
    img = strokes(img, [bez((150, 600), (180, 610), (210, 640), (226, 690)), bez((450, 600), (420, 612), (392, 640), (378, 690))],
                  [suit_dark, suit_dark], 6, blur=6, alpha=90)
    # Stoffstruktur
    rnd_s = np.random.default_rng(seed)
    tex = rnd_s.normal(0, 1, (H * S // 2, W * S // 2)).astype(np.float32)
    tex = np.asarray(Image.fromarray(((tex * 20) + 128).clip(0, 255).astype(np.uint8)).resize((W * S, H * S), Image.BILINEAR), dtype=np.float32)
    ba = np.asarray(body, dtype=np.float32) / 255.0
    img = paint(img, suit_dark, Image.fromarray((np.clip((128 - tex) / 50, 0, 1) * ba * 255 * 0.25).astype(np.uint8)))
    # Ohren (bei Männern und kurzen Frisuren sichtbar)
    if male or style == "short_f":
        for side in (-1, 1):
            ex = 300 + side * 100
            em = ellipse_mask(ex, 318, 13, 28)
            img = paint(img, SKIN_DARK, soft(em, 0.6))
            img = paint(img, SKIN, clip(soft(ellipse_mask(ex + side * 2, 314, 8, 20), 2), em), 0.9)
    # Hals
    neck = mask_of(neck_shape(male))
    img = paint(img, SKIN_DARK, neck)
    img = paint(img, SKIN, grad_mask(clip(soft(neck, 4), neck), 300, 520, 300, 430, 0.9, 0.2))
    img = paint(img, SKIN_DARK, grad_mask(clip(soft(neck, 6), neck), 360, 440, 300, 440, 0.5, 0.0))
    if male:
        img = paint(img, SKIN_DARK, clip(soft(ellipse_mask(304, 452, 10, 16), 8), neck), 0.3)   # Adamsapfel-Schatten
    # Hemd / Bluse
    v = path(((258, 490), (272, 540), (290, 590), (300, 640)), ((300, 640), (310, 590), (328, 540), (342, 490)),
             ((342, 490), (320, 504), (280, 504), (258, 490)))
    bl = mask_of(v)
    img = paint(img, pp["shirt"], bl)
    img = paint(img, shade(pp["shirt"], 0.8), grad_mask(soft(bl, 3), 300, 480, 300, 630, 0.0, 0.5))
    img = paint(img, shade(SKIN_DARK, 0.7), clip(soft(ellipse_mask(300, 470, 60, 22), 10), neck), 0.45)
    if male:
        # Hemdkragen und Krawatte
        for side in (-1, 1):
            col = path(((300, 498), (300 + side * 22, 486), (300 + side * 40, 476), (300 + side * 46, 486)),
                       ((300 + side * 46, 486), (300 + side * 40, 506), (300 + side * 24, 522), (300 + side * 8, 528)),
                       ((300 + side * 8, 528), (302, 516), (300, 506), (300, 498)))
            cm = mask_of(col)
            img = paint(img, pp["shirt"], cm)
            img = strokes(img, [bez((300, 498), (300 + side * 20, 488), (300 + side * 38, 478), (300 + side * 46, 486), 20)],
                          [shade(pp["shirt"], 0.7)], 1.4, blur=0.4)
        tie = pp["tie"]
        knot = path(((288, 502), (300, 498), (312, 502), (308, 524)), ((308, 524), (300, 528), (292, 526), (288, 502)))
        blade = path(((292, 524), (300, 528), (308, 524), (318, 610)), ((318, 610), (310, 640), (290, 640), (282, 610)),
                     ((282, 610), (286, 580), (290, 550), (292, 524)))
        bm = mask_of(blade)
        img = paint(img, tie, bm)
        img = paint(img, shade(tie, 1.35), grad_mask(soft(bm, 2), 286, 530, 316, 620, 0.5, 0.0))
        km = mask_of(knot)
        img = paint(img, shade(tie, 0.8), km)
        img = paint(img, shade(tie, 1.2), clip(soft(ellipse_mask(296, 508, 6, 6), 3), km), 0.5)
    # Revers
    for lap in (LAPEL_L, LAPEL_R):
        lm = mask_of(lap)
        img = paint(img, suit_dark, lm)
        img = paint(img, suit_light, grad_mask(soft(lm, 2), 250, 480, 290, 640, 0.45, 0.0))
    if not male:
        chain = bez((262, 488), (275, 540), (325, 540), (338, 488), 60)
        img = strokes(img, [chain], [(214, 178, 96)], 1.6, blur=0.3)

    # Gesicht (Männer etwas breiteres Kinn)
    face_poly = FACE
    face = mask_of(face_poly)
    if male:
        face = Image.fromarray(np.maximum(np.asarray(face), np.asarray(ellipse_mask(300, 392, 66, 42))))
    face_soft = soft(face, 1.2)
    img = paint(img, SKIN, face_soft)
    yy, xx = np.mgrid[0:H * S, 0:W * S].astype(np.float32) / S
    r = np.sqrt(((xx - 300) / 95) ** 2 + ((yy - 300) / 140) ** 2)
    edge = (np.clip((r - 0.55) / 0.5, 0, 1) ** 1.6) * np.asarray(face_soft, dtype=np.float32)
    img = paint(img, SKIN_DARK, Image.fromarray(edge.astype(np.uint8)), 0.85)
    img = paint(img, SKIN_LIGHT, clip(soft(ellipse_mask(300, 225, 55, 40), 18), face), 0.55)
    img = paint(img, SKIN_LIGHT, clip(soft(ellipse_mask(302, 330, 8, 30), 6), face), 0.25)
    img = lighting(img, face, SKIN_DARK, SKIN_LIGHT, male)
    blush = shade(SKIN_DARK, 1.15) if male else (226, 132, 122)
    for bx in (250, 350):
        img = paint(img, blush, clip(soft(ellipse_mask(bx, 342, 26, 18), 14), face), 0.3 if male else 0.4)
    for ex in (258, 342):
        img = paint(img, SKIN_DARK, clip(soft(ellipse_mask(ex, 284, 30, 16), 9), face), 0.55)
    # Falten bei grauem Haar
    if pp["hair"] == "grey":
        for side in (-1, 1):
            img = strokes(img, [bez((300 + side * 30, 352), (300 + side * 44, 372), (300 + side * 46, 392), (300 + side * 40, 404), 20)],
                          [SKIN_DARK], 1.6, blur=1.2, alpha=150)
        img = strokes(img, [bez((262, 214), (285, 208), (315, 208), (338, 214), 20)], [SKIN_DARK], 1.2, blur=1.0, alpha=110)
    # Bart (Dreitagebart)
    if pp.get("beard"):
        bm = clip(soft(ellipse_mask(300, 400, 92, 58), 8), face)
        bm = Image.fromarray((np.asarray(bm, dtype=np.float32) * (1 - np.asarray(soft(ellipse_mask(300, 300, 110, 62), 10), dtype=np.float32) / 255.0)).astype(np.uint8))
        img = paint(img, HAIR_DARK, bm, 0.55)
        rnd = random.Random(seed + 3)
        dots = []
        for _ in range(1600):
            x = rnd.uniform(214, 386)
            y = rnd.uniform(350, 446)
            dots.append([(x, y), (x + rnd.uniform(-1, 1), y + 1.6)])
        st = strokes(layer(), dots, [HAIR_DARK] * len(dots), 1.0, blur=0.2, alpha=170)
        a = np.asarray(st, dtype=np.float32)
        a[..., 3] *= np.asarray(bm, dtype=np.float32) / 255.0
        img = Image.alpha_composite(img, Image.fromarray(a.astype(np.uint8)))

    # Augenbrauen
    rnd = random.Random(7 + seed)
    brows, cols = [], []
    thick = 1.25 if male else 1.0
    for side in (-1, 1):
        for i in range(140 if male else 110):
            t = i / 109
            t = min(t, 1.0)
            x = 300 + side * (18 + 46 * t)
            y = 258 - (5 if male else 8) * math.sin(t * math.pi * 0.9) + 2 * t
            ln = (6 - 3 * t) * thick
            brows.append([(x + rnd.uniform(-1, 1), y + rnd.uniform(-1.5, 1.5) * thick), (x + side * ln, y - 2 + rnd.uniform(-1, 1))])
            cols.append(rnd.choice([HAIR, HAIR_DARK, HAIR_LIGHT] if pp["hair"] != "grey" else [HAIR_DARK, HAIR]))
    img = strokes(img, brows, cols, 1.9 if male else 1.7, blur=0.35, alpha=230)

    # Augen
    iris_col = pp["eyes"]
    for side in (-1, 1):
        ex = 300 + side * 42
        ey = 286
        if eyes_closed:
            lid = bez((ex - 22, ey), (ex - 10, ey + 7), (ex + 10, ey + 7), (ex + 22, ey), 30)
            img = paint(img, SKIN_DARK, clip(soft(ellipse_mask(ex, ey - 2, 22, 9), 3), face), 0.5)
            img = strokes(img, [lid], [shade(HAIR_DARK, 0.8)], 2.6, blur=0.4)
            continue
        white = path(((ex - 22, ey + 1), (ex - 12, ey - 11), (ex + 12, ey - 11), (ex + 22, ey - 1)),
                     ((ex + 22, ey - 1), (ex + 12, ey + 8), (ex - 12, ey + 8), (ex - 22, ey + 1)))
        wm = mask_of(white)
        img = paint(img, (228, 218, 212), wm)
        img = paint(img, (170, 145, 138), grad_mask(wm, ex, ey - 12, ex, ey + 6, 0.8, 0.0))
        ix = ex + side * -2
        iris = clip(ellipse_mask(ix, ey - 1, 10, 10), wm)
        img = paint(img, iris_col, iris)
        img = paint(img, shade(iris_col, 1.5), clip(ellipse_mask(ix, ey + 2, 6, 6, 1.5), wm), 0.8)
        ring = Image.fromarray((np.asarray(iris, dtype=np.float32) - np.asarray(ellipse_mask(ix, ey - 1, 8.5, 8.5), dtype=np.float32)).clip(0, 255).astype(np.uint8))
        img = paint(img, shade(iris_col, 0.45), ring, 0.8)
        img = paint(img, (12, 8, 6), clip(ellipse_mask(ix, ey - 1, 4.2, 4.2), wm))
        img = paint(img, (255, 255, 255), clip(ellipse_mask(ix + 3, ey - 5, 2.2, 2.2), wm), 0.95)
        upper = bez((ex - 23, ey + 1), (ex - 12, ey - 12), (ex + 12, ey - 12), (ex + 23, ey - 1), 30)
        img = strokes(img, [upper], [(34, 22, 16)], 2.6 if male else 2.8, blur=0.3)
        if not male:
            lashes = []
            for k in range(12):
                t = (k + 1) / 13
                x, y = bez((ex - 23, ey + 1), (ex - 12, ey - 12), (ex + 12, ey - 12), (ex + 23, ey - 1), 12)[int(t * 12)]
                lashes.append([(x, y), (x + side * (2 + 4 * t) - side * 2, y - 5)])
            img = strokes(img, lashes, [(34, 22, 16)] * len(lashes), 1.2, blur=0.2)
        crease = bez((ex - 20, ey - 8), (ex - 10, ey - 20), (ex + 12, ey - 20), (ex + 22, ey - 8), 30)
        img = strokes(img, [crease], [SKIN_DARK], 1.6, blur=0.8, alpha=200)
        lower = bez((ex - 20, ey + 3), (ex - 10, ey + 10), (ex + 10, ey + 10), (ex + 20, ey + 1), 30)
        img = strokes(img, [lower], [SKIN_DARK], 1.4, blur=0.6, alpha=170)

    # Nase
    img = nose(img, face, SKIN_DARK, SKIN_LIGHT, male)

    # Mund
    my = 394
    op = mouth_open
    lip_up = shade(SKIN_DARK, 0.92) if male else (178, 86, 90)
    lip_lo = shade(SKIN_DARK, 1.05) if male else (196, 100, 104)
    if op > 0:
        inner = path(((270, my), (286, my - 2), (314, my - 2), (330, my)),
                     ((330, my), (314, my + 6 + 14 * op), (286, my + 6 + 14 * op), (270, my)))
        img = paint(img, (70, 24, 28), mask_of(inner))
        img = paint(img, (240, 236, 230), clip(ellipse_mask(300, my + 1, 16, 3 + 1.5 * op), mask_of(inner)), 0.9)
    upper = path(((266, my), (280, my - 9), (294, my - 7), (300, my - 5)), ((300, my - 5), (306, my - 7), (320, my - 9), (334, my)),
                 ((334, my), (314, my + 1), (286, my + 1), (266, my)))
    img = paint(img, lip_up, soft(mask_of(upper), 0.6))
    ly = my + 2 + 14 * op
    lower = path(((268, ly - 1), (286, ly + 1), (314, ly + 1), (332, ly - 1)),
                 ((332, ly - 1), (318, ly + (12 if male else 15)), (282, ly + (12 if male else 15)), (268, ly - 1)))
    lm = soft(mask_of(lower), 0.6)
    img = paint(img, lip_lo, lm)
    img = paint(img, shade(lip_lo, 1.25), clip(soft(ellipse_mask(300, ly + 5, 10, 3), 2), lm), 0.5)
    img = strokes(img, [bez((266, my), (286, my + 2), (314, my + 2), (334, my), 30)], [shade(SKIN_DARK, 0.55)], 1.6, blur=0.5)
    img = paint(img, SKIN_DARK, clip(soft(ellipse_mask(300, ly + 22, 16, 5), 4), face), 0.4)

    # Rinne über der Oberlippe
    img = paint(img, SKIN_DARK, clip(soft(ellipse_mask(300, my - 18, 5, 9), 3), face), 0.3)
    img = paint(img, SKIN_LIGHT, clip(soft(ellipse_mask(294, my - 16, 3, 7), 2), face), 0.3)

    # Ohrringe
    if not male and style != "long":
        for ex in (206, 394):
            d = ImageDraw.Draw(img)
            d.ellipse([P(ex - 5, 340), P(ex + 5, 350)], fill=(226, 190, 104, 255))

    # Haare vorne
    if style in ("long", "bob", "short_f"):
        f = {"long": 1.0, "bob": 0.55, "short_f": 0.12}[style]
        for segs, sd, org in ((FRONT_R_SEGS, 3, (300, 140)), (FRONT_L_SEGS, 5, (230, 140))):
            hm = soft(mask_of(raw(squash(segs, 290, f))), 0.8)
            img = paint(img, HAIR, hm)
            img = paint(img, shade(SKIN_DARK, 0.6), clip(soft(hm, 8), face), 0.25)
            img = Image.alpha_composite(img, hair_strands(hm, 300, sd + seed, org, (70, 20), 320 if style == "long" else 200, 50,
                                                         [HAIR, HAIR_DARK, HAIR_LIGHT], 1.8, 170))
            img = paint(img, HAIR_LIGHT, clip(soft(ellipse_mask(320, 168, 60, 16), 10), hm), 0.45)
    elif style in ("short_m", "buzz"):
        line = CAP_LINE_SHORT if style == "short_m" else CAP_LINE_BUZZ
        hm = soft(mask_of(raw(CAP_OUT + line)), 0.8)
        img = paint(img, shade(SKIN_DARK, 0.7), clip(soft(hm, 6), face), 0.3)
        img = paint(img, HAIR if style == "short_m" else HAIR_DARK, hm, 1.0 if style == "short_m" else 0.92)
        if style == "short_m":
            img = Image.alpha_composite(img, hair_strands(hm, 500, seed, (300, 140), (100, 40), 70, 40, [HAIR, HAIR_DARK, HAIR_LIGHT], 1.6, 170))
            img = paint(img, HAIR_LIGHT, clip(soft(ellipse_mask(280, 150, 60, 18), 10), hm), 0.45)
        else:
            rnd = random.Random(seed)
            dots = [[(x, y), (x + 0.6, y + 1.4)] for x, y in ((rnd.uniform(196, 404), rnd.uniform(118, 300)) for _ in range(2500))]
            st = strokes(layer(), dots, [HAIR_LIGHT] * len(dots), 1.0, alpha=90)
            a = np.asarray(st, dtype=np.float32)
            a[..., 3] *= np.asarray(hm, dtype=np.float32) / 255.0
            img = Image.alpha_composite(img, Image.fromarray(a.astype(np.uint8)))
    elif style == "receding":
        # Glatze oben mit Glanz, Haare an den Seiten
        img = paint(img, SKIN_LIGHT, clip(soft(ellipse_mask(300, 176, 50, 22), 14), face), 0.5)
        for segs in (SIDE_L, SIDE_R):
            hm = soft(mask_of(raw(segs)), 0.8)
            img = paint(img, HAIR, hm)
            img = Image.alpha_composite(img, hair_strands(hm, 120, seed, (210, 200), (20, 60), 60, 10, [HAIR, HAIR_DARK, HAIR_LIGHT], 1.4, 170))

    # Brille
    if pp.get("glasses"):
        frame = (40, 40, 46)
        for side in (-1, 1):
            ex = 300 + side * 42
            rim = path(((ex - 30, 272), (ex - 30, 262), (ex + 30, 262), (ex + 30, 272)),
                       ((ex + 30, 272), (ex + 30, 306), (ex - 30, 306), (ex - 30, 272)))
            pts = [(x / S, y / S) for x, y in rim] + [(rim[0][0] / S, rim[0][1] / S)]
            img = strokes(img, [pts], [frame], 3.2, blur=0.3)
            img = paint(img, (255, 255, 255), clip(soft(ellipse_mask(ex - 12, 272, 8, 4), 3), mask_of(rim)), 0.25)
            img = strokes(img, [[(ex + side * 30, 270), (ex + side * 52, 266)]], [frame], 3.0, blur=0.3)
        img = strokes(img, [bez((288, 274), (294, 268), (306, 268), (312, 274), 12)], [frame], 2.6, blur=0.3)
    return img.resize((W, H), Image.LANCZOS)


def main():
    os.makedirs(OUT, exist_ok=True)
    ids = sys.argv[1:] or list(PEOPLE)
    for pid in ids:
        pp = dict(PEOPLE[pid], _id=pid)
        frames = {"base": build(pp), "mouth1": build(pp, 0.45), "mouth2": build(pp, 1.0), "blink": build(pp, eyes_closed=True)}
        for name, im in frames.items():
            im.save(os.path.join(OUT, "%s_%s.png" % (pid, name)), optimize=True)
        print(pid)


if __name__ == "__main__":
    main()
