class_name ProductionCommand
extends Command
## Legt fest, wie das Beschaffungsbudget auf die Ausrüstung verteilt wird (Gewichte) und
## welcher Anteil des Verteidigungshaushalts in die Beschaffung geht.

var lines: Dictionary
var share: float


func _init(p_country: String, p_lines: Dictionary, p_share: float) -> void:
	country_id = p_country
	lines = p_lines.duplicate()
	share = p_share


func validate(state: GameState, defs: Definitions) -> String:
	var c := state.country(country_id)
	if c == null or c.military.is_empty():
		return "Unbekanntes Land"
	if share < 0.1 or share > 0.6:
		return "Der Beschaffungsanteil muss zwischen 10 % und 60 % liegen"
	for e in lines:
		if not defs.equipment_index.has(e):
			return "Unbekannte Ausrüstung"
		if float(lines[e]) < 0.0 or float(lines[e]) > 10.0:
			return "Gewichte müssen zwischen 0 und 10 liegen"
	return ""


func execute(state: GameState, _defs: Definitions) -> void:
	var c := state.country(country_id)
	for e in lines:
		c.military["lines"][e] = float(lines[e])
	if absf(share - float(c.military["procurement_share"])) > 0.001:
		c.military["procurement_share"] = share
		if c.programs.has("defense"):
			c.programs["defense"] = SetProgramsCommand.rebalanced(c.programs["defense"], "procurement", share)


func describe(_defs: Definitions) -> String:
	return "%s: Rüstungsproduktion angepasst (Beschaffung %d %%)" % [country_id, roundi(share * 100.0)]
