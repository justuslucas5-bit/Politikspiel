"""Erzeugt die Spielkarte aus Natural-Earth-Daten (gemeinfrei).

Aufruf:
    python tools/build_map.py <ne_10m_admin_1_states_provinces.geojson> <ausgabeordner>

Ergebnis im Ausgabeordner:
    provinces.png   Farb-ID-Karte: Rot + 256 * Gruen = Provinznummer, 0 = Meer
    provinces.json  Provinzen, Laender, Nachbarschaften, Beschriftungspunkte

Benoetigt: pip install shapely pyproj pillow
"""
import json
import sys
from collections import defaultdict

from PIL import Image, ImageDraw
from pyproj import Transformer
from shapely.geometry import shape, mapping
from shapely.ops import transform, unary_union

# Spielbare Laender in Meilenstein 1 (ISO-Code -> deutscher Name)
PLAYABLE = {
    "DEU": "Deutschland", "FRA": "Frankreich", "GBR": "Vereinigtes Königreich",
    "ITA": "Italien", "ESP": "Spanien", "POL": "Polen", "NLD": "Niederlande",
    "BEL": "Belgien", "CHE": "Schweiz", "AUT": "Österreich", "CZE": "Tschechien",
    "DNK": "Dänemark",
}
# In diesen Laendern werden Verwaltungseinheiten zu Regionen zusammengefasst.
GROUP_BY_REGION = {"FRA", "ITA", "ESP", "GBR", "BEL"}
# Regionen ausserhalb des Kartenausschnitts
EXCLUDED_REGIONS = {
    "Guyane française", "Martinique", "Guadeloupe", "Réunion", "Mayotte",
    "Ceuta", "Melilla", "Canary Is.",
}
REGION_NAMES_DE = {
    "Île-de-France": "Île-de-France", "Corse": "Korsika", "Bretagne": "Bretagne",
    "Normandie": "Normandie", "Sicily": "Sizilien", "Sardegna": "Sardinien",
    "Apulia": "Apulien", "Toscana": "Toskana", "Lombardia": "Lombardei",
    "Piemonte": "Piemont", "Campania": "Kampanien", "Lazio": "Latium",
    "Calabria": "Kalabrien", "Trentino-Alto Adige": "Trentino-Südtirol",
    "Valle d'Aosta": "Aostatal", "Liguria": "Ligurien", "Veneto": "Venetien",
    "Friuli-Venezia Giulia": "Friaul-Julisch Venetien", "Umbria": "Umbrien",
    "Cataluña": "Katalonien", "Andalucía": "Andalusien", "Madrid": "Madrid",
    "Valenciana": "Valencia", "Galicia": "Galicien", "País Vasco": "Baskenland",
    "Foral de Navarra": "Navarra", "Aragón": "Aragonien", "Islas Baleares": "Balearen",
    "Castilla y León": "Kastilien und León", "Castilla-La Mancha": "Kastilien-La Mancha",
    "Flemish": "Flandern", "Walloon": "Wallonien", "Capital Region": "Brüssel",
    "Greater London": "London", "South East": "Südostengland",
    "South West": "Südwestengland", "East": "Ostengland", "Eastern": "Ost-Schottland",
    "East Midlands": "East Midlands", "West Midlands": "West Midlands",
    "North West": "Nordwestengland", "North East": "Nordostengland",
    "Yorkshire and the Humber": "Yorkshire", "Northern Ireland": "Nordirland",
    "West Wales and the Valleys": "Westwales", "East Wales": "Ostwales",
    "Highlands and Islands": "Highlands und Inseln", "North Eastern": "Nordost-Schottland",
    "South Western": "Südwest-Schottland",
}

# Einzelne Namen vereinfachen
NAME_FIXES = {
    "Okres Plzeň-město": "Pilsen", "Okres Zlín": "Zlín", "Mährisch-Schlesische": "Mährisch-Schlesien",
    "Freie Hansestadt Bremen": "Bremen",
}

# Kartenausschnitt (Laengen-/Breitengrad) und Aufloesung
LON_MIN, LON_MAX, LAT_MIN, LAT_MAX = -11.0, 26.0, 35.5, 61.0
WIDTH = 2400


