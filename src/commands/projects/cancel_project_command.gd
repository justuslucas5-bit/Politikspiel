class_name CancelProjectCommand
extends Command
## Bricht eine Baustelle ab. Was bisher ausgegeben wurde, ist verloren.

var uid: int


func _init(p_country: String, p_uid: int) -> void:
	country_id = p_country
	uid = p_uid


func validate(state: GameState, _defs: Definitions) -> String:
	var c := state.country(country_id)
	if c == null:
		return "Unbekanntes Land"
	for a in c.projects.get("active", []):
		if int(a["uid"]) == uid:
			return ""
	return "Diese Baustelle gibt es nicht mehr"


func execute(state: GameState, defs: Definitions) -> void:
	ProjectSystem.new(defs).cancel(state.country(country_id), uid)


func describe(_defs: Definitions) -> String:
	return "%s: Baustelle %d abbrechen" % [country_id, uid]
