class_name FiscalRules
extends RefCounted
## Spielregeln für Steuer- und Haushaltsänderungen. Damit Politik nicht "über Nacht" passiert:
## - Jede Steuer und jeder Haushaltsposten ändert sich pro Beschluss nur um einen begrenzten Schritt.
## - Danach gilt eine Sperrfrist von einem Quartal (Gesetzgebung, Haushaltsverfahren).
## - Jede Änderung kostet politisches Kapital; Minderheitsregierungen zahlen doppelt.
## - Haushaltsänderungen werden über mehrere Monate umgesetzt (siehe EconomySystem: budget_eff).

const COOLDOWN_MONTHS := 3
const TAX_CAPITAL_PER_PP := 1.5      ## politisches Kapital je Prozentpunkt Steueränderung
const BUDGET_CAPITAL_PER_PP := 2.5   ## politisches Kapital je Prozentpunkt des BIP im Haushalt
const BUDGET_STEP_SHARE := 0.15      ## höchstens 15 % des Postens je Beschluss ...
const BUDGET_STEP_MIN := 0.25        ## ... aber mindestens 0,25 % des BIP


static func tax_step(defs: Definitions, tax_id: String) -> float:
	return float(defs.tax_index[tax_id].get("step", 0.03))


static func budget_step(c: CountryState, item: String) -> float:
	return maxf(BUDGET_STEP_MIN, float(c.budget.get(item, 0.0)) * BUDGET_STEP_SHARE)


## Erlaubter Bereich für einen Steuersatz bei diesem Beschluss: [min, max]
static func tax_range(defs: Definitions, c: CountryState, tax_id: String) -> Vector2:
	var t: Dictionary = defs.tax_index[tax_id]
	var cur := float(c.taxes.get(tax_id, 0.0))
	var s := tax_step(defs, tax_id)
	return Vector2(maxf(float(t["min"]), cur - s), minf(float(t["max"]), cur + s))


static func budget_range(defs: Definitions, c: CountryState, item: String) -> Vector2:
	var cur := float(c.budget.get(item, 0.0))
	var s := budget_step(c, item)
	return Vector2(maxf(0.0, cur - s), minf(float(defs.budget_index[item]["max_pct"]), cur + s))


## Monate bis zur nächsten erlaubten Änderung (0 = jetzt möglich)
static func cooldown_left(state: GameState, c: CountryState, key: String) -> int:
	var last := int(c.flags.get("changed_" + key, -100))
	return maxi(0, last + COOLDOWN_MONTHS - state.date.month_index())


static func minority_factor(c: CountryState) -> float:
	if c.politics.is_empty():
		return 1.0
	var majority := PoliticsSystem.government_seats(c) * 2 > int(c.politics["seats_total"])
	return 1.0 if majority else 2.0


static func tax_cost(c: CountryState, tax_id: String, rate: float, defs: Definitions = null) -> float:
	var w := 1.0
	if defs != null and defs.tax_index.has(tax_id):
		w = float(defs.tax_index[tax_id].get("capital_weight", 1.0))
	return absf(rate - float(c.taxes.get(tax_id, 0.0))) * 100.0 * TAX_CAPITAL_PER_PP * w * minority_factor(c)


## Freibetrag ändern: kostet nach Größe der Änderung im Verhältnis zum erlaubten Schritt
static func allowance_cost(defs: Definitions, c: CountryState, id: String, value: float) -> float:
	var a: Dictionary = defs.allowance_index[id]
	return 3.0 * absf(value - float(c.allowances.get(id, 0.0))) / float(a["step"]) * minority_factor(c)


static func allowance_range(defs: Definitions, c: CountryState, id: String) -> Vector2:
	var a: Dictionary = defs.allowance_index[id]
	var cur := float(c.allowances.get(id, 0.0))
	var s := float(a["step"]) * 3.0
	return Vector2(maxf(float(a["min"]), cur - s), minf(float(a["max"]), cur + s))


static func budget_cost(c: CountryState, item: String, pct: float) -> float:
	return absf(pct - float(c.budget.get(item, 0.0))) * BUDGET_CAPITAL_PER_PP * minority_factor(c)


## Sozialgesetz: Grundkosten plus Anteil an der Größe des Eingriffs (Mehrkosten oder Einsparung in % des BIP)
static func social_cost(c: CountryState, key: String, cost_delta_bn: float, value: float) -> float:
	var base := 4.0
	var size := absf(cost_delta_bn) / maxf(1.0, c.gdp) * 100.0 * BUDGET_CAPITAL_PER_PP * 2.0
	if key == "retirement_age":
		size += absf(value - float(c.social["law"][key])) * 6.0
	elif key == "basic_rules":
		size += absf(value - float(c.social["law"][key])) * 6.0
	return (base + size) * minority_factor(c)


static func capital(c: CountryState) -> float:
	return float(c.politics.get("capital", 1000.0))


static func pay(c: CountryState, amount: float) -> void:
	if not c.politics.is_empty():
		c.politics["capital"] = float(c.politics["capital"]) - amount


static func mark_changed(state: GameState, c: CountryState, key: String) -> void:
	c.flags["changed_" + key] = state.date.month_index()
