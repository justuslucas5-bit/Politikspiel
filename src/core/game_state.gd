class_name GameState
extends RefCounted
## Der gesamte veränderliche Spielzustand. Nur Daten, keine Logik.
## Speichern heißt: to_dict() in eine Datei schreiben.

const SAVE_VERSION := 1

var date: GameDate = GameDate.new()
var player_country: String = ""
var country_ids: PackedStringArray = []      ## feste Reihenfolge = feste Rechenreihenfolge
var countries: Dictionary = {}               ## ID -> CountryState
var province_owner: PackedStringArray = []   ## Index = Provinznummer, Wert = Land-ID
var world: Dictionary = {}                   ## globale Werte (Zentralbanken, Weltmarkt)
var province_controller: PackedStringArray = [] ## wer eine Provinz gerade kontrolliert (im Krieg besetzt)
var units: Dictionary = {}                   ## Divisions-ID -> Division (Dictionary)
var wars: Array = []                         ## laufende Kriege
var next_unit_id: int = 1
var command_log: Array = []                  ## letzte Befehle als Text

## Ereignisse dieses Tages, werden nach jedem Tag an die Oberfläche weitergegeben.
var pending_events: Array = []


func country(id: String) -> CountryState:
	return countries.get(id) as CountryState


func player() -> CountryState:
	return country(player_country)


func is_player(id: String) -> bool:
	return id == player_country


## Liegen zwei Länder miteinander im Krieg?
func at_war(a: String, b: String) -> bool:
	for w in wars:
		if (a in w["attackers"] and b in w["defenders"]) or (b in w["attackers"] and a in w["defenders"]):
			return true
	return false


## Kämpfen zwei Länder im selben Krieg auf derselben Seite?
func co_belligerent(a: String, b: String) -> bool:
	if a == b:
		return false
	for w in wars:
		if (a in w["attackers"] and b in w["attackers"]) or (a in w["defenders"] and b in w["defenders"]):
			return true
	return false


## Dürfen Truppen von a durch das Gebiet von b ziehen? (Militärkooperation, Bündnis, gemeinsamer Krieg)
func has_access(a: String, b: String) -> bool:
	if a == b:
		return true
	var acc: Dictionary = world.get("diplomacy", {}).get("access", {})
	return acc.has(a + "|" + b if a < b else b + "|" + a) or co_belligerent(a, b)


func enemies_of(id: String) -> PackedStringArray:
	var out := PackedStringArray()
	for w in wars:
		var side: Array = []
		if id in w["attackers"]:
			side = w["defenders"]
		elif id in w["defenders"]:
			side = w["attackers"]
		for e in side:
			if not out.has(e):
				out.append(e)
	return out


func add_event(country_id: String, text: String, level: int = 0) -> void:
	pending_events.append({"country": country_id, "text": text, "level": level, "date": date.format_long()})


func log_command(text: String) -> void:
	command_log.append("%s: %s" % [date.format_long(), text])
	if command_log.size() > 200:
		command_log.pop_front()


func to_dict() -> Dictionary:
	var cs := {}
	for id in country_ids:
		cs[id] = country(id).to_dict()
	return {
		"version": SAVE_VERSION,
		"date": date.to_dict(),
		"player_country": player_country,
		"country_ids": Array(country_ids),
		"countries": cs,
		"province_owner": Array(province_owner),
		"world": world.duplicate(true),
		"command_log": command_log.duplicate(),
		"province_controller": Array(province_controller),
		"units": units.duplicate(true),
		"wars": wars.duplicate(true),
		"next_unit_id": next_unit_id,
	}


static func from_dict(d: Dictionary) -> GameState:
	var s := GameState.new()
	s.date = GameDate.from_dict(d["date"])
	s.player_country = String(d["player_country"])
	s.country_ids = PackedStringArray(d["country_ids"])
	for id in s.country_ids:
		s.countries[id] = CountryState.from_dict(d["countries"][id])
	s.province_owner = PackedStringArray(d["province_owner"])
	s.world = (d["world"] as Dictionary).duplicate(true)
	s.command_log = (d.get("command_log", []) as Array).duplicate()
	s.province_controller = PackedStringArray(d.get("province_controller", d["province_owner"]))
	s.units = (d.get("units", {}) as Dictionary).duplicate(true)
	s.wars = (d.get("wars", []) as Array).duplicate(true)
	s.next_unit_id = int(d.get("next_unit_id", 1))
	return s
