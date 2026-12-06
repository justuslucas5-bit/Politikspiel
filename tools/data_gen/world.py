"""Erzeugt Startdaten für alle Länder der Weltkarte, die noch keine eigenen Daten haben.

Aufruf aus dem Projektordner (nach tools/build_world_map.py):
    python3 tools/data_gen/world.py <ne_10m_populated_places_simple.geojson>

Quellen:
- Bevölkerung, BIP (US-Dollar) und Inflation 2024: Weltbank (World Development Indicators), über
  github.com/datasets (gdp, population, inflation). Auszug in tools/data_gen/world_bank_2024.json.
- Staatsschulden, Defizit, Arbeitslosigkeit, Steuersätze, Wahlrecht: Näherungswerte (Stand 2024,
  angelehnt an IMF World Economic Outlook Okt. 2024 und nationale Angaben). Für kleinere Länder
  Schätzungen nach Einkommensgruppe und Region. Alle Schätzungen sind in "note" gekennzeichnet.
- Parteien: beschreibende Namen nach Parteifamilien (keine echten Parteinamen), Stärke geschätzt.

Erzeugt bzw. ergänzt:
  data/countries/XXX.json, data/politics/countries/XXX.json,
  data/economy/structure.json, social.json, tax_bases.json, budget.json (Laufzeit, Verkehr/Pflege),
  data/military/forces.json, data/diplomacy/diplomacy.json (Persönlichkeit, Handelsanteile, Bündnisse)
Bestehende Länder (die zwölf des ersten Meilensteins) bleiben unverändert.
"""
import colorsys
import hashlib
import json
import math
import os
import sys

import numpy as np
from PIL import Image
from pyproj import Transformer

USD_EUR = 0.924   # Jahresdurchschnitt 2024
ROOT = "data"
MAP = json.load(open(f"{ROOT}/map/provinces.json"))
WB = json.load(open("tools/data_gen/world_bank_2024.json"))

