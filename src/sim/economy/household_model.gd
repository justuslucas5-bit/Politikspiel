class_name HouseholdModel
extends RefCounted
## Private Haushalte in fünf Einkommensgruppen (je 20 % der Haushalte, von Geringverdienern bis zu
## Vermögenden). Jede Gruppe hat eigene Einkommensquellen, Steuerlast, Sparquote und einen eigenen
## Warenkorb. Daraus folgt der Konsum der Gesamtwirtschaft: Geld bei Geringverdienern wird fast ganz
## ausgegeben, Geld bei Vermögenden zu großen Teilen gespart. Inflation trifft die Gruppen unterschiedlich.
##
## Anteile: eigene Modellannahmen, angelehnt an typische Verteilungen in der EU (Eurostat EU-SILC).

const NAMES: PackedStringArray = ["Geringverdiener", "Untere Mitte", "Mitte", "Obere Mitte", "Vermögende"]
const WAGE_SHARE: Array = [0.03, 0.10, 0.18, 0.26, 0.43]       ## Anteil an den Bruttolöhnen
const LOW_WAGE_SHARE: Array = [0.6, 0.35, 0.05, 0.0, 0.0]     ## wer von einem höheren Mindestlohn profitiert
const CAPITAL_SHARE: Array = [0.01, 0.03, 0.07, 0.14, 0.75]    ## Anteil an Kapitaleinkommen
const TRANSFER_SHARE: Array = [0.20, 0.24, 0.22, 0.19, 0.15]   ## Anteil an Renten und Sozialleistungen
const TAX_WEIGHT: Array = [0.2, 0.55, 0.85, 1.1, 1.6]          ## Progression der Einkommensteuer
const SOCIAL_WEIGHT: Array = [1.0, 1.0, 1.0, 1.0, 0.8]         ## Beitragsbemessungsgrenze bei hohen Löhnen
const MPC: Array = [0.95, 0.92, 0.89, 0.84, 0.70]              ## Anteil des Einkommens, der ausgegeben wird
## Warenkorb: Energie, Lebensmittel, Wohnen, übrige Güter und Dienstleistungen
const BASKETS: Array = [
	[0.12, 0.16, 0.32, 0.40], [0.11, 0.14, 0.27, 0.48], [0.10, 0.12, 0.22, 0.56],
	[0.09, 0.10, 0.19, 0.62], [0.07, 0.08, 0.15, 0.70],
]
const AVG_BASKET: Array = [0.10, 0.12, 0.22, 0.56]


static func _tax_shares(weights: Array) -> Array:
	var tot := 0.0
	for q in 5:
		tot += float(WAGE_SHARE[q]) * float(weights[q])
	var out := []
	for q in 5:
		out.append(float(WAGE_SHARE[q]) * float(weights[q]) / tot)
	return out


## Verfügbares Einkommen je Gruppe (Mrd. €/Jahr) aus den Strömen der Gesamtrechnung
static func disposable(flows: Dictionary, transfers: float) -> Array:
	var tax := _tax_shares(TAX_WEIGHT)
	var soc := _tax_shares(SOCIAL_WEIGHT)
	var cap_net: float = 0.5 * (float(flows["profits"]) - float(flows["corporate_tax"]) - float(flows.get("trade_tax", 0.0)))
	# Grundfreibetrag: die Entlastung verteilt sich gleichmäßiger als die Einkommensteuer selbst
	var relief := float(flows.get("income_relief", 0.0))
	var burden := TaxBases.household_burden(flows.get("asset_taxes", {}))
	# Mindestlohn: der Zuschlag geht an die beiden unteren Gruppen
	var low := float(flows.get("low_wage", 0.0))
	var out := []
	for q in 5:
		out.append(float(WAGE_SHARE[q]) * (float(flows["wages"]) - low) + float(LOW_WAGE_SHARE[q]) * low - float(tax[q]) * (float(flows["income_tax"]) + relief)
			+ float(TaxBases.RELIEF_SHARE[q]) * relief - float(burden[q])
			- float(soc[q]) * float(flows["social_contrib"]) + float(CAPITAL_SHARE[q]) * cap_net
			+ float(TRANSFER_SHARE[q]) * transfers)
	return out


## Konsumnachfrage (vor Glättung und Vertrauen), Summe über alle Gruppen
static func consumption(disp: Array) -> float:
	var c := 0.0
	for q in 5:
		c += float(MPC[q]) * maxf(0.0, float(disp[q]))
	return c


## Kennzahlen je Gruppe für die Anzeige
## Sparquote je Gruppe: Die Gesamtsparquote startet beim echten Wert des Landes und ändert sich mit dem
## Verhältnis von Konsum zu Einkommen; die Gruppen sparen je nach Konsumneigung mehr oder weniger.
static func summary(c: CountryState, disp: Array, scale: float, comp_infl: Dictionary) -> Array:
	var out := []
	var total := 0.0
	var spend := 0.0
	for q in 5:
		total += maxf(0.0, float(disp[q]))
		spend += float(MPC[q]) * maxf(0.0, float(disp[q]))
	var avg_mpc := spend / maxf(1.0, total)
	var s0 := float(c.calib.get("saving_rate0", 11.0)) / 100.0
	var ratio := (c.consumption / maxf(1.0, c.disposable_income)) / maxf(0.01, float(c.calib.get("c_rate", 1.0)))
	var s_agg := clampf(1.0 - (1.0 - s0) * ratio, -0.2, 0.6)
	c.indicators["saving_rate"] = s_agg * 100.0
	var hh := c.population * 1e6 / 2.0 / 5.0   # etwa zwei Personen je Haushalt, je Gruppe ein Fünftel
	for q in 5:
		var b: Array = BASKETS[q]
		var infl := float(b[0]) * float(comp_infl.get("energy", 0.0)) + float(b[1]) * float(comp_infl.get("food", 0.0)) \
			+ float(b[2]) * float(comp_infl.get("rent", 0.0)) + float(b[3]) * float(comp_infl.get("core", 0.0))
		var d := float(disp[q])
		out.append({
			"name": NAMES[q],
			"income_month": d * 1e9 / hh / 12.0,
			"saving_rate": (1.0 - (1.0 - s_agg) * float(MPC[q]) / avg_mpc) * 100.0,
			"inflation": infl,
		})
	return out
