class_name Definitions
extends RefCounted
## Unveränderliche Spieldaten aus dem Ordner data/ (Länder-Startwerte, Gruppen, Sektoren,
## Haushaltsposten, Karte). Werden einmal geladen und von allen Systemen gelesen.

const DATA_DIR := "res://data"

var countries: Dictionary = {}       ## ID -> Startwerte (Dictionary aus JSON)
var groups: Array = []               ## Bevölkerungsgruppen
var group_index: Dictionary = {}     ## Gruppen-ID -> Dictionary
var issues: Dictionary = {}          ## Themen-ID -> Name
var sectors: Array = []
var sector_data: Dictionary = {}     ## Branchen, Nachfrage-Mischung (data/economy/sectors.json)
var structure: Dictionary = {}       ## Wirtschaftsstruktur je Land (data/economy/structure.json)
var budget_items: Array = []
var budget_index: Dictionary = {}
var taxes: Array = []
var tax_index: Dictionary = {}
var allowances: Array = []            ## Freibeträge (Grundfreibetrag, Vermögen, Erbschaft)
var allowance_index: Dictionary = {}
var debt_maturity: Dictionary = {}   ## Land -> durchschnittliche Laufzeit der Staatsschulden (Jahre)
var budget_carve: Dictionary = {}    ## Verkehr und Pflege: Startanteile, aus anderen Ressorts herausgelöst
var tax_bases: Dictionary = {}       ## Bemessungsgrundlagen je Land (data/economy/tax_bases.json)
var map: Dictionary = {}             ## Inhalt von provinces.json
var laws: Array = []                 ## Gesetze (data/politics/laws.json)
var law_index: Dictionary = {}
var interest_groups: Array = []      ## Verbände und Interessengruppen (data/politics/interest_groups.json)
var projects: Dictionary = {}      ## Bauprojekte (data/economy/projects.json)
var packages: Array = []           ## vorgefertigte Reformpakete (data/politics/packages.json)
var families: Dictionary = {}        ## Parteifamilien
var government_types: Dictionary = {}
var politics: Dictionary = {}        ## Land-ID -> Startwerte Politik (Parteien, Regierung, Gesetze)
var names: Dictionary = {}           ## Sprache -> {first, last}
var equipment: Array = []            ## Militärische Ausrüstung
var equipment_index: Dictionary = {}
var battalions: Dictionary = {}      ## Bataillonstyp -> Werte
var battalion_order: Array = []
var templates: Array = []            ## Standard-Divisionsvorlagen
var forces: Dictionary = {}          ## Land -> Startstreitkräfte
var terrain: Dictionary = {}         ## Provinz-ID -> "mountain" / "urban"
var ports: Dictionary = {}           ## Provinz-ID -> true
var graph: Dictionary = {}           ## Provinz-ID -> Array von [Nachbar, km, Art ("land", "strait", "sea")]
var province_center: Dictionary = {} ## Provinz-ID -> Vector2 (Kartenpixel)
var province_names: Dictionary = {}  ## Provinz-ID -> Name
var diplomacy: Dictionary = {}       ## Organisationen, Persönlichkeiten, Verträge, Handelsanteile (data/diplomacy)
var programs: Array = []             ## Unterposten der Ressorts (data/economy/programs.json)
var program_index: Dictionary = {}
var ministry_programs: Dictionary = {} ## Ressort -> Array von Programm-IDs
var social: Dictionary = {}           ## Sozialgesetze und Demografie (data/economy/social.json)
var social_levers: Array = []
var social_lever_index: Dictionary = {}


