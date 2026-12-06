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
var budget_items: Array = []
var budget_index: Dictionary = {}
var taxes: Array = []
var tax_index: Dictionary = {}
var map: Dictionary = {}             ## Inhalt von provinces.json
var laws: Array = []                 ## Gesetze (data/politics/laws.json)
var law_index: Dictionary = {}
var families: Dictionary = {}        ## Parteifamilien
var government_types: Dictionary = {}
var politics: Dictionary = {}        ## Land-ID -> Startwerte Politik (Parteien, Regierung, Gesetze)
var names: Dictionary = {}           ## Sprache -> {first, last}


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
	d.sectors = load_json(DATA_DIR + "/economy/sectors.json")["sectors"]
	var b := load_json(DATA_DIR + "/economy/budget.json")
	d.budget_items = b["items"]
	d.taxes = b["taxes"]
	for item in d.budget_items:
		d.budget_index[item["id"]] = item
	for tax in d.taxes:
		d.tax_index[tax["id"]] = tax
	d.map = load_json(DATA_DIR + "/map/provinces.json")
	d.laws = load_json(DATA_DIR + "/politics/laws.json")["laws"]
	for law in d.laws:
		d.law_index[law["id"]] = law
	d.families = load_json(DATA_DIR + "/politics/families.json")["families"]
	d.government_types = load_json(DATA_DIR + "/politics/government_types.json")["types"]
	d.names = load_json(DATA_DIR + "/politics/names.json")["names"]
	for id in d.countries:
		d.politics[id] = load_json(DATA_DIR + "/politics/countries/" + id + ".json")
	return d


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
