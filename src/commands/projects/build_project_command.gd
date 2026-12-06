class_name BuildProjectCommand
extends Command
## Gibt ein Bauprojekt in Auftrag (Windpark, Kraftwerk, Wohnungen ...). Kosten laufen über die Bauzeit.

var project_id: String


func _init(p_country: String, p_project: String) -> void:
	country_id = p_country
	project_id = p_project


func validate(state: GameState, defs: Definitions) -> String:
	var c := state.country(country_id)
	if c == null:
		return "Unbekanntes Land"
	return ProjectSystem.new(defs).can_build(state, c, project_id)


func execute(state: GameState, defs: Definitions) -> void:
	ProjectSystem.new(defs).start(state, state.country(country_id), project_id)


func describe(_defs: Definitions) -> String:
	return "%s: Bauprojekt %s" % [country_id, project_id]
