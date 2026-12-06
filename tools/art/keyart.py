import json, math, random, sys
import numpy as np
from PIL import Image, ImageFilter
root = sys.argv[1]; out = sys.argv[2]
random.seed(2025); np.random.seed(2025)
im = np.array(Image.open(f"{root}/data/map/provinces.png").convert("RGB")).astype(np.int32)
ids = im[:, :, 0] + 256 * im[:, :, 1]
meta = json.load(open(f"{root}/data/map/provinces.json"))
game = {p["id"]: p for p in meta["provinces"]}
H, W = ids.shape
land = ids > 0
ingame = np.isin(ids, list(game.keys()))
# Grundfarben
img = np.zeros((H, W, 3), np.float32)
sea = np.array([6, 12, 22], np.float32)
img[:] = sea
img[land] = [14, 22, 34]
img[ingame] = [20, 32, 48]
# Grenzen
edge = np.zeros_like(land)
edge[:-1, :] |= ids[:-1, :] != ids[1:, :]
edge[:, :-1] |= ids[:, :-1] != ids[:, 1:]
edge &= land | np.roll(land, 1, 0) | np.roll(land, 1, 1)
coast = np.zeros_like(land)
coast[:-1, :] |= land[:-1, :] != land[1:, :]
coast[:, :-1] |= land[:, :-1] != land[:, 1:]
glow_layer = np.zeros((H, W), np.float32)
# Lichter der Städte: je Provinz ein heller Kern und gestreute kleine Lichter
lights = np.zeros((H, W), np.float32)
for p in meta["provinces"]:
    x0, y0 = p["label"]
    area = max(500.0, float(p["area_km2"]))
    sigma = math.sqrt(area) / 1.4 / meta["km_per_pixel"] / 3.0
    n = int(18 + area / 1500)
    for _ in range(n):
        urban = random.random() < 0.45
        sg = sigma * (0.18 if urban else 1.0)
        x = int(random.gauss(x0, sg)); y = int(random.gauss(y0, sg))
        if 0 <= x < W and 0 <= y < H and ids[y, x] == p["id"]:
            lights[y, x] += random.uniform(0.6, 1.4) if urban else random.uniform(0.15, 0.6)
    lights[int(y0), int(x0)] += 4.0 + 2000.0 / area
# Ausländische Gebiete: wenige, schwache Lichter
ys, xs = np.nonzero(land & ~ingame)
sel = np.random.choice(len(xs), size=min(len(xs), 2500), replace=False)
for i in sel:
    lights[ys[i], xs[i]] += random.uniform(0.05, 0.35)
L = Image.fromarray(np.clip(lights * 255, 0, 255).astype(np.uint8))
core = np.array(L.filter(ImageFilter.GaussianBlur(1.2)), np.float32) / 255.0
halo = np.array(L.filter(ImageFilter.GaussianBlur(7)), np.float32) / 255.0
bloom = np.array(L.filter(ImageFilter.GaussianBlur(22)), np.float32) / 255.0
warm = np.array([255, 196, 120], np.float32)
img += core[..., None] * warm * 2.2
img += halo[..., None] * warm * 3.5
img += bloom[..., None] * np.array([255, 170, 90], np.float32) * 4.0
# Grenzlinien in Akzentfarbe
E = Image.fromarray((edge & ingame).astype(np.uint8) * 255).filter(ImageFilter.GaussianBlur(0.8))
e = np.array(E, np.float32) / 255.0
img += e[..., None] * np.array([76, 194, 255], np.float32) * 0.35
C = Image.fromarray(coast.astype(np.uint8) * 255).filter(ImageFilter.GaussianBlur(2.5))
c = np.array(C, np.float32) / 255.0
img += c[..., None] * np.array([40, 110, 170], np.float32) * 0.5
img = np.clip(img, 0, 255).astype(np.uint8)
# Ausschnitt 16:9 um Mitteleuropa, Vignette
x1, y1, x2 = 150, 300, 2400
y2 = y1 + int((x2 - x1) * 9 / 16)
crop = Image.fromarray(img).crop((x1, y1, x2, y2)).resize((1920, 1080), Image.LANCZOS)
a = np.array(crop, np.float32)
yy, xx = np.mgrid[0:1080, 0:1920]
d = np.sqrt(((xx - 960) / 960) ** 2 + ((yy - 540) / 540) ** 2)
a *= np.clip(1.15 - 0.55 * d ** 1.6, 0.25, 1.0)[..., None]
Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)).save(out, optimize=True)
print("ok", out)
