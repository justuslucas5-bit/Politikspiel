"""Erzeugt die Weltkarte aus Natural-Earth-Daten (gemeinfrei).

Aufruf aus dem Projektordner:
    python3 tools/build_world_map.py <ne_10m_admin_0_countries.geojson> <ne_10m_admin_1_states_provinces.geojson> data/map

Ergebnis:
    provinces.png   Farb-ID-Karte: Rot + 256 * Gruen = Provinznummer, 0 = Meer
    provinces.json  Provinzen, Laender, Nachbarschaften, Beschriftungspunkte

Regeln:
- Projektion Equal Earth (flaechentreu), Breite WIDTH Pixel, Antarktis weggelassen.
- Abhaengige Gebiete gehoeren zu ihrem Staat (Groenland zu Daenemark, Franzoesisch-Guayana zu Frankreich ...).
- Die 12 Laender des ersten Meilensteins behalten ihre bisherige Einteilung (gleiche Provinznamen).
- Andere Laender: Verwaltungseinheiten werden zu hoechstens cap Provinzen zusammengefasst
  (cap waechst mit der Flaeche); benachbarte kleine Einheiten werden zuerst verschmolzen.

Benoetigt: pip install shapely pyproj pillow numpy
"""
import json
import sys
from collections import defaultdict

import numpy as np
from PIL import Image, ImageDraw
from pyproj import Transformer
from shapely.geometry import shape
from shapely.ops import transform, unary_union

sys.path.insert(0, __file__.rsplit("/", 1)[0])
from build_map import PLAYABLE, GROUP_BY_REGION, REGION_NAMES_DE, NAME_FIXES  # noqa: E402

WIDTH = 8192
LAT_MIN, LAT_MAX = -57.0, 84.0
MIN_AREA_KM2 = 120          # kleinere Staaten (Monaco, Vatikan ...) entfallen
SKIP = {"ATA", "ATF", "HMD", "SGS", "CSI", "ATC", "CLP", "PGA", "SCR", "BJN", "SER", "BRT", "SPI", "KAS",
        "CNM", "USG", "KAB", "ESB", "WSB", "UMI", "IOT", "BRI"}
OWN = {"PSX": "PSX", "KOS": "KOS", "SAH": "SAH", "TWN": "TWN", "ISR": "ISR", "SOL": "SOM", "CYN": "CYP"}
# Hoechstzahl Provinzen fuer besonders grosse Laender (sonst nach Flaeche)
CAP = {"USA": 49, "CHN": 31, "IND": 30, "RUS": 40, "BRA": 27, "CAN": 12, "AUS": 8, "IDN": 20, "MEX": 20,
       "JPN": 10, "TUR": 12, "UKR": 12, "IRN": 12, "ARG": 14, "KAZ": 10, "SAU": 8, "ZAF": 9, "NGA": 10,
       "PAK": 6, "EGY": 6, "DZA": 8, "COD": 10, "SWE": 8, "NOR": 8, "FIN": 6, "KOR": 8, "PRT": 5,
       "GRC": 7, "ROU": 8, "HUN": 7, "IRL": 4, "SVK": 4, "BGR": 6, "BLR": 6, "MNG": 6, "PER": 8,
       "COL": 8, "CHL": 8, "VEN": 8, "BOL": 6, "THA": 8, "VNM": 7, "PHL": 8, "MYS": 6, "AFG": 6,
       "IRQ": 6, "SYR": 4, "MAR": 6, "ETH": 6, "SDN": 6, "LBY": 4, "TCD": 4, "NER": 4, "MLI": 4,
       "AGO": 5, "TZA": 5, "KEN": 5, "MOZ": 5, "NZL": 4, "MMR": 6, "UZB": 4, "TKM": 3, "LTU": 2,
       "LVA": 2, "EST": 2, "HRV": 3, "SRB": 3, "SVN": 1, "MKD": 1, "MDA": 1, "AZE": 2, "GEO": 2}
NAME_DE_FIX = {"Vereinigte Staaten": "USA", "Volksrepublik China": "China", "Russland": "Russland"}


