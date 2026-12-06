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
	var cost := FiscalRules.tax_cost(c, tax_id, rate, defs)
	if cost > FiscalRules.capital(c) + 0.001:
		return "Zu wenig politisches Kapital für diese Steueränderung (%d nötig)" % ceili(cost)
	return ""


func execute(state: GameState, defs: Definitions) -> void:
	var c := state.country(country_id)
	var old: float = c.taxes[tax_id]
	FiscalRules.mark_changed(state, c, "tax_" + tax_id)
	# Große Reform (neue Steuer, großer Sprung): braucht eine Mehrheit im Parlament
	if Parliament.is_major_tax(defs, c, tax_id, rate) and Coalition.TAX_AXIS.has(tax_id):
		var what := "%s %s %s %%" % [defs.tax_name(tax_id), "auf" if rate > 0.0 else "abschaffen,", Fmt.number(rate * 100.0, int(defs.tax_index[tax_id].get("decimals", 1)))]
		if not Parliament.vote(state, c, what, Coalition.TAX_AXIS[tax_id][0], Coalition.tax_position(c, tax_id, old), Coalition.tax_position(c, tax_id, rate)):
			return
	FiscalRules.pay(c, FiscalRules.tax_cost(c, tax_id, rate, defs))
	apply_rate(state, defs, c, tax_id, rate)
	var dec := int(defs.tax_index[tax_id].get("decimals", 1))
	News.policy_changed(state, c, defs.tax_name(tax_id), Fmt.number(old * 100.0, dec) + " %", Fmt.number(rate * 100.0, dec) + " %", rate > old)


## Setzt den Satz ohne Abstimmung und ohne Kosten (auch für beschlossene Gesetzesvorlagen)
static func apply_rate(state: GameState, defs: Definitions, c: CountryState, p_tax: String, p_rate: float) -> void:
	var old: float = c.taxes[p_tax]
	FiscalRules.mark_changed(state, c, "tax_" + p_tax)
	Coalition.apply_conflicts(state, c, Coalition.tax_conflicts(c, p_tax, p_rate), defs.tax_name(p_tax))
	c.taxes[p_tax] = p_rate
	# Verbrauchsteuern kommen über einige Monate in den Preisen an (Anteil am Warenkorb).
	# Die Energiesteuer wirkt direkt über den Energiepreis im Warenkorb (IndicatorSystem).
	match p_tax:
		"vat":
			c.vat_shock_pending += 0.8 * ((1.0 + p_rate) / (1.0 + old) - 1.0)
		"excise":
			c.vat_shock_pending += EconomySystem.EXCISE_SHARE * ((1.0 + p_rate) / (1.0 + old) - 1.0)


func describe(defs: Definitions) -> String:
	return "%s: %s auf %s %%" % [country_id, defs.tax_name(tax_id), Fmt.number(rate * 100.0, int(defs.tax_index[tax_id].get("decimals", 1)))]