def main(src: str, out_dir: str) -> None:
    data = json.load(open(src, encoding="utf-8"))
    to_laea = Transformer.from_crs("EPSG:4326", "EPSG:3035", always_xy=True).transform

    provinces = defaultdict(list)   # (land, name) -> Geometrien
    foreign = defaultdict(list)     # land -> Geometrien
    for feature in data["features"]:
        p = feature["properties"]
        lon, lat = p["longitude"], p["latitude"]
        if not (LON_MIN - 6 < lon < LON_MAX + 6 and LAT_MIN - 6 < lat < LAT_MAX + 6):
            continue
        geom = shape(feature["geometry"])
        if not geom.is_valid:
            geom = geom.buffer(0)
        land = p["adm0_a3"]
        if land in PLAYABLE:
            if p.get("region") in EXCLUDED_REGIONS:
                continue
            if land in GROUP_BY_REGION:
                key = (land, REGION_NAMES_DE.get(p["region"], p["region"]))
            else:
                name = p.get("name_de") or p["name"]
                name = NAME_FIXES.get(name, name).removeprefix("Kanton ")
                key = (land, name)
            provinces[key].append(geom)
        else:
            foreign[p["admin"]].append(geom)

    # Projektion: flaechentreue Lambert-Projektion fuer Europa
    corners = [to_laea(x, y) for x in (LON_MIN, LON_MAX, (LON_MIN + LON_MAX) / 2)
               for y in (LAT_MIN, LAT_MAX)]
    x0, x1 = min(c[0] for c in corners), max(c[0] for c in corners)
    y0, y1 = min(c[1] for c in corners), max(c[1] for c in corners)
    scale = WIDTH / (x1 - x0)
    height = int((y1 - y0) * scale)

    def to_px(x, y, z=None):
        X, Y = to_laea(x, y)
        return ((X - x0) * scale, (y1 - Y) * scale)

    entries = []
    for (land, name), geoms in provinces.items():
        geom = unary_union(geoms)
        entries.append({"land": land, "name": name, "geom": geom,
                        "area_km2": transform(to_laea, geom).area / 1e6})
    entries.sort(key=lambda e: (e["land"], e["name"]))
    foreign_entries = [{"name": n, "geom": unary_union(g)} for n, g in sorted(foreign.items())]

    img = Image.new("RGB", (WIDTH, height), (0, 0, 0))
    draw = ImageDraw.Draw(img)

    def paint(geom, pid):
        color = (pid % 256, pid // 256, 0)
        polys = [geom] if geom.geom_type == "Polygon" else list(geom.geoms)
        for poly in polys:
            ring = [to_px(x, y) for x, y in poly.exterior.coords]
            if len(ring) > 2:
                draw.polygon(ring, fill=color)

    n = len(entries)
    # Fremde Laender zuerst (Nummern nach den Provinzen), dann Provinzen, grosse zuerst
    for i, e in enumerate(foreign_entries):
        paint(e["geom"], n + 1 + i)
    order = sorted(range(n), key=lambda i: -entries[i]["area_km2"])
    for i in order:
        paint(entries[i]["geom"], i + 1)

    # Pixel auswerten: Flaeche, Schwerpunkt, Nachbarn
    px = img.load()
    sums = defaultdict(lambda: [0, 0.0, 0.0])
    neighbors = defaultdict(set)
    for y in range(height):
        for x in range(WIDTH):
            r, g, _ = px[x, y]
            pid = r + 256 * g
            if pid == 0:
                continue
            s = sums[pid]
            s[0] += 1; s[1] += x; s[2] += y
            if 0 < pid <= n:
                for nx, ny in ((x + 1, y), (x, y + 1)):
                    if nx < WIDTH and ny < height:
                        r2, g2, _ = px[nx, ny]
                        q = r2 + 256 * g2
                        if q != pid and 0 < q <= n:
                            neighbors[pid].add(q)
                            neighbors[q].add(pid)

    def label_point(pids):
        total = sum(sums[p][0] for p in pids)
        cx = sum(sums[p][1] for p in pids) / total
        cy = sum(sums[p][2] for p in pids) / total
        # Naechster Pixel, der wirklich zum Gebiet gehoert
        best, best_d = (cx, cy), None
        step = 3
        for y in range(max(0, int(cy) - 300), min(height, int(cy) + 300), step):
            for x in range(max(0, int(cx) - 300), min(WIDTH, int(cx) + 300), step):
                r, g, _ = px[x, y]
                if (r + 256 * g) in pids:
                    d = (x - cx) ** 2 + (y - cy) ** 2
                    if best_d is None or d < best_d:
                        best, best_d = (x, y), d
        return [round(best[0], 1), round(best[1], 1)]

    out_provinces = []
    for i, e in enumerate(entries):
        pid = i + 1
        if sums[pid][0] == 0:
            print("Warnung: Provinz ohne Pixel:", e["name"])
        out_provinces.append({
            "id": pid,
            "name": e["name"],
            "country": e["land"],
            "area_km2": round(e["area_km2"]),
            "label": label_point({pid}) if sums[pid][0] else [0, 0],
            "neighbors": sorted(neighbors[pid]),
        })
    countries = {}
    for land, name in PLAYABLE.items():
        pids = {p["id"] for p in out_provinces if p["country"] == land}
        countries[land] = {"name": name, "label": label_point(pids)}

    result = {
        "source": "Natural Earth 1:10m Admin 1 (gemeinfrei), Projektion EPSG:3035",
        "size": [WIDTH, height],
        "km_per_pixel": round(1 / scale / 1000, 3),
        "provinces": out_provinces,
        "foreign": [{"id": n + 1 + i, "name": e["name"]} for i, e in enumerate(foreign_entries)],
        "countries": countries,
    }
    img.save(f"{out_dir}/provinces.png", optimize=True)
    with open(f"{out_dir}/provinces.json", "w", encoding="utf-8") as f:
        json.dump(result, f, ensure_ascii=False, indent=1)
    print(f"{n} Provinzen, {len(foreign_entries)} fremde Laender, Bild {WIDTH}x{height}")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