def main(a0_path: str, a1_path: str, out_dir: str) -> None:
    a0 = json.load(open(a0_path, encoding="utf-8"))
    a1 = json.load(open(a1_path, encoding="utf-8"))
    eq = Transformer.from_crs("EPSG:4326", "+proj=eqearth +datum=WGS84", always_xy=True).transform

    # Staaten und wem abhaengige Gebiete gehoeren
    info = {}
    sov_owner = {}
    for f in a0["features"]:
        p = f["properties"]
        a3 = p["ADM0_A3"]
        if p["TYPE"] in ("Sovereign country", "Sovereignty") or (p["TYPE"] == "Country" and p["ADMIN"] == p["SOVEREIGNT"]):
            sov_owner.setdefault(p["SOV_A3"], a3)
        info[a3] = {"name": p.get("NAME_DE") or p["NAME"], "continent": p["CONTINENT"], "sov": p["SOV_A3"],
                    "type": p["TYPE"], "pop": p.get("POP_EST"), "region": p.get("SUBREGION")}
    sov_owner["IS1"] = "ISR"
    sov_owner["CU1"] = "CUB"
    sov_owner["KA1"] = "KAZ"

    def owner(adm0, sov):
        if adm0 in SKIP:
            return None
        if adm0 in OWN:
            return OWN[adm0]
        if adm0 in PLAYABLE:
            return adm0
        o = sov_owner.get(sov)
        if o is None or o in SKIP:
            return None
        return o

    # Einheiten je Land sammeln
    units = defaultdict(list)    # land -> [(name, region, geom)]
    for f in a1["features"]:
        p = f["properties"]
        land = owner(p["adm0_a3"], p.get("sov_a3") or info.get(p["adm0_a3"], {}).get("sov"))
        if land is None:
            continue
        geom = shape(f["geometry"])
        if not geom.is_valid:
            geom = geom.buffer(0)
        if geom.is_empty:
            continue
        lat = p.get("latitude") or geom.centroid.y
        if lat < LAT_MIN - 2:
            continue
        name = p.get("name_de") or p.get("name") or p["admin"]
        name = NAME_FIXES.get(name, name).removeprefix("Kanton ")
        dep = p["adm0_a3"] != land and p["adm0_a3"] not in PLAYABLE
        units[land].append({"name": name, "region": p.get("region"), "geom": geom, "dep": dep,
                            "dep_name": info.get(p["adm0_a3"], {}).get("name", p["admin"])})

    provinces = []   # {land, name, geom}
    for land, us in sorted(units.items()):
        if land in PLAYABLE:
            groups = defaultdict(list)
            for u in us:
                if land in GROUP_BY_REGION and not u["dep"]:
                    key = REGION_NAMES_DE.get(u["region"], u["region"]) or u["name"]
                else:
                    key = u["name"]
                groups[key].append(u["geom"])
            for k, gs in groups.items():
                provinces.append({"land": land, "name": k, "geom": unary_union(gs)})
            continue
        # Abhaengige Gebiete als je eine Provinz
        main_units = [u for u in us if not u["dep"]]
        deps = defaultdict(list)
        for u in us:
            if u["dep"]:
                deps[u["dep_name"]].append(u["geom"])
        for n, gs in deps.items():
            provinces.append({"land": land, "name": n, "geom": unary_union(gs)})
        if not main_units:
            continue
        area = sum(transform(eq, u["geom"]).area for u in main_units) / 1e6
        if area < MIN_AREA_KM2 and land not in ("SGP", "MLT", "BHR"):
            continue
        cap = CAP.get(land, max(1, min(12, round(area / 90000))))
        provinces.extend(_merge(land, main_units, cap, eq, info.get(land, {}).get("name", land)))

    # Projektion und Bildgroesse
    x_min, _ = eq(-180, 0)
    x_max, _ = eq(180, 0)
    _, y_top = eq(0, LAT_MAX)
    _, y_bot = eq(0, LAT_MIN)
    scale = WIDTH / (x_max - x_min)
    height = int((y_top - y_bot) * scale)

    def to_px(x, y, z=None):
        X, Y = eq(x, y)
        return ((X - x_min) * scale, (y_top - Y) * scale)

    for pv in provinces:
        pv["area_km2"] = transform(eq, pv["geom"]).area / 1e6
    provinces.sort(key=lambda e: (e["land"], e["name"]))
    img = Image.new("RGB", (WIDTH, height), (0, 0, 0))
    draw = ImageDraw.Draw(img)
    n = len(provinces)
    for i in sorted(range(n), key=lambda i: -provinces[i]["area_km2"]):
        pid = i + 1
        color = (pid % 256, pid // 256, 0)
        g = provinces[i]["geom"].simplify(0.01)
        polys = [g] if g.geom_type == "Polygon" else [q for q in getattr(g, "geoms", []) if q.geom_type == "Polygon"]
        for poly in polys:
            ring = [to_px(x, y) for x, y in poly.exterior.coords]
            # Polygone ueber die Datumsgrenze (Russland, Fidschi) nicht ueber die ganze Karte ziehen
            if len(ring) > 2 and max(r[0] for r in ring) - min(r[0] for r in ring) < WIDTH * 0.6:
                draw.polygon(ring, fill=color)
            elif len(ring) > 2:
                left = [(x if x < WIDTH / 2 else x - WIDTH, y) for x, y in ring]
                right = [(x if x >= WIDTH / 2 else x + WIDTH, y) for x, y in ring]
                draw.polygon(left, fill=color)
                draw.polygon(right, fill=color)

    arr = np.asarray(img).astype(np.int32)
    ids = arr[:, :, 0] + 256 * arr[:, :, 1]
    counts = np.bincount(ids.ravel(), minlength=n + 1)
    ys, xs = np.indices(ids.shape)
    sx = np.bincount(ids.ravel(), weights=xs.ravel(), minlength=n + 1)
    sy = np.bincount(ids.ravel(), weights=ys.ravel(), minlength=n + 1)
    neighbors = defaultdict(set)
    for a, b in ((ids[:, :-1], ids[:, 1:]), (ids[:-1, :], ids[1:, :])):
        m = (a != b) & (a > 0) & (b > 0)
        pairs = np.unique(np.stack([a[m], b[m]], axis=1), axis=0)
        for p, q in pairs:
            neighbors[int(p)].add(int(q))
            neighbors[int(q)].add(int(p))

    def label_point(pids):
        pids = [p for p in pids if counts[p] > 0]
        tot = sum(counts[p] for p in pids)
        cx = sum(sx[p] for p in pids) / tot
        cy = sum(sy[p] for p in pids) / tot
        x0, x1 = max(0, int(cx) - 400), min(WIDTH, int(cx) + 400)
        y0, y1 = max(0, int(cy) - 400), min(height, int(cy) + 400)
        sub = np.isin(ids[y0:y1, x0:x1], pids)
        yy, xx = np.nonzero(sub)
        if len(xx) == 0:
            return [round(cx, 1), round(cy, 1)]
        d = (xx + x0 - cx) ** 2 + (yy + y0 - cy) ** 2
        k = int(np.argmin(d))
        return [float(xx[k] + x0), float(yy[k] + y0)]

    # Provinzen ohne Pixel fallen weg; Nummern neu vergeben
    keep = [i + 1 for i in range(n) if counts[i + 1] >= 3]
    remap = {old: new for new, old in enumerate(keep, start=1)}
    if len(keep) != n:
        lut = np.zeros(n + 1, dtype=np.int32)
        for old, new in remap.items():
            lut[old] = new
        new_ids = lut[ids]
        out = np.zeros((height, WIDTH, 3), dtype=np.uint8)
        out[:, :, 0] = new_ids % 256
        out[:, :, 1] = new_ids // 256
        img = Image.fromarray(out, "RGB")
    out_provinces = []
    for old in keep:
        pv = provinces[old - 1]
        out_provinces.append({
            "id": remap[old], "name": pv["name"], "country": pv["land"], "area_km2": round(pv["area_km2"]),
            "label": label_point([old]),
            "neighbors": sorted(remap[q] for q in neighbors[old] if q in remap),
        })
    countries = {}
    by_land = defaultdict(list)
    for old in keep:
        by_land[provinces[old - 1]["land"]].append(old)
    for land, olds in sorted(by_land.items()):
        # Beschriftung auf dem groessten zusammenhaengenden Teil (Hauptland, nicht Uebersee)
        biggest = max(olds, key=lambda o: counts[o])
        group = {biggest}
        frontier = [biggest]
        while frontier:
            o = frontier.pop()
            for q in neighbors[o]:
                if q in olds and q not in group:
                    group.add(q)
                    frontier.append(q)
        nm = PLAYABLE.get(land) or info.get(land, {}).get("name", land)
        countries[land] = {"name": NAME_DE_FIX.get(nm, nm), "label": label_point(sorted(group)),
                           "continent": info.get(land, {}).get("continent", ""),
                           "subregion": info.get(land, {}).get("region", "")}
    result = {
        "source": "Natural Earth 1:10m Admin 0 und Admin 1 (gemeinfrei), Projektion Equal Earth",
        "size": [WIDTH, height],
        "km_per_pixel": round(1 / scale / 1000, 3),
        "provinces": out_provinces,
        "foreign": [],
        "countries": countries,
    }
    img.save(f"{out_dir}/provinces.png", optimize=True)
    with open(f"{out_dir}/provinces.json", "w", encoding="utf-8") as f:
        json.dump(result, f, ensure_ascii=False, indent=0)
    print(f"{len(out_provinces)} Provinzen, {len(countries)} Laender, Bild {WIDTH}x{height}, {result['km_per_pixel']} km/px")


def _merge(land, us, cap, eq, country_name):
    """Fasst benachbarte Einheiten zusammen, bis hoechstens cap Provinzen uebrig sind."""
    items = [{"names": [u["name"]], "geom": u["geom"], "area": transform(eq, u["geom"]).area / 1e6,
              "region": u["region"]} for u in us]
    if cap == 1:
        return [{"land": land, "name": country_name, "geom": unary_union([i["geom"] for i in items])}]
    # Nachbarschaft der Einheiten
    n = len(items)
    adj = [set() for _ in range(n)]
    buf = [i["geom"].buffer(0.02) for i in items]
    for a in range(n):
        for b in range(a + 1, n):
            if buf[a].intersects(buf[b]):
                adj[a].add(b)
                adj[b].add(a)
    alive = set(range(n))
    while len(alive) > cap:
        # kleinste Einheit mit einem Nachbarn suchen
        cand = sorted(alive, key=lambda i: items[i]["area"])
        merged = False
        for a in cand:
            nb = [b for b in adj[a] if b in alive]
            if not nb:
                continue
            b = min(nb, key=lambda j: items[j]["area"])
            # b nimmt a auf
            items[b]["geom"] = unary_union([items[b]["geom"], items[a]["geom"]])
            items[b]["names"] = (items[b]["names"] + items[a]["names"]) if items[b]["area"] >= items[a]["area"] else (items[a]["names"] + items[b]["names"])
            items[b]["area"] += items[a]["area"]
            for c in adj[a]:
                if c != b:
                    adj[c].discard(a)
                    adj[c].add(b)
                    adj[b].add(c)
            adj[b].discard(a)
            alive.discard(a)
            merged = True
            break
        if not merged:
            break
    out = []
    for i in sorted(alive):
        it = items[i]
        name = it["names"][0]   # Name der groessten Einheit
        out.append({"land": land, "name": name, "geom": it["geom"]})
    # Doppelte Namen eindeutig machen
    seen = defaultdict(int)
    for o in out:
        seen[o["name"]] += 1
        if seen[o["name"]] > 1:
            o["name"] = "%s %d" % (o["name"], seen[o["name"]])
    return out


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2], sys.argv[3])
