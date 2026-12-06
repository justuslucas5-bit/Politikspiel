class_name SetTaxCommand
extends Command
## Ändert einen Steuersatz eines Landes. Grenzen siehe FiscalRules: begrenzter Schritt je Beschluss,
## ein Quartal Sperrfrist je Steuer, Kosten in politischem Kapital.

var tax_id: String
var rate: float


func _init(p_country: String, p_tax: String, p_rate: float) -> void:
	country_id = p_country
	tax_id = p_tax
	rate = p_rate


func validate(state: GameState, defs: Definitions) -> String:
	var c := state.country(country_id)
	if c == null:
		return "Unbekanntes Land"
	if not defs.tax_index.has(tax_id):
		return "Unbekannte Steuer"
	var t: Dictionary = defs.tax_index[tax_id]
	if rate < float(t["min"]) - 0.0001 or rate > float(t["max"]) + 0.0001:
		return "%s muss zwischen %d %% und %d %% liegen" % [t["name"], roundi(float(t["min"]) * 100), roundi(float(t["max"]) * 100)]
	var r := FiscalRules.tax_range(defs, c, tax_id)
	if rate < r.x - 0.0001 or rate > r.y + 0.0001:
		return "%s: pro Beschluss höchstens %s Prozentpunkte Änderung" % [t["name"], Fmt.number(FiscalRules.tax_step(defs, tax_id) * 100.0, int(t.get("decimals", 0)))]
	var wait := FiscalRules.cooldown_left(state, c, "tax_" + tax_id)
	if wait > 0:
		return "%s wurde gerade erst geändert. Nächste Änderung in %d Monat%s möglich." % [t["name"], wait, "" if wait == 1 else "en"]
	var block := Coalition.check_tax(c, tax_id, rate)
	if block != "":
		return block
	var cost := FiscalRules.tax_cost(c, tax_id, rate, defs)
	if cost > FiscalRules.capital(c) + 0.001:
		return "Zu wenig politisches Kapital für diese Steueränderung (%d nötig)" % ceili(cost)
	return ""


func execute(state: GameState, defs: Definitions) -> void:
	var c := state.country(country_id)
	var old: float = c.taxes[tax_id]
	FiscalRules.pay(c, FiscalRules.tax_cost(c, tax_id, rate, defs))
	FiscalRules.mark_changed(state, c, "tax_" + tax_id)
	c.taxes[tax_id] = rate
	# Verbrauchsteuern kommen über einige Monate in den Preisen an (Anteil am Warenkorb).
	# Die Energiesteuer wirkt direkt über den Energiepreis im Warenkorb (IndicatorSystem).
	match tax_id:
		"vat":
			c.vat_shock_pending += 0.8 * ((1.0 + rate) / (1.0 + old) - 1.0)
		"excise":
			c.vat_shock_pending += EconomySystem.EXCISE_SHARE * ((1.0 + rate) / (1.0 + old) - 1.0)


func describe(defs: Definitions) -> String:
	return "%s: %s auf %s %%" % [country_id, defs.tax_name(tax_id), Fmt.number(rate * 100.0, int(defs.tax_index[tax_id].get("decimals", 1)))]
