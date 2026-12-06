class_name SetAllowanceCommand
extends Command
## Ändert einen Freibetrag (Grundfreibetrag der Einkommensteuer, Freibetrag der Vermögen- oder
## Erbschaftsteuer). Wie bei Steuern: begrenzter Schritt, ein Quartal Sperrfrist, politisches Kapital.

var allowance_id: String
var value: float


func _init(p_country: String, p_id: String, p_value: float) -> void:
	country_id = p_country
	allowance_id = p_id
	value = p_value


func validate(state: GameState, defs: Definitions) -> String:
	var c := state.country(country_id)
	if c == null:
		return "Unbekanntes Land"
	if not defs.allowance_index.has(allowance_id):
		return "Unbekannter Freibetrag"
	var a: Dictionary = defs.allowance_index[allowance_id]
	var r := FiscalRules.allowance_range(defs, c, allowance_id)
	if value < r.x - 0.5 or value > r.y + 0.5:
		return "%s: pro Beschluss höchstens %s € Änderung" % [a["name"], Fmt.number(float(a["step"]) * 3.0, 0)]
	var wait := FiscalRules.cooldown_left(state, c, "allow_" + allowance_id)
	if wait > 0:
		return "%s wurde gerade erst geändert. Nächste Änderung in %d Monat%s möglich." % [a["name"], wait, "" if wait == 1 else "en"]
	var cost := FiscalRules.allowance_cost(defs, c, allowance_id, value)
	if cost > FiscalRules.capital(c) + 0.001:
		return "Zu wenig politisches Kapital (%d nötig)" % ceili(cost)
	return ""


func execute(state: GameState, defs: Definitions) -> void:
	var c := state.country(country_id)
	FiscalRules.mark_changed(state, c, "allow_" + allowance_id)
	var old := float(c.allowances.get(allowance_id, 0.0))
	# Höhere Freibeträge sind Steuersenkungen: Position auf der Wirtschaftsachse
	var scale := 1.0 / maxf(1.0, float(defs.allowance_index[allowance_id]["step"]) * 10.0)
	var base := float(c.calib.get("base_allowances", {}).get(allowance_id, old))
	if Parliament.is_major_allowance(defs, c, allowance_id, value):
		var what := "%s auf %s €" % [defs.allowance_index[allowance_id]["name"], Fmt.number(value, 0)]
		if not Parliament.vote(state, c, what, "econ", (old - base) * scale, (value - base) * scale):
			return
	FiscalRules.pay(c, FiscalRules.allowance_cost(defs, c, allowance_id, value))
	Coalition.apply_conflicts(state, c, Coalition.conflicts(c, "econ", (old - base) * scale, (value - base) * scale), defs.allowance_index[allowance_id]["name"])
	c.allowances[allowance_id] = value


func describe(defs: Definitions) -> String:
	return "%s: %s auf %s €" % [country_id, defs.allowance_index[allowance_id]["name"], Fmt.number(value, 0)]
