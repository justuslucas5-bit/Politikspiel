class_name DeclareWarCommand
extends Command
## Kriegserklärung. Kostet politisches Kapital und Zustimmung (Angriffskrieg).

const CAPITAL_COST := 30.0

var target: String


func _init(p_country: String, p_target: String) -> void:
	country_id = p_country
	target = p_target


func validate(state: GameState, _defs: Definitions) -> String:
	var c := state.country(country_id)
	if c == null or state.country(target) == null or target == country_id:
		return "Unbekanntes Land"
	if state.at_war(country_id, target):
		return "Wir sind bereits im Krieg mit %s" % state.country(target).name
	if not c.politics.is_empty() and float(c.politics["capital"]) < CAPITAL_COST:
		return "Zu wenig politisches Kapital (%d nötig). Ein Krieg muss politisch vorbereitet werden." % int(CAPITAL_COST)
	return ""


func execute(state: GameState, defs: Definitions) -> void:
	var c := state.country(country_id)
	if not c.politics.is_empty():
		c.politics["capital"] = float(c.politics["capital"]) - CAPITAL_COST
	MilitarySystem.new(defs).declare_war(state, country_id, target)


func describe(_defs: Definitions) -> String:
	return "%s erklärt %s den Krieg" % [country_id, target]
