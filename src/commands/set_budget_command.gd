class_name SetBudgetCommand
extends Command
## Ändert einen Haushaltsposten (in Prozent des Produktionspotenzials).

var item_id: String
var pct: float


func _init(p_country: String, p_item: String, p_pct: float) -> void:
	country_id = p_country
	item_id = p_item
	pct = p_pct


func validate(state: GameState, defs: Definitions) -> String:
	if state.country(country_id) == null:
		return "Unbekanntes Land"
	if not defs.budget_index.has(item_id):
		return "Unbekannter Haushaltsposten"
	var max_pct := float(defs.budget_index[item_id]["max_pct"])
	if pct < 0.0 or pct > max_pct + 0.0001:
		return "%s muss zwischen 0 und %.0f %% des BIP liegen" % [defs.budget_name(item_id), max_pct]
	return ""


func execute(state: GameState, _defs: Definitions) -> void:
	state.country(country_id).budget[item_id] = pct


func describe(defs: Definitions) -> String:
	return "%s: %s auf %.2f %% des BIP" % [country_id, defs.budget_name(item_id), pct]