# ---------------------------------------------------------------------------
# Näherungswerte für wichtige Länder (Stand 2024):
# debt %BIP, unemp %, deficit %BIP, Regierungsform, Wahlsystem, Währung, Leitzins, Exporte %BIP,
# Steuern (Einkommen, Sozial, Körperschaft, MwSt), Zustimmung, Sprache Ministernamen, Militär (Div, Jets, Schiffe)
# gov: parl, semi, west, pres (Präsidialsystem), auto (autoritär), hyb (eingeschränkte Demokratie)
# ---------------------------------------------------------------------------
K = {
 "USA": (121, 4.0, 7.6, "pres", "majoritarian", "USD", 4.5, 11, (0.18, 0.15, 0.21, 0.07), 40, "en", (40, 1800, 220)),
 "CAN": (110, 6.4, 2.0, "west", "majoritarian", "CAD", 3.25, 33, (0.2, 0.1, 0.26, 0.12), 33, "en", (4, 85, 30)),
 "MEX": (58, 2.7, 5.9, "pres", "mixed", "MXN", 10.0, 38, (0.12, 0.1, 0.3, 0.16), 65, "es", (10, 60, 40)),
 "BRA": (87, 6.9, 7.6, "pres", "proportional", "BRL", 12.25, 18, (0.12, 0.25, 0.34, 0.2), 45, "es", (14, 110, 40)),
 "ARG": (83, 7.2, 0.3, "pres", "proportional", "ARS", 32.0, 16, (0.1, 0.2, 0.35, 0.21), 47, "es", (6, 30, 20)),
 "CHL": (41, 8.5, 2.9, "pres", "proportional", "CLP", 5.0, 31, (0.1, 0.17, 0.27, 0.19), 30, "es", (4, 45, 25)),
 "COL": (55, 10.2, 5.7, "pres", "proportional", "COP", 9.5, 15, (0.1, 0.18, 0.35, 0.19), 35, "es", (8, 20, 30)),
 "PER": (33, 6.5, 3.5, "pres", "proportional", "PEN", 5.0, 27, (0.1, 0.1, 0.3, 0.18), 10, "es", (5, 25, 20)),
 "VEN": (150, 8.0, 5.0, "auto", "proportional", "VES", 50.0, 20, (0.1, 0.1, 0.34, 0.16), 30, "es", (6, 40, 20)),
 "CHN": (90, 5.1, 7.4, "auto", "proportional", "CNY", 3.1, 20, (0.1, 0.25, 0.25, 0.13), 70, "en", (80, 1900, 350)),
 "JPN": (237, 2.5, 6.1, "parl", "mixed", "JPY", 0.25, 22, (0.15, 0.15, 0.3, 0.1), 25, "en", (12, 330, 150)),
 "KOR": (53, 2.8, 1.0, "pres", "mixed", "KRW", 3.0, 44, (0.15, 0.15, 0.24, 0.1), 30, "en", (30, 400, 150)),
 "TWN": (28, 3.4, 0.0, "semi", "mixed", "TWD", 2.0, 64, (0.12, 0.1, 0.2, 0.05), 45, "en", (12, 280, 60)),
 "IND": (83, 7.8, 7.8, "parl", "majoritarian", "INR", 6.5, 22, (0.1, 0.05, 0.25, 0.18), 60, "en", (60, 600, 150)),
 "IDN": (40, 4.9, 2.5, "pres", "proportional", "IDR", 6.0, 22, (0.1, 0.05, 0.22, 0.11), 75, "en", (20, 100, 100)),
 "PAK": (74, 8.0, 7.4, "hyb", "majoritarian", "PKR", 13.0, 10, (0.05, 0.05, 0.29, 0.18), 35, "en", (40, 400, 30)),
 "BGD": (40, 5.1, 4.6, "hyb", "majoritarian", "BDT", 10.0, 12, (0.05, 0.03, 0.27, 0.15), 40, "en", (10, 40, 30)),
 "VNM": (34, 2.2, 3.5, "auto", "majoritarian", "VND", 4.5, 90, (0.1, 0.1, 0.2, 0.1), 75, "en", (20, 70, 60)),
 "THA": (63, 1.0, 2.7, "hyb", "mixed", "THB", 2.25, 65, (0.1, 0.05, 0.2, 0.07), 40, "en", (12, 100, 50)),
 "PHL": (58, 4.0, 5.6, "pres", "mixed", "PHP", 5.75, 27, (0.12, 0.1, 0.25, 0.12), 50, "en", (10, 20, 30)),
 "MYS": (68, 3.3, 4.3, "parl", "majoritarian", "MYR", 3.0, 70, (0.12, 0.11, 0.24, 0.08), 45, "en", (6, 50, 40)),
 "SGP": (175, 2.0, -1.0, "parl", "majoritarian", "SGD", 3.0, 180, (0.1, 0.2, 0.17, 0.09), 60, "en", (3, 100, 30)),
 "AUS": (50, 4.0, 1.5, "west", "majoritarian", "AUD", 4.35, 26, (0.22, 0.1, 0.3, 0.1), 40, "en", (4, 100, 45)),
 "NZL": (47, 4.8, 3.0, "west", "mixed", "NZD", 4.25, 25, (0.22, 0.03, 0.28, 0.15), 40, "en", (1, 0, 10)),
 "RUS": (20, 2.5, 2.0, "auto", "mixed", "RUB", 21.0, 23, (0.13, 0.3, 0.2, 0.2), 75, "en", (90, 1200, 220)),
 "UKR": (90, 15.0, 17.0, "semi", "mixed", "UAH", 13.5, 30, (0.18, 0.22, 0.18, 0.2), 60, "pl", (70, 60, 10)),
 "BLR": (40, 3.5, 2.0, "auto", "majoritarian", "BYN", 9.5, 60, (0.13, 0.35, 0.2, 0.2), 70, "pl", (6, 40, 0)),
 "TUR": (25, 8.7, 4.9, "pres", "proportional", "TRY", 47.5, 32, (0.15, 0.2, 0.25, 0.2), 40, "en", (35, 280, 120)),
 "ISR": (68, 3.0, 6.8, "parl", "proportional", "ILS", 4.5, 30, (0.2, 0.12, 0.23, 0.18), 30, "en", (14, 240, 60)),
 "IRN": (32, 8.0, 4.5, "auto", "majoritarian", "IRR", 23.0, 25, (0.1, 0.2, 0.25, 0.1), 30, "en", (40, 200, 70)),
 "IRQ": (45, 15.5, 4.0, "hyb", "proportional", "IQD", 7.5, 40, (0.05, 0.05, 0.15, 0.0), 35, "en", (14, 30, 10)),
 "SAU": (27, 3.4, 2.5, "auto", "majoritarian", "SAR", 5.0, 33, (0.0, 0.2, 0.2, 0.15), 75, "en", (12, 400, 60)),
 "ARE": (30, 2.7, -4.0, "auto", "majoritarian", "AED", 4.4, 95, (0.0, 0.12, 0.09, 0.05), 75, "en", (5, 150, 40)),
 "QAT": (40, 0.2, -2.0, "auto", "majoritarian", "QAR", 5.0, 65, (0.0, 0.05, 0.1, 0.0), 80, "en", (2, 100, 20)),
 "KWT": (3, 2.1, 3.0, "auto", "majoritarian", "KWD", 4.0, 55, (0.0, 0.1, 0.15, 0.0), 70, "en", (3, 60, 10)),
 "EGY": (90, 7.0, 7.0, "auto", "majoritarian", "EGP", 27.25, 15, (0.1, 0.18, 0.23, 0.14), 55, "en", (40, 500, 120)),
 "ZAF": (74, 32.0, 5.0, "parl", "proportional", "ZAR", 7.75, 31, (0.18, 0.02, 0.27, 0.15), 35, "en", (6, 25, 20)),
 "NGA": (46, 5.0, 4.0, "pres", "majoritarian", "NGN", 27.5, 15, (0.07, 0.08, 0.3, 0.075), 30, "en", (14, 30, 25)),
 "MAR": (69, 13.0, 4.0, "hyb", "proportional", "MAD", 2.75, 45, (0.12, 0.2, 0.31, 0.2), 45, "fr", (12, 80, 20)),
 "DZA": (49, 11.5, 6.0, "hyb", "proportional", "DZD", 3.0, 25, (0.1, 0.26, 0.26, 0.19), 45, "fr", (20, 120, 50)),
 "ETH": (40, 3.5, 3.0, "hyb", "majoritarian", "ETB", 15.0, 6, (0.1, 0.11, 0.3, 0.15), 45, "en", (20, 20, 0)),
 "KEN": (73, 5.6, 5.5, "pres", "majoritarian", "KES", 12.0, 12, (0.15, 0.06, 0.3, 0.16), 30, "en", (5, 20, 5)),
 "NOR": (44, 4.0, -13.0, "parl", "proportional", "NOK", 4.5, 45, (0.2, 0.08, 0.22, 0.25), 35, "da", (2, 50, 20)),
 "SWE": (34, 8.4, 1.2, "parl", "proportional", "SEK", 2.5, 54, (0.3, 0.31, 0.21, 0.25), 38, "da", (3, 90, 25)),
 "FIN": (82, 8.4, 4.4, "parl", "proportional", "EUR", 3.15, 40, (0.25, 0.21, 0.2, 0.255), 35, "da", (4, 60, 15)),
 "PRT": (95, 6.4, -0.7, "parl", "proportional", "EUR", 3.15, 48, (0.2, 0.34, 0.21, 0.23), 40, "es", (3, 25, 15)),
 "IRL": (41, 4.3, -4.0, "parl", "proportional", "EUR", 3.15, 130, (0.2, 0.15, 0.125, 0.23), 40, "en", (1, 0, 8)),
 "GRC": (154, 10.1, 1.0, "parl", "proportional", "EUR", 3.15, 41, (0.15, 0.36, 0.22, 0.24), 30, "it", (8, 190, 40)),
 "HUN": (74, 4.4, 4.9, "parl", "mixed", "HUF", 6.5, 79, (0.15, 0.31, 0.09, 0.27), 45, "cs", (3, 14, 0)),
 "ROU": (54, 5.4, 8.7, "semi", "proportional", "RON", 6.5, 42, (0.1, 0.37, 0.16, 0.19), 30, "it", (5, 30, 10)),
 "BGR": (24, 4.2, 3.0, "parl", "proportional", "BGN", 3.5, 59, (0.1, 0.33, 0.1, 0.2), 30, "cs", (2, 15, 5)),
 "HRV": (58, 5.0, 2.4, "parl", "proportional", "EUR", 3.15, 50, (0.2, 0.37, 0.18, 0.25), 35, "cs", (2, 12, 5)),
 "SVK": (59, 5.4, 5.3, "parl", "proportional", "EUR", 3.15, 90, (0.19, 0.48, 0.21, 0.2), 35, "cs", (2, 10, 0)),
 "SVN": (68, 3.7, 2.2, "parl", "proportional", "EUR", 3.15, 85, (0.16, 0.38, 0.19, 0.22), 35, "cs", (1, 0, 0)),
 "LTU": (38, 6.9, 1.3, "semi", "mixed", "EUR", 3.15, 75, (0.2, 0.2, 0.15, 0.21), 35, "pl", (2, 0, 4)),
 "LVA": (47, 6.9, 1.8, "parl", "proportional", "EUR", 3.15, 60, (0.2, 0.34, 0.2, 0.21), 30, "pl", (1, 0, 4)),
 "EST": (24, 7.6, 1.5, "parl", "proportional", "EUR", 3.15, 75, (0.22, 0.34, 0.22, 0.24), 30, "da", (1, 0, 3)),
 "LUX": (26, 6.4, 0.6, "parl", "proportional", "EUR", 3.15, 200, (0.2, 0.25, 0.25, 0.17), 45, "fr", (0, 0, 0)),
 "SRB": (47, 8.6, 2.0, "hyb", "proportional", "RSD", 5.75, 55, (0.1, 0.37, 0.15, 0.2), 45, "cs", (4, 25, 0)),
 "KAZ": (23, 4.7, 2.5, "auto", "proportional", "KZT", 15.25, 35, (0.1, 0.1, 0.2, 0.12), 60, "en", (6, 100, 5)),
 "AZE": (21, 5.6, 1.0, "auto", "majoritarian", "AZN", 7.25, 45, (0.14, 0.25, 0.2, 0.18), 60, "en", (8, 30, 5)),
 "GEO": (39, 14.0, 2.5, "parl", "proportional", "GEL", 8.0, 50, (0.2, 0.04, 0.15, 0.18), 40, "en", (3, 0, 0)),
 "ARM": (50, 13.0, 4.0, "parl", "proportional", "AMD", 7.25, 40, (0.2, 0.05, 0.18, 0.2), 40, "en", (4, 10, 0)),
 "CYP": (66, 5.0, -3.0, "pres", "proportional", "EUR", 3.15, 90, (0.15, 0.2, 0.125, 0.19), 40, "it", (1, 0, 2)),
 "MLT": (48, 3.0, 4.0, "parl", "proportional", "EUR", 3.15, 140, (0.2, 0.1, 0.35, 0.18), 45, "it", (0, 0, 2)),
 "ISL": (60, 3.5, 2.5, "parl", "proportional", "ISK", 8.5, 40, (0.3, 0.06, 0.2, 0.24), 35, "da", (0, 0, 2)),
}

