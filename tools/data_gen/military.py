"""Erzeugt data/military/*.json. Aufruf aus dem Projektordner: python3 tools/data_gen/military.py"""
import json
from PIL import Image

prov = json.load(open("data/map/provinces.json"))
P = {p["id"]: p for p in prov["provinces"]}
by_name = {(p["country"], p["name"]): p["id"] for p in prov["provinces"]}
def pid(c, n): return by_name[(c, n)]

# Küstenprovinzen (Pixel grenzt ans Meer) = mögliche Häfen
import numpy as np
arr = np.asarray(Image.open("data/map/provinces.png").convert("RGB")).astype(np.int32)
ids = arr[:, :, 0] + 256 * arr[:, :, 1]
coast = set()
for a, b in ((ids[:, :-1], ids[:, 1:]), (ids[:, 1:], ids[:, :-1]), (ids[:-1, :], ids[1:, :]), (ids[1:, :], ids[:-1, :])):
    m = (a > 0) & (b == 0)
    coast |= {int(v) for v in np.unique(a[m]) if int(v) in P}

equipment = [
 {"id": "small_arms", "name": "Handwaffen und Ausrüstung", "cost_m": 0.012, "unit": "Sätze"},
 {"id": "trucks", "name": "LKW", "cost_m": 0.15, "unit": "Fahrzeuge"},
 {"id": "ifv", "name": "Schützenpanzer", "cost_m": 6.0, "unit": "Fahrzeuge"},
 {"id": "tanks", "name": "Kampfpanzer", "cost_m": 11.0, "unit": "Fahrzeuge"},
 {"id": "artillery", "name": "Artillerie", "cost_m": 8.0, "unit": "Geschütze"},
 {"id": "air_defense", "name": "Flugabwehrsysteme", "cost_m": 18.0, "unit": "Systeme"},
 {"id": "fighters", "name": "Kampfflugzeuge", "cost_m": 95.0, "unit": "Flugzeuge"},
 {"id": "transport_aircraft", "name": "Transportflugzeuge", "cost_m": 70.0, "unit": "Flugzeuge"},
 {"id": "warships", "name": "Kriegsschiffe", "cost_m": 650.0, "unit": "Schiffe"},
 {"id": "supplies", "name": "Munition, Treibstoff und Ersatzteile", "cost_m": 1.0, "unit": "Pakete"},
]

# Werte je Bataillon. soft/hard = Feuerkraft gegen ungepanzerte/gepanzerte Ziele,
# defense = Abwehr, breakthrough = Durchschlagskraft im Angriff, org = Organisation,
# speed = km pro Tag, supply = Versorgungspakete pro Tag im Krieg.
battalions = [
 {"id": "infantry", "name": "Infanterie", "men": 800, "equipment": {"small_arms": 800, "trucks": 25},
  "soft": 6, "hard": 1, "defense": 10, "breakthrough": 2, "hardness": 0.0, "org": 60, "speed": 25, "supply": 0.6, "air": 0},
 {"id": "motorized", "name": "Motorisierte Infanterie", "men": 750, "equipment": {"small_arms": 750, "trucks": 110},
  "soft": 6, "hard": 1, "defense": 9, "breakthrough": 3, "hardness": 0.1, "org": 55, "speed": 70, "supply": 0.9, "air": 0},
 {"id": "mechanized", "name": "Mechanisierte Infanterie", "men": 650, "equipment": {"small_arms": 650, "ifv": 44, "trucks": 20},
  "soft": 9, "hard": 4, "defense": 12, "breakthrough": 6, "hardness": 0.6, "org": 55, "speed": 60, "supply": 1.3, "air": 1},
 {"id": "armor", "name": "Panzer", "men": 450, "equipment": {"tanks": 44, "trucks": 30, "small_arms": 100},
  "soft": 12, "hard": 11, "defense": 6, "breakthrough": 16, "hardness": 0.85, "org": 40, "speed": 55, "supply": 1.9, "air": 0},
 {"id": "artillery", "name": "Artillerie", "men": 500, "equipment": {"artillery": 18, "trucks": 45, "small_arms": 200},
  "soft": 18, "hard": 4, "defense": 3, "breakthrough": 2, "hardness": 0.1, "org": 10, "speed": 40, "supply": 1.4, "air": 0},
 {"id": "air_defense", "name": "Flugabwehr", "men": 300, "equipment": {"air_defense": 6, "trucks": 25, "small_arms": 100},
  "soft": 2, "hard": 1, "defense": 3, "breakthrough": 1, "hardness": 0.2, "org": 10, "speed": 50, "supply": 0.5, "air": 12},
 {"id": "special_forces", "name": "Spezialkräfte", "men": 400, "equipment": {"small_arms": 400, "trucks": 20},
  "soft": 8, "hard": 2, "defense": 8, "breakthrough": 6, "hardness": 0.0, "org": 75, "speed": 35, "supply": 0.6, "air": 0},
]

