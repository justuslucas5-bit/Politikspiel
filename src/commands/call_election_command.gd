class_name CallElectionCommand
extends Command
## Vorgezogene Neuwahl ansetzen (in zwei Monaten).

const COST := 15.0


func _init(p_country: String) -> void:
	country_id = p_country


func validate(state: GameState, defs: Definitions) -> String:
	var c := state.country(country_id)
	if c == null or c.politics.is_empty():
		return "Unbekanntes Land"
	if not defs.government_types[c.politics["gov_type"]]["early_election"]:
		return "Diese Regierungsform kennt keine vorgezogenen Neuwahlen"
	if c.politics["early"]:
		return "Neuwahlen sind bereits angesetzt"
	var ne: Array = c.politics["next_election"]
	if int(ne[0]) * 12 + int(ne[1]) - (state.date.year * 12 + state.date.month) <= 3:
		return "Die reguläre Wahl steht ohnehin bevor"
	if float(c.politics["capital"]) < COST:
		return "Zu wenig politisches Kapital (%d nötig)" % int(COST)
	return ""


func execute(state: GameState, defs: Definitions) -> void:
	var c := state.country(country_id)
	c.politics["capital"] = float(c.politics["capital"]) - COST
	PoliticsSystem.new(defs).schedule_early_election(state, c, "Die Regierung setzt Neuwahlen an. Gewählt wird in zwei Monaten.")


func describe(_defs: Definitions) -> String:
	return "%s: vorgezogene Neuwahl" % country_id