# Bündnisse (Stand 2025)
EU = ["AUT", "BEL", "BGR", "HRV", "CYP", "CZE", "DNK", "EST", "FIN", "FRA", "DEU", "GRC", "HUN", "IRL", "ITA", "LVA",
      "LTU", "LUX", "MLT", "NLD", "POL", "PRT", "ROU", "SVK", "SVN", "ESP", "SWE"]
NATO = ["ALB", "BEL", "BGR", "CAN", "HRV", "CZE", "DNK", "EST", "FIN", "FRA", "DEU", "GRC", "HUN", "ISL", "ITA", "LVA",
        "LTU", "LUX", "MNE", "NLD", "MKD", "NOR", "POL", "PRT", "ROU", "SVK", "SVN", "ESP", "SWE", "TUR", "GBR", "USA"]
EU_ASSOC = ["CHE", "GBR", "NOR", "ISL", "UKR", "MDA", "SRB", "MNE", "MKD", "ALB", "BIH", "GEO"]
AGGRESSIVE = {"RUS": 0.6, "IRN": 0.35, "PRK": 0.5, "CHN": 0.3, "ISR": 0.3, "TUR": 0.2, "AZE": 0.3, "SAU": 0.2,
              "VEN": 0.15, "BLR": 0.2, "PAK": 0.2, "IND": 0.15, "USA": 0.2, "ERI": 0.3}
