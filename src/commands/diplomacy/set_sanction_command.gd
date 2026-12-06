class_name SetSanctionCommand
extends Command
## Sanktionen gegen ein Land verhängen, verschärfen oder aufheben (Stufe 0 bis 3).
## Kostet beide Seiten Handel. Innerhalb der EU sind nur gezielte Sanktionen möglich (Binnenmarkt).

const CAPITAL_PER_LEVEL := 3.0

var target: String
var level: int
var retaliation: bool


func _init(p_country: String, p_target: String, p_level: int, p_retaliation: bool = false) -> void:
	country_id = p_country
	target = p_target
	level = p_level
	retaliation = p_retaliation


func validate(state: GameState, defs: Definitions) -> String:
	var c := state.country(country_id)
	if c == null or state.country(target) == null or target == country_id:
		return "Unbekanntes Land"
	if level < 0 or level >= (defs.diplomacy["sanction_levels"] as Array).size():
		return "Unbekannte Stufe"
	if level == DiplomacySystem.sanction(state, country_id, target):
		return "Diese Stufe gilt bereits"
	if level > 1 and DiplomacySystem.in_org(state, "EU", country_id) and DiplomacySystem.in_org(state, "EU", target):
		return "Innerhalb der EU sind nur gezielte Sanktionen möglich (gemeinsamer Binnenmarkt)."
	var cost := _cost(state)
	if state.is_player(country_id) and not c.politics.is_empty() and float(c.politics["capital"]) < cost:
		return "Zu wenig politisches Kapital (%d nötig)." % int(cost)
	return ""


func _cost(state: GameState) -> float:
	return CAPITAL_PER_LEVEL * maxi(0, level - DiplomacySystem.sanction(state, country_id, target))


func execute(state: GameState, defs: Definitions) -> void:
	var c := state.country(country_id)
	var d := DiplomacySystem.data(state)
	var k := country_id + ">" + target
	var old := DiplomacySystem.sanction(state, country_id, target)
	if state.is_player(country_id) and not c.politics.is_empty():
		c.politics["capital"] = float(c.politics["capital"]) - _cost(state)
	if level == 0:
		d["sanctions"].erase(k)
		d.get("retaliation", {}).erase(k)
	else:
		d["sanctions"][k] = level
		if retaliation:
			d.get_or_add("retaliation", {})[k] = true
	d.get_or_add("sanction_month", {})[k] = state.date.month_index()
	var rel: Dictionary = d["relations"]
	var pk := DiplomacySystem.pair(country_id, target)
	rel[pk] = DiplomacySystem.relation(state, country_id, target) - 6.0 * (level - old)
	DiplomacySystem.touch(state, country_id, target)
	var name: String = defs.diplomacy["sanction_levels"][level]["name"]
	var t := state.country(target)
	if level == 0:
		state.add_event(target, "%s hebt die Sanktionen gegen %s auf." % [c.name, t.name], 1)
		state.add_event(country_id, "%s hebt die Sanktionen gegen %s auf." % [c.name, t.name], 0)
	else:
		state.add_event(target, "%s verhängt %s gegen %s." % [c.name, name, t.name], 2 if level > old else 1)
		if target != state.player_country:
			state.add_event(country_id, "%s verhängt %s gegen %s." % [c.name, name, t.name], 1)


func describe(defs: Definitions) -> String:
	return "%s: Sanktionen gegen %s auf Stufe '%s'" % [country_id, target, defs.diplomacy["sanction_levels"][level]["name"]]
