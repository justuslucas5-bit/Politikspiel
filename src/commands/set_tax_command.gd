class_name SetTaxCommand
extends Command
## Ändert einen Steuersatz eines Landes.

var tax_id: String
var rate: float


func _init(p_country: String, p_tax: String, p_rate: float) -> void:
	country_id = p_country
	tax_id = p_tax
	rate = p_rate


func validate(state: GameState, defs: Definitions) -> String:
	if state.country(country_id) == null:
		return "Unbekanntes Land"
	if not defs.tax_index.has(tax_id):
		return "Unbekannte Steuer"
	var t: Dictionary = defs.tax_index[tax_id]
	if rate < float(t["min"]) - 0.0001 or rate > float(t["max"]) + 0.0001:
		return "%s muss zwischen %d %% und %d %% liegen" % [t["name"], roundi(float(t["min"]) * 100), roundi(float(t["max"]) * 100)]
	return ""


func execute(state: GameState, _defs: Definitions) -> void:
	var c := state.country(country_id)
	var old: float = c.taxes[tax_id]
	c.taxes[tax_id] = rate
	if tax_id == "vat":
		# Eine höhere Mehrwertsteuer kommt über einige Monate in den Preisen an.
		c.vat_shock_pending += 0.8 * ((1.0 + rate) / (1.0 + old) - 1.0)


func describe(defs: Definitions) -> String:
	return "%s: %s auf %.1f %%" % [country_id, defs.tax_name(tax_id), rate * 100.0]