AUTOCRACY_DEFAULT = {"PRK", "CUB", "LAO", "TKM", "UZB", "TJK", "ERI", "SYR", "LBY", "SDN", "SSD", "TCD", "AFG",
                     "MMR", "BHR", "OMN", "BRN", "GNQ", "COG", "CMR", "RWA", "NIC", "KHM", "GAB", "TGO", "BDI",
                     "DJI", "SOM", "YEM", "ZWE", "ESH", "SAH", "JOR", "PSX", "KGZ"}
CUR_EUR = {"MNE", "KOS", "AND"}


def h(code: str, k: int = 0) -> float:
    """Feste Pseudozufallszahl 0..1 je Land (immer gleiches Ergebnis)."""
    return int(hashlib.md5(f"{code}{k}".encode()).hexdigest()[:8], 16) / 0xFFFFFFFF


def income_group(gdp_pc_eur: float) -> str:
    if gdp_pc_eur > 30000:
        return "high"
    if gdp_pc_eur > 9000:
        return "upper"
    if gdp_pc_eur > 2500:
        return "lower"
    return "low"


def color_for(code: str) -> str:
    r, g, b = colorsys.hls_to_rgb(h(code, 1), 0.45 + 0.15 * h(code, 2), 0.35 + 0.3 * h(code, 3))
    return "#%02x%02x%02x" % (int(r * 255), int(g * 255), int(b * 255))


