class_name SetBudgetCommand
extends Command
## Ändert einen Haushaltsposten (in Prozent des Produktionspotenzials). Grenzen siehe FiscalRules.
## Die Ministerien setzen die Änderung danach über mehrere Monate um.

var item_id: String
var pct: float


func _init(p_country: String, p_item: String, p_pct: float) -> void:
	country_id = p_country
	item_id = p_item
	pct = p_pct


func validate(state: GameState, defs: Definitions) -> String:
	var c := state.country(country_id)
	if c == null:
		return "Unbekanntes Land"
	if not defs.budget_index.has(item_id):
		return "Unbekannter Haushaltsposten"
	if item_id in SetSocialCommand.LAW_DRIVEN:
		return "Renten und Sozialleistungen werden über die Sozialgesetze gesteuert (Sozialstaat, F6)"
	var max_pct := float(defs.budget_index[item_id]["max_pct"])
	if pct < 0.0 or pct > max_pct + 0.0001:
		return "%s muss zwischen 0 und %.0f %% des BIP liegen" % [defs.budget_name(item_id), max_pct]
	var r := FiscalRules.budget_range(defs, c, item_id)
	if pct < r.x - 0.0001 or pct > r.y + 0.0001:
		return "%s: pro Beschluss höchstens ±%s %% des BIP" % [defs.budget_name(item_id), Fmt.number(FiscalRules.budget_step(c, item_id), 2)]
	var wait := FiscalRules.cooldown_left(state, c, "budget_" + item_id)
	if wait > 0:
		return "%s wurde gerade erst geändert. Nächste Änderung in %d Monat%s möglich." % [defs.budget_name(item_id), wait, "" if wait == 1 else "en"]
	var block := Coalition.check_budget(c, item_id, pct)
	if block != "":
		return block
	var cost := FiscalRules.budget_cost(c, item_id, pct)
	if cost > FiscalRules.capital(c) + 0.001:
		return "Zu wenig politisches Kapital für %s (%d nötig)" % [defs.budget_name(item_id), ceili(cost)]
	return ""


func execute(state: GameState, _defs: Definitions) -> void:
	var c := state.country(country_id)
	FiscalRules.pay(c, FiscalRules.budget_cost(c, item_id, pct))
	FiscalRules.mark_changed(state, c, "budget_" + item_id)
	c.budget[item_id] = pct


func describe(defs: Definitions) -> String:
	return "%s: %s auf %.2f %% des BIP" % [country_id, defs.budget_name(item_id), pct]
