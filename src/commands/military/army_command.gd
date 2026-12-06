class_name ArmyCommand
extends Command
## Armeen verwalten: anlegen, Divisionen zuweisen, Befehl (keiner / Front halten / Angreifen),
## Gegner und Angriffsziel festlegen, auflösen.

var action: String       ## "create", "assign", "order", "delete"
var army_id: String
var data: Dictionary


func _init(p_country: String, p_action: String, p_army: String = "", p_data: Dictionary = {}) -> void:
	country_id = p_country
	action = p_action
	army_id = p_army
	data = p_data.duplicate(true)


func validate(state: GameState, _defs: Definitions) -> String:
	var c := state.country(country_id)
	if c == null or c.military.is_empty():
		return "Unbekanntes Land"
	if action != "create" and not c.military["armies"].has(army_id):
		return "Unbekannte Armee"
	match action:
		"create":
			if (c.military["armies"] as Dictionary).size() >= 8:
				return "Höchstens 8 Armeen"
		"assign":
			for id in data.get("units", []):
				if not state.units.has(id) or state.units[id]["country"] != country_id:
					return "Fremde oder unbekannte Division"
		"order":
			if not (String(data.get("order", "")) in ["none", "hold", "fortify", "reserve", "prepare", "attack"]):
				return "Unbekannter Befehl"
			var enemy := String(data.get("enemy", ""))
			if data.get("order", "") != "none" and enemy != "" and not state.at_war(country_id, enemy):
				return "Mit diesem Land herrscht kein Krieg"
		"delete":
			pass
		_:
			return "Unbekannte Aktion"
	return ""


func execute(state: GameState, defs: Definitions) -> void:
	var c := state.country(country_id)
	var armies: Dictionary = c.military["armies"]
	match action:
		"create":
			var n := armies.size() + 1
			MilitarySystem.new(defs).create_army(c, String(data.get("name", "%d. Armee" % n)), [])
		"assign":
			for id in data.get("units", []):
				var u: Dictionary = state.units[id]
				if u["army"] != "" and armies.has(u["army"]):
					(armies[u["army"]]["divisions"] as Array).erase(id)
				u["army"] = army_id
				armies[army_id]["divisions"].append(id)
		"order":
			var a: Dictionary = armies[army_id]
			a["order"] = data["order"]
			if data.has("air"):
				a["air"] = String(data["air"])
			a["enemy"] = String(data.get("enemy", a["enemy"]))
			if data.has("objective"):
				a["objective"] = int(data["objective"])
			if a["order"] != "none" and a["enemy"] == "":
				var en := state.enemies_of(country_id)
				if not en.is_empty():
					a["enemy"] = en[0]
			# Ohne eigenes Ziel: Richtung gegnerische Hauptstadt
			if a["order"] == "attack" and int(a["objective"]) <= 0 and a["enemy"] != "":
				a["objective"] = int(state.country(a["enemy"]).military["capital"])
		"delete":
			for id in armies[army_id]["divisions"]:
				if state.units.has(id):
					state.units[id]["army"] = ""
			armies.erase(army_id)


func describe(_defs: Definitions) -> String:
	return "%s: Armee %s (%s)" % [country_id, army_id, action]