templates = [
 {"id": "infantry_div", "name": "Infanteriedivision", "battalions": {"infantry": 6, "artillery": 2}},
 {"id": "motorized_div", "name": "Motorisierte Division", "battalions": {"motorized": 6, "artillery": 2, "air_defense": 1}},
 {"id": "mech_div", "name": "Mechanisierte Division", "battalions": {"mechanized": 4, "armor": 2, "artillery": 2, "air_defense": 1}},
 {"id": "armor_div", "name": "Panzerdivision", "battalions": {"armor": 4, "mechanized": 3, "artillery": 1, "air_defense": 1}},
 {"id": "special_div", "name": "Spezialkräfte-Brigade", "battalions": {"special_forces": 4}},
]

air = {"fighters_per_wing": 24}
mountain = ["CHE:*", "AUT:Tirol", "AUT:Vorarlberg", "AUT:Salzburg", "AUT:Kärnten", "AUT:Steiermark",
            "ITA:Aostatal", "ITA:Trentino-Südtirol", "ITA:Abruzzo", "FRA:Auvergne-Rhône-Alpes",
            "ESP:Asturias", "ESP:Cantabria", "ESP:Navarra", "GBR:Highlands und Inseln", "POL:Woiwodschaft Kleinpolen"]
urban = ["DEU:Berlin", "DEU:Hamburg", "DEU:Bremen", "AUT:Wien", "CZE:Prag", "GBR:London", "BEL:Brüssel",
         "ESP:Madrid", "FRA:Île-de-France", "CHE:Basel-Stadt", "CHE:Genf"]
terrain = {}
for spec, t in [(m, "mountain") for m in mountain] + [(u, "urban") for u in urban]:
    c, n = spec.split(":")
    if n == "*":
        for p in prov["provinces"]:
            if p["country"] == c and p["name"] not in ("Basel-Stadt", "Genf"): terrain[str(p["id"])] = t
    else:
        if (c, n) in by_name:
            terrain[str(pid(c, n))] = t

links = [
 ["DNK", "Sjælland", "DNK", "Syddanmark", "strait"],
 ["GBR", "Südostengland", "FRA", "Hauts-de-France", "strait"],
 ["GBR", "Nordirland", "GBR", "Südwest-Schottland", "sea"],
 ["ESP", "Balearen", "ESP", "Katalonien", "sea"],
 ["ESP", "Balearen", "ESP", "Valencia", "sea"],
 ["FRA", "Korsika", "FRA", "Provence-Alpes-Côte-d'Azur", "sea"],
 ["FRA", "Korsika", "ITA", "Sardinien", "sea"],
 ["ITA", "Sardinien", "ITA", "Latium", "sea"],
]
sea_links = [[pid(a, b), pid(c, d), t] for a, b, c, d, t in links]