static func load_all() -> Definitions:
	var d := Definitions.new()
	var dir := DirAccess.open(DATA_DIR + "/countries")
	assert(dir != null, "Ordner data/countries fehlt")
	var files := dir.get_files()
	files.sort()
	for file in files:
		if file.ends_with(".json"):
			var c: Dictionary = load_json(DATA_DIR + "/countries/" + file)
			d.countries[c["id"]] = c
	var g := load_json(DATA_DIR + "/population/groups.json")
	d.groups = g["groups"]
	d.issues = g["issues"]
	for group in d.groups:
		d.group_index[group["id"]] = group
	d.sector_data = load_json(DATA_DIR + "/economy/sectors.json")
	d.projects = load_json(DATA_DIR + "/economy/projects.json")
	d.sectors = d.sector_data["sectors"]
	d.structure = load_json(DATA_DIR + "/economy/structure.json")
	var b := load_json(DATA_DIR + "/economy/budget.json")
	d.budget_items = b["items"]
	d.taxes = b["taxes"]
	d.allowances = b.get("allowances", [])
	d.budget_carve = b.get("carve_out", {})
	d.debt_maturity = b.get("debt_maturity", {})
	for a in d.allowances:
		d.allowance_index[a["id"]] = a
	d.tax_bases = load_json(DATA_DIR + "/economy/tax_bases.json")
	for item in d.budget_items:
		d.budget_index[item["id"]] = item
	for tax in d.taxes:
		d.tax_index[tax["id"]] = tax
	d.map = load_json(DATA_DIR + "/map/provinces.json")
	d.laws = load_json(DATA_DIR + "/politics/laws.json")["laws"]
	for law in d.laws:
		d.law_index[law["id"]] = law
	d.interest_groups = load_json(DATA_DIR + "/politics/interest_groups.json")["groups"]
	d.packages = load_json(DATA_DIR + "/politics/packages.json")["packages"]
	d.families = load_json(DATA_DIR + "/politics/families.json")["families"]
	d.government_types = load_json(DATA_DIR + "/politics/government_types.json")["types"]
	d.names = load_json(DATA_DIR + "/politics/names.json")["names"]
	for id in d.countries:
		d.politics[id] = load_json(DATA_DIR + "/politics/countries/" + id + ".json")
	d._load_military()
	d.diplomacy = load_json(DATA_DIR + "/diplomacy/diplomacy.json")
	d.programs = load_json(DATA_DIR + "/economy/programs.json")["programs"]
	for pr in d.programs:
		d.program_index[pr["id"]] = pr
		if not d.ministry_programs.has(pr["ministry"]):
			d.ministry_programs[pr["ministry"]] = []
		d.ministry_programs[pr["ministry"]].append(pr["id"])
	d.social = load_json(DATA_DIR + "/economy/social.json")
	d.social_levers = d.social["levers"]
	for lv in d.social_levers:
		d.social_lever_index[lv["id"]] = lv
	return d


func _load_military() -> void:
	equipment = load_json(DATA_DIR + "/military/equipment.json")["equipment"]
	for e in equipment:
		equipment_index[e["id"]] = e
	var u := load_json(DATA_DIR + "/military/units.json")
	for b in u["battalions"]:
		battalions[b["id"]] = b
		battalion_order.append(b["id"])
	templates = u["templates"]
	forces = load_json(DATA_DIR + "/military/forces.json")["countries"]
	var geo := load_json(DATA_DIR + "/military/geography.json")
	for k in geo["terrain"]:
		terrain[int(k)] = geo["terrain"][k]
	for p in geo["ports"]:
		ports[int(p)] = true
	# Provinznetz für Bewegung und Nachschub
	var kmpp := float(map.get("km_per_pixel", 1.4))
	for p in map["provinces"]:
		province_center[int(p["id"])] = Vector2(float(p["label"][0]), float(p["label"][1]))
		province_names[int(p["id"])] = String(p["name"])
	for p in map["provinces"]:
		var id := int(p["id"])
		var edges := []
		for n in p["neighbors"]:
			if province_center.has(int(n)):
				edges.append([int(n), province_center[id].distance_to(province_center[int(n)]) * kmpp, "land"])
		graph[id] = edges
	for l in geo["links"]:
		var a := int(l[0])
		var b := int(l[1])
		var km: float = province_center[a].distance_to(province_center[b]) * kmpp
		graph[a].append([b, km, l[2]])
		graph[b].append([a, km, l[2]])


static func load_json(path: String) -> Dictionary:
	var text := FileAccess.get_file_as_string(path)
	assert(text != "", "Datei fehlt oder ist leer: " + path)
	var parsed: Variant = JSON.parse_string(text)
	assert(parsed is Dictionary, "Ungültiges JSON: " + path)
	return parsed


func country_ids() -> PackedStringArray:
	var ids := PackedStringArray(countries.keys())
	ids.sort()
	return ids


func province_count() -> int:
	return (map["provinces"] as Array).size()


func budget_name(id: String) -> String:
	return String(budget_index.get(id, {}).get("name", id))


func tax_name(id: String) -> String:
	return String(tax_index.get(id, {}).get("name", id))
