class_name JoinWarCommand
extends Command
## An der Seite eines Landes in einen laufenden Krieg eintreten (Beistand).

const CAPITAL_COST := 15.0

var ally: String
var enemy: String


func _init(p_country: String, p_ally: String, p_enemy: String) -> void:
	country_id = p_country
	ally = p_ally
	enemy = p_enemy


func validate(state: GameState, _defs: Definitions) -> String:
	var c := state.country(country_id)
	if c == null or state.country(ally) == null or state.country(enemy) == null:
		return "Unbekanntes Land"
	if country_id == enemy or country_id == ally:
		return "Unmöglich"
	if not state.at_war(ally, enemy):
		return "%s und %s sind nicht im Krieg" % [state.country(ally).name, state.country(enemy).name]
	if state.at_war(country_id, enemy):
		return "Wir kämpfen bereits gegen %s" % state.country(enemy).name
	if state.co_belligerent(country_id, enemy):
		return "Wir kämpfen auf der Seite von %s" % state.country(enemy).name
	if state.is_player(country_id) and not c.politics.is_empty() and float(c.politics["capital"]) < CAPITAL_COST:
		return "Zu wenig politisches Kapital (%d nötig)." % int(CAPITAL_COST)
	return ""


func execute(state: GameState, _defs: Definitions) -> void:
	var c := state.country(country_id)
	if state.is_player(country_id) and not c.politics.is_empty():
		c.politics["capital"] = float(c.politics["capital"]) - CAPITAL_COST
	for w in state.wars:
		var side := ""
		if ally in w["attackers"] and enemy in w["defenders"]:
			side = "attackers"
		elif ally in w["defenders"] and enemy in w["attackers"]:
			side = "defenders"
		if side != "" and not country_id in w[side]:
			w[side].append(country_id)
	# Wer einem angegriffenen Land beisteht, findet Rückhalt in der Bevölkerung
	if not c.military.is_empty():
		c.military["rally"] = float(c.military.get("rally", 0.0)) + (3.0 if state.co_belligerent(country_id, ally) else 0.0)
	var text := "%s tritt an der Seite von %s in den Krieg gegen %s ein." % [c.name, state.country(ally).name, state.country(enemy).name]
	state.add_event(country_id, text, 2)
	state.add_event(enemy, text, 2)
	if not state.is_player(country_id):
		state.add_event(ally, text, 1)


func describe(_defs: Definitions) -> String:
	return "%s tritt an der Seite von %s in den Krieg gegen %s ein" % [country_id, ally, enemy]
