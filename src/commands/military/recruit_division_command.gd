class_name RecruitDivisionCommand
extends Command
## Stellt eine neue Division nach einer Vorlage auf. Braucht Personal und die volle Ausrüstung
## aus dem Lager. Die Division ist nach der Ausbildung (90 Tage) in der Hauptstadt einsatzbereit.

var template_id: String


func _init(p_country: String, p_template: String) -> void:
	country_id = p_country
	template_id = p_template


func validate(state: GameState, defs: Definitions) -> String:
	var c := state.country(country_id)
	if c == null or c.military.is_empty():
		return "Unbekanntes Land"
	return MilitarySystem.new(defs).recruit_problem(state, c, template_id)


func execute(state: GameState, defs: Definitions) -> void:
	var c := state.country(country_id)
	var u := MilitarySystem.new(defs).recruit(state, c, template_id)
	state.add_event(c.id, "%s wird aufgestellt. Ausbildung: %d Tage." % [u["name"], MilitarySystem.TRAINING_DAYS], 0)


func describe(_defs: Definitions) -> String:
	return "%s: neue Division (%s)" % [country_id, template_id]