caps = {"DEU": "Berlin", "FRA": "Île-de-France", "GBR": "London", "ITA": "Latium", "ESP": "Madrid",
        "POL": "Woiwodschaft Masowien", "NLD": "Noord-Holland", "BEL": "Brüssel", "CHE": "Bern", "AUT": "Wien",
        "CZE": "Prag", "DNK": "Hovedstaden"}
# Startstreitkräfte (vereinfacht, an echte Größenordnungen 2025 angelehnt)
forces = {
 "DEU": {"divisions": {"mech_div": 3, "armor_div": 2, "infantry_div": 2}, "fighters": 140, "warships": 17, "transport_aircraft": 50},
 "FRA": {"divisions": {"mech_div": 4, "armor_div": 1, "infantry_div": 3, "special_div": 1}, "fighters": 220, "warships": 20, "transport_aircraft": 60},
 "GBR": {"divisions": {"mech_div": 3, "armor_div": 1, "infantry_div": 3, "special_div": 1}, "fighters": 140, "warships": 17, "transport_aircraft": 45},
 "ITA": {"divisions": {"mech_div": 3, "armor_div": 1, "infantry_div": 4, "special_div": 1}, "fighters": 190, "warships": 18, "transport_aircraft": 35},
 "ESP": {"divisions": {"mech_div": 3, "armor_div": 1, "infantry_div": 4}, "fighters": 150, "warships": 12, "transport_aircraft": 30},
 "POL": {"divisions": {"mech_div": 5, "armor_div": 3, "infantry_div": 4}, "fighters": 90, "warships": 3, "transport_aircraft": 20},
 "NLD": {"divisions": {"mech_div": 2, "infantry_div": 1}, "fighters": 40, "warships": 6, "transport_aircraft": 10},
 "BEL": {"divisions": {"mech_div": 1, "infantry_div": 1}, "fighters": 40, "warships": 2, "transport_aircraft": 10},
 "CHE": {"divisions": {"mech_div": 2, "infantry_div": 3}, "fighters": 30, "warships": 0, "transport_aircraft": 5},
 "AUT": {"divisions": {"mech_div": 1, "infantry_div": 2}, "fighters": 15, "warships": 0, "transport_aircraft": 5},
 "CZE": {"divisions": {"mech_div": 1, "infantry_div": 1}, "fighters": 14, "warships": 0, "transport_aircraft": 5},
 "DNK": {"divisions": {"mech_div": 1, "infantry_div": 1}, "fighters": 30, "warships": 6, "transport_aircraft": 5},
}
# Übrige Länder der Welt (tools/data_gen/world.py) behalten ihre Einträge
countries = json.load(open("data/military/forces.json"))["countries"]
for c, f in forces.items():
    countries[c] = dict(f, capital=pid(c, caps[c]), reserve_factor=0.25)

json.dump({"_info": "Ausrüstung. cost_m = Stückpreis in Millionen Euro.", "equipment": equipment},
          open("data/military/equipment.json", "w"), ensure_ascii=False, indent=1)
json.dump({"_info": "Bataillonstypen (Bausteine der Divisionen) und Standard-Divisionsvorlagen.",
           "battalions": battalions, "templates": templates, "air": air},
          open("data/military/units.json", "w"), ensure_ascii=False, indent=1)
json.dump({"_info": "Gelände, Häfen und Seeverbindungen. strait = Brücke/Tunnel (über Land passierbar), sea = nur mit Schiffstransport.",
           "terrain": terrain, "ports": sorted(coast), "links": sea_links},
          open("data/military/geography.json", "w"), ensure_ascii=False, indent=1)
json.dump({"_info": "Startstreitkräfte je Land. reserve_factor = zusätzliche Ausrüstung im Lager (Anteil des Bedarfs).",
           "countries": countries}, open("data/military/forces.json", "w"), ensure_ascii=False, indent=1)
print(len(coast), "Häfen,", len(terrain), "Gelände-Einträge")
