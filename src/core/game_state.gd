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
var command_log: Array = []                  ## letzte Befehle als Text

## Ereignisse dieses Tages, werden nach jedem Tag an die Oberfläche weitergegeben.
var pending_events: Array = []


func country(id: String) -> CountryState:
	return countries.get(id) as CountryState


func player() -> CountryState:
	return country(player_country)


func is_player(id: String) -> bool:
	return id == player_country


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
	return s
