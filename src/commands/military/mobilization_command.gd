class_name MobilizationCommand
extends Command
## Mobilmachung: mehr Personal und Rüstungsindustrie, aber weniger Arbeitskräfte und unbeliebt.

var level: int


func _init(p_country: String, p_level: int) -> void:
	country_id = p_country
	level = p_level


func validate(state: GameState, _defs: Definitions) -> String:
	var c := state.country(country_id)
	if c == null or c.military.is_empty():
		return "Unbekanntes Land"
	if level < 0 or level >= MilitarySystem.MOBILIZATION.size():
		return "Unbekannte Stufe"
	if level == int(c.military["mobilization"]):
		return "Diese Stufe gilt bereits"
	return ""


func execute(state: GameState, _defs: Definitions) -> void:
	var c := state.country(country_id)
	c.military["mobilization"] = level
	state.add_event(c.id, "%s: %s." % [c.name, MilitarySystem.MOBILIZATION[level]["name"]], 1 if level > 0 else 0)


func describe(_defs: Definitions) -> String:
	return "%s: %s" % [country_id, MilitarySystem.MOBILIZATION[level]["name"]]