def defaults(code: str, info: dict, pop: float, gdp: float) -> tuple:
    pc = gdp * 1e9 / max(1.0, pop * 1e6)
    grp = income_group(pc)
    cont = info.get("continent", "")
    debt = {"high": 60, "upper": 55, "lower": 50, "low": 45}[grp] + 20 * (h(code, 5) - 0.5)
    unemp = {"high": 5.5, "upper": 7.5, "lower": 7.0, "low": 6.0}[grp] + 4 * h(code, 6)
    deficit = {"high": 2.5, "upper": 3.5, "lower": 4.0, "low": 4.5}[grp] + 2 * (h(code, 7) - 0.5)
    if code in AUTOCRACY_DEFAULT:
        gov = "auto"
    elif grp in ("high", "upper") and cont in ("Europe", "South America", "Oceania", "North America"):
        gov = "parl" if cont in ("Europe", "Oceania") else "pres"
    else:
        gov = "hyb" if grp in ("low", "lower") else "pres"
    tax = {"high": (0.2, 0.25, 0.22, 0.2), "upper": (0.12, 0.15, 0.25, 0.16),
           "lower": (0.08, 0.08, 0.27, 0.14), "low": (0.05, 0.04, 0.28, 0.15)}[grp]
    exp = 35 + 30 * h(code, 8)
    approval = 35 + 30 * h(code, 9) if gov != "auto" else 60 + 20 * h(code, 9)
    mil = (max(0, round(pop / 15)), round(gdp / 25), round(gdp / 150))
    lang = {"Europe": "en", "South America": "es", "North America": "es", "Africa": "fr"}.get(cont, "en")
    cur = "EUR" if code in CUR_EUR else code[:2] + "D"
    return (round(debt, 0), round(unemp, 1), round(deficit, 1), gov,
            "majoritarian" if gov in ("west", "auto") else "proportional", cur,
            {"high": 3.5, "upper": 6.0, "lower": 8.0, "low": 10.0}[grp], round(exp), tax, round(approval), lang, mil)


