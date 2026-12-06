class_name MoveCommand
extends Command
## Bewegt Divisionen in eine Provinz. Liegt der Feind direkt nebenan, wird daraus ein Angriff.
## Divisionen, die so einen Einzelbefehl bekommen, verlassen ihre Armee nicht, aber die Armee
## überschreibt den Befehl, solange sie "Front halten" oder "Angreifen" ausführt.

var unit_ids: Array
var province: int
var attack: bool


func _init(p_country: String, p_units: Array, p_province: int, p_attack: bool = false) -> void:
	country_id = p_country
	unit_ids = p_units.duplicate()
	province = p_province
	attack = p_attack


func validate(state: GameState, defs: Definitions) -> String:
	if unit_ids.is_empty():
		return "Keine Division ausgewählt"
	if province < 1 or province >= state.province_controller.size():
		return "Unbekannte Provinz"
	var ops := MilitarySystem.new(defs).ops
	if not ops.passable(state, country_id, province):
		return "Dorthin können unsere Truppen nicht (fremdes Land ohne Krieg)"
	var any := false
	for id in unit_ids:
		if not state.units.has(id) or state.units[id]["country"] != country_id:
			return "Fremde oder unbekannte Division"
		var u: Dictionary = state.units[id]
		if int(u["training"]) > 0:
			continue
		if int(u["province"]) == province or not ops.find_path(state, u, province).is_empty():
			any = true
	if not any:
		return "Kein Weg dorthin (oder alle Divisionen noch in Ausbildung)"
	return ""


func execute(state: GameState, defs: Definitions) -> void:
	var ops := MilitarySystem.new(defs).ops
	for id in unit_ids:
		var u: Dictionary = state.units[id]
		if int(u["training"]) > 0:
			continue
		var enemy_here := state.province_controller[province] != country_id
		if enemy_here and ops.adjacent(int(u["province"]), province):
			u["target"] = province
			u["path"] = []
		else:
			u["target"] = -1
			u["path"] = ops.find_path(state, u, province)
		# Einzelbefehl: Division aus der Armee lösen, damit die Armee sie nicht zurückholt
		if u["army"] != "":
			var a: Dictionary = state.country(country_id).military["armies"].get(u["army"], {})
			if not a.is_empty() and a["order"] != "none":
				(a["divisions"] as Array).erase(id)
				u["army"] = ""


func describe(defs: Definitions) -> String:
	return "%s: %d Divisionen nach %s" % [country_id, unit_ids.size(), defs.province_names.get(province, "?")]