def main(places_path: str) -> None:
    existing = {f[:3] for f in os.listdir(f"{ROOT}/countries")}
    countries = MAP["countries"]
    # Hauptstädte -> Provinz
    eq = Transformer.from_crs("EPSG:4326", "+proj=eqearth +datum=WGS84", always_xy=True).transform
    img = np.asarray(Image.open(f"{ROOT}/map/provinces.png")).astype(np.int32)
    ids = img[:, :, 0] + 256 * img[:, :, 1]
    W = MAP["size"][0]
    x_min, _ = eq(-180, 0)
    x_max, _ = eq(180, 0)
    _, y_top = eq(0, 84.0)
    scale = W / (x_max - x_min)
    prov_country = {p["id"]: p["country"] for p in MAP["provinces"]}
    capitals = {}
    places = json.load(open(places_path))
    for f in places["features"]:
        p = f["properties"]
        if p.get("adm0cap") != 1 and p.get("featurecla") != "Admin-0 capital":
            continue
        X, Y = eq(p["longitude"], p["latitude"])
        x, y = int((X - x_min) * scale), int((y_top - Y) * scale)
        if 0 <= y < ids.shape[0] and 0 <= x < W:
            pid = int(ids[y, x])
            if pid and prov_country.get(pid) and prov_country[pid] not in capitals:
                capitals[prov_country[pid]] = pid
    # Fallback: größte Provinz des Landes
    for code in countries:
        if code not in capitals:
            ps = [p for p in MAP["provinces"] if p["country"] == code]
            capitals[code] = max(ps, key=lambda p: p["area_km2"])["id"]

    structure = json.load(open(f"{ROOT}/economy/structure.json"))
    social = json.load(open(f"{ROOT}/economy/social.json"))
    tax_bases = json.load(open(f"{ROOT}/economy/tax_bases.json"))
    budget = json.load(open(f"{ROOT}/economy/budget.json"))
    forces = json.load(open(f"{ROOT}/military/forces.json"))
    dipl = json.load(open(f"{ROOT}/diplomacy/diplomacy.json"))
    laws = json.load(open(f"{ROOT}/politics/laws.json"))["laws"]
    template_deu = structure["countries"]["DEU"]
    template_pol = structure["countries"]["POL"]

    made = []
    stats = {}
    for code, cinfo in sorted(countries.items()):
        wb = WB.get(code, {})
        pop = wb.get("pop_m") or 1.0
        gdp_usd = wb.get("gdp_bn_usd")
        gdp = round(gdp_usd * USD_EUR, 1) if gdp_usd else round(pop * 3.0, 1)
        stats[code] = (pop, gdp)
        if code in existing:
            continue
        est = code not in K
        (debt, unemp, deficit, gov, system, cur, rate, exp, tax, appr, lang, mil) = K.get(code) or defaults(code, cinfo, pop, gdp)
        infl = wb.get("inflation")
        if infl is None or infl > 60:
            infl = 60.0 if infl else 4.0
        pc = gdp * 1e9 / (pop * 1e6)
        grp = income_group(pc)
        growth = {"high": 1.5, "upper": 2.8, "lower": 4.0, "low": 4.5}[grp]
        pop_growth = {"high": 0.3, "upper": 0.7, "lower": 1.4, "low": 2.3}[grp]
        if cinfo.get("continent") == "Europe":
            pop_growth = min(pop_growth, 0.2)
            growth = min(growth, 2.5)
        oldsh = {"high": 21, "upper": 12, "lower": 7, "low": 4}[grp]
        spend_scale = {"high": 1.0, "upper": 0.7, "lower": 0.5, "low": 0.35}[grp]
        bud = {"education": round(5.0 * (0.8 + 0.2 * spend_scale), 2), "health": round(7.5 * spend_scale, 2),
               "social": round(7.0 * spend_scale, 2), "pensions": round(0.5 * oldsh * spend_scale + 1.0, 2),
               "police": 1.6, "infrastructure": round(3.0 + 1.5 * (1 - spend_scale), 2), "research": round(1.2 * spend_scale, 2),
               "administration": 5.5, "defense": 2.0 if code not in ("SAU", "ISR", "UKR", "RUS") else
               {"SAU": 6.5, "ISR": 5.3, "UKR": 26.0, "RUS": 6.0}[code],
               "development_aid": 0.5 if grp == "high" else 0.0}
        if code == "USA":
            bud["defense"] = 3.4
        # Drehscheiben (Luxemburg, Singapur, Malta, Irland): Bruttoexporte enthalten viel Weiterverkauf.
        # Das Modell rechnet mit dem inländischen Anteil, höchstens 90 % des BIP (Schätzung).
        exp = min(exp, 90)
        agri = {"high": 1.5, "upper": 5.0, "lower": 14.0, "low": 25.0}[grp]
        doc = {
            "id": code, "name": cinfo["name"], "color": color_for(code), "currency": cur,
            "note": "Startwerte 2025. Bevölkerung, BIP und Inflation 2024: Weltbank. "
                    + ("Schulden, Defizit, Arbeitslosigkeit, Steuern: Schätzung nach Einkommensgruppe und Region." if est
                       else "Schulden, Defizit, Arbeitslosigkeit, Steuern: Näherungswerte nach IMF WEO Okt. 2024."),
            "population_m": round(pop, 2), "population_growth": pop_growth, "gdp_bn_eur": gdp,
            "trend_growth": growth, "unemployment": unemp, "inflation": round(min(infl, 60.0), 1),
            "debt_pct_gdp": debt, "deficit_pct_gdp": deficit, "interest_pct_gdp": round(debt * min(0.12, 0.008 + 0.7 * rate / 100), 2)  # Schätzung: Durchschnittszins folgt dem Leitzins verzögert,
            "policy_rate": rate, "exports_pct_gdp": exp, "imports_pct_gdp": round(exp * 0.95 + 2),
            "start_approval": appr,
            "taxes": {"income": tax[0], "social": tax[1], "corporate": tax[2], "vat": tax[3]},
            "budget_pct_gdp": bud,
            "sectors_pct_gdp": {"agriculture": agri, "mining": 3.0, "energy": 2.5, "industry": 20.0,
                                "construction": 6.0, "defense_industry": 0.5, "services": round(100 - agri - 32, 1)},
            "population_groups_pct": {"workers": 40, "entrepreneurs": 6, "pensioners": oldsh + 2, "students": 8,
                                      "farmers": max(1.0, agri * 0.8), "civil_servants": 6, "wealthy": 3,
                                      "low_income": round(max(5, 100 - 40 - 6 - oldsh - 2 - 8 - max(1.0, agri * 0.8) - 6 - 3), 1)},
        }
        json.dump(doc, open(f"{ROOT}/countries/{code}.json", "w"), ensure_ascii=False, indent=2)
        # Wirtschaftsstruktur: Vorlage reich (DEU) oder Schwellenland (POL), Landwirtschaft angepasst
        st = json.loads(json.dumps(template_deu if grp == "high" else template_pol))
        va = st["value_added_pct"]
        va["agriculture"] = agri
        tot = sum(va.values())
        st["value_added_pct"] = {k: round(v * 100 / tot, 2) for k, v in va.items()}
        st["employment_rate"] = {"high": 72, "upper": 62, "lower": 55, "low": 60}[grp]
        st["insolvency_rate"] = 0.6
        structure["countries"][code] = st
        avg_wage = round(pc * 0.5 / 12 / 10) * 10
        social["countries"][code] = {
            "retirement_age": 65 if grp in ("high", "upper") else 60, "pension_level": {"high": 50, "upper": 40, "lower": 25, "low": 10}[grp],
            "basic_rate": round(avg_wage * 0.13), "basic_share": 5.0 if grp == "high" else 3.0, "ub_rate": 60 if grp == "high" else 40,
            "ub_months": 12 if grp == "high" else 6, "child_benefit": round(avg_wage * 0.05), "old_share": oldsh,
            "child_share": {"high": 17, "upper": 22, "lower": 30, "low": 42}[grp], "avg_wage": max(150, avg_wage),
            "rating": "AA" if grp == "high" and debt < 90 else ("BBB" if grp in ("high", "upper") else "B"),
        }
        tax_bases["countries"][code] = {"wealth_ratio": 3.0 if grp == "high" else 2.0, "property_ratio": 1.5,
                                        "revenue_pct": {"trade": 0.0, "wealth": 0.0, "inheritance": 0.0, "property": 0.5}}  # Erbschaftsteuer: Satz 0 (Schätzung)
        for key, item in budget.get("carve_out", {}).items():
            if key.startswith("_"):
                continue
            item["pct"][code] = round(item["pct"].get("DEU", 1.5) * (0.6 + 0.4 * spend_scale), 2)
        budget["debt_maturity"][code] = 6.0 if grp in ("high", "upper") else 4.0
        div = mil[0]
        forces["countries"][code] = {
            "divisions": {"infantry_div": max(1, round(div * 0.5)), "mech_div": round(div * 0.3), "armor_div": round(div * 0.2)},
            "fighters": mil[1], "warships": mil[2], "transport_aircraft": max(2, mil[1] // 5),
            "capital": capitals[code], "reserve_factor": 0.25}
        dipl["personality"][code] = {"aggression": AGGRESSIVE.get(code, 0.05 if gov != "auto" else 0.15),
                                     "trade": 0.8 if gov != "auto" else 0.5, "intervention": 0.2}
        # Politik
        pol = politics_doc(code, gov, system, lang, cinfo, appr)
        pol["laws"] = law_overrides(code, gov, grp, laws)
        json.dump(pol, open(f"{ROOT}/politics/countries/{code}.json", "w"), ensure_ascii=False, indent=1)
        made.append(code)

    # Handel: Schwerkraftmodell (BIP des Partners / Entfernung), die 12 alten Länder behalten ihre Werte
    centers = {c: countries[c]["label"] for c in countries}
    kmpp = MAP["km_per_pixel"]
    shares = dipl["trade_shares"]
    for code in countries:
        if code in shares and code in existing:
            continue
        w = {}
        for o in countries:
            if o == code:
                continue
            d = max(300.0, math.dist(centers[code], centers[o]) * kmpp)
            w[o] = stats[o][1] / d ** 1.1
        top = sorted(w.items(), key=lambda kv: -kv[1])[:12]
        tot = sum(v for _, v in top)
        shares[code] = {o: round(v / tot * 80, 1) for o, v in top}
    # Bündnisse
    orgs = dipl["organizations"]
    orgs["EU"]["members"] = sorted(set(orgs["EU"]["members"]) | {c for c in EU if c in countries})
    orgs["EU"]["associates"] = sorted({c for c in EU_ASSOC if c in countries} | set(orgs["EU"].get("associates", [])))
    orgs["NATO"]["members"] = sorted(set(orgs["NATO"]["members"]) | {c for c in NATO if c in countries})

    for path, data in [("economy/structure.json", structure), ("economy/social.json", social),
                       ("economy/tax_bases.json", tax_bases), ("economy/budget.json", budget),
                       ("military/forces.json", forces), ("diplomacy/diplomacy.json", dipl)]:
        json.dump(data, open(f"{ROOT}/{path}", "w"), ensure_ascii=False, indent=1)
    print(len(made), "Länder ergänzt")


PARTY_SETS = {
    # Familien mit ungefährem Stimmanteil
    "parl": [("socdem", 26), ("christdem", 24), ("liberal", 10), ("green", 9), ("right_pop", 15), ("left", 7), ("centre", 6), ("regional", 3)],
    "semi": [("centre", 28), ("socdem", 18), ("conservative", 20), ("right_pop", 18), ("left", 10), ("green", 6)],
    "west": [("socdem", 36), ("conservative", 35), ("liberal", 12), ("green", 7), ("right_pop", 10)],
    "pres": [("socdem", 38), ("conservative", 40), ("liberal", 8), ("right_pop", 8), ("left", 6)],
    "hyb": [("conservative", 52), ("socdem", 22), ("liberal", 10), ("regional", 16)],
    "auto": [("conservative", 82), ("left", 8), ("regional", 10)],
}
GOV_TYPE = {"parl": "parliamentary", "semi": "semi_presidential", "west": "westminster", "pres": "presidential",
            "hyb": "presidential", "auto": "autocracy"}
FAM_NAMES = {"socdem": "Sozialdemokraten", "christdem": "Christdemokraten", "liberal": "Liberale", "green": "Grüne",
             "right_pop": "Nationalpopulisten", "left": "Linke", "centre": "Zentrum", "regional": "Regionalparteien",
             "conservative": "Konservative"}
FAM_ID = {"socdem": "SD", "christdem": "CD", "liberal": "LIB", "green": "GR", "right_pop": "RP", "left": "LI",
          "centre": "Z", "regional": "REG", "conservative": "KON"}
FAM_POS = {"left": (-0.8, -0.5), "green": (-0.45, -0.8), "socdem": (-0.45, -0.2), "centre": (0.15, -0.1),
           "liberal": (0.6, -0.35), "christdem": (0.3, 0.35), "conservative": (0.5, 0.5), "right_pop": (0.15, 0.85),
           "regional": (-0.1, 0.0)}
FAM_COLOR = {"left": "b5123b", "green": "3fa34d", "socdem": "e3342f", "centre": "f08c00", "liberal": "f5d000",
             "christdem": "8ea3b8", "conservative": "2f6fd6", "right_pop": "3bb3e0", "regional": "c0a060"}


def politics_doc(code, gov, system, lang, cinfo, appr):
    fams = PARTY_SETS[gov]
    seats_total = 100 if gov == "auto" else (200 if True else 0)
    votes = []
    for i, (fam, share) in enumerate(fams):
        votes.append(max(1.0, share * (0.7 + 0.6 * h(code, 20 + i))))
    tot = sum(votes)
    votes = [v / tot * 100 for v in votes]
    parties = []
    for i, (fam, _) in enumerate(fams):
        e, s = FAM_POS[fam]
        name = FAM_NAMES[fam]
        if gov == "auto" and i == 0:
            name = "Staatspartei"
        parties.append({"id": FAM_ID[fam], "family": fam, "name": name, "seats": 0, "poll": round(votes[i], 1),
                        "econ": round(e + 0.2 * (h(code, 40 + i) - 0.5), 2), "social": round(s + 0.2 * (h(code, 60 + i) - 0.5), 2),
                        "color": FAM_COLOR[fam], "fragmented": fam == "regional"})
    # Sitze: Mehrheitswahl verstärkt die Großen
    power = 2.0 if system == "majoritarian" else 1.0
    raw = [p["poll"] ** power for p in parties]
    rs = sum(raw)
    for p, r in zip(parties, raw):
        p["seats"] = int(round(r / rs * seats_total))
    ranked = sorted(parties, key=lambda p: -p["seats"])
    gov_parties = [ranked[0]["id"]]
    seats = ranked[0]["seats"]
    for p in ranked[1:]:
        if seats * 2 > seats_total:
            break
        if p["family"] in ("right_pop", "regional") or abs(p["econ"] - ranked[0]["econ"]) > 1.0:
            continue
        gov_parties.append(p["id"])
        seats += p["seats"]
    year = 2026 + int(h(code, 80) * 4)
    return {
        "id": code, "government_type": GOV_TYPE[gov], "electoral_system": system,
        "threshold": 5.0 if system == "proportional" else 0.0,
        "seat_power": 2.0 if system == "majoritarian" else 1.0, "term_years": 5 if gov in ("pres", "auto", "hyb") else 4,
        "next_election": [year, 1 + int(h(code, 81) * 11)], "names": lang, "parties": parties,
        "government": gov_parties, "head_party": gov_parties[0], "support": [],
        "isolated": [p["id"] for p in parties if p["family"] == "right_pop" and gov in ("parl", "semi")],
        "seat_method": "dhondt", "turnout": 90.0 if gov == "auto" else round(55 + 25 * h(code, 82), 1),
        "last_election_year": year - (5 if gov in ("pres", "auto", "hyb") else 4), "estimated": True,
    }


def law_overrides(code, gov, grp, laws):
    """Startstufen grob nach Regierungsform und Wohlstand (sonst Standardstufe)."""
    out = {}
    ids = {l["id"]: l for l in laws}
    def setl(i, lv):
        if i in ids:
            out[i] = max(0, min(lv, len(ids[i]["levels"]) - 1))
    if gov == "auto":
        setl("press_freedom", 0)
        setl("referendums", 0)
        setl("same_sex_marriage", 0)
        setl("parliament_rights", 0)
        setl("compulsory_voting", 0)
    if grp in ("low", "lower"):
        setl("min_wage", 1)
        setl("dismissal", 1)
        setl("co2_price", 0)
        setl("pension_tax", 0)
    if gov in ("west", "pres") and "electoral_threshold" in ids:
        setl("electoral_threshold", 0)
    if gov in ("pres", "auto", "hyb"):
        setl("term_length", 1)
    return out


if __name__ == "__main__":
    main(sys.argv[1])
