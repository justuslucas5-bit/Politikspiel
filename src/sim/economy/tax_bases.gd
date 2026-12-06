class_name TaxBases
extends RefCounted
## Steuern mit eigener Bemessungsgrundlage: Gewerbe-, Vermögen-, Erbschaft- und Grundsteuer sowie der
## Grundfreibetrag der Einkommensteuer. Jede Steuer rechnet Satz × Grundlage × Ausweichreaktion.
## Ein Erhebungsfaktor je Land (aus data/economy/tax_bases.json) sorgt dafür, dass zum Start die echten
## Einnahmen herauskommen. Freibeträge wirken über eine Pareto-Verteilung der Vermögen: Je höher der
## Freibetrag, desto kleiner der Anteil des Vermögens, der darüber liegt.

const IDS: PackedStringArray = ["trade", "wealth", "inheritance", "property"]
const TRADE_BASE := 0.12          ## steuerpflichtige Gewinne als Anteil am BIP (wie Körperschaftsteuer)
const INCOME_ENTRY_RATE := 0.2    ## Steuersatz, den ein höherer Grundfreibetrag je Euro erspart
const PROPERTY_RENT_PASS := 0.5   ## Anteil der Grundsteuer, der auf die Mieten umgelegt wird
## Ausweichreaktion: Grundlage schrumpft mit exp(-k × (Satz - Startsatz))
const AVOID := {"trade": 2.0, "wealth": 12.0, "inheritance": 1.0, "property": 0.0}
## Wem ein höherer Grundfreibetrag zugutekommt (wer unter dem Freibetrag liegt, spart nichts)
const RELIEF_SHARE := [0.10, 0.20, 0.23, 0.23, 0.24]
## Wer zahlt: Anteile der fünf Einkommensgruppen (unterste bis oberste 20 %)
const PAYERS := {
	"wealth": [0.0, 0.01, 0.03, 0.08, 0.88],
	"inheritance": [0.02, 0.05, 0.10, 0.20, 0.63],
	"property": [0.10, 0.14, 0.19, 0.23, 0.34],
}


static func country_data(defs: Definitions, id: String) -> Dictionary:
	return defs.tax_bases["countries"].get(id, {"wealth_ratio": 4.0, "property_ratio": 2.2, "revenue_pct": {}})


## Nettovermögen der Haushalte (Mrd. €) bei nominalem BIP y
static func wealth(c: CountryState, y: float) -> float:
	return float(c.calib.get("wealth_ratio", 4.0)) * y


## Anteil des Vermögens oberhalb eines Freibetrags je Person, der steuerpflichtig ist.
## Pareto-Verteilung mit alpha: Anteil oberhalb A = (A/A0)^(1-alpha), davon ist 1/alpha der Teil über A.
static func taxable_share(allowance: float, per_capita: float, scale: float, alpha: float = 1.5) -> float:
	var a0 := maxf(1000.0, scale * per_capita)
	var above := minf(1.0, pow(maxf(allowance, 1.0) / a0, 1.0 - alpha))
	return above / alpha


static func per_capita(c: CountryState, w: float) -> float:
	return w * 1000.0 / maxf(0.1, c.population)


## Rohe Einnahmen (ohne Erhebungsfaktor) bei nominalem BIP y
static func raw(c: CountryState, id: String, y: float) -> float:
	var t := float(c.taxes.get(id, 0.0))
	var t0 := float(c.calib.get("base_taxes", {}).get(id, t))
	var avoid := exp(-float(AVOID[id]) * (t - t0))
	match id:
		"trade":
			return t * TRADE_BASE * y * avoid
		"wealth":
			var w := wealth(c, y)
			return t * w * taxable_share(float(c.allowances.get("wealth", 1e6)), per_capita(c, w), 0.6) * avoid
		"inheritance":
			var w := wealth(c, y)
			var flow := float(c.calib.get("inheritance_flow", 0.02)) * w
			return t * flow * taxable_share(float(c.allowances.get("inheritance", 1e5)), per_capita(c, w), 0.25) * avoid
		"property":
			return t * float(c.calib.get("property_ratio", 2.2)) * y
	return 0.0


## Einnahmen aller vier Steuern (Mrd. € pro Jahr)
static func revenues(c: CountryState, y: float) -> Dictionary:
	var f: Dictionary = c.calib.get("tax_factor", {})
	var out := {}
	for id in IDS:
		out[id] = raw(c, id, y) * float(f.get(id, 1.0))
	return out


## Einnahmeausfall durch einen höheren Grundfreibetrag als zu Spielbeginn (Mrd. €, negativ = Mehreinnahmen)
static func income_relief(c: CountryState) -> float:
	var a := float(c.allowances.get("income", 0.0))
	var a0 := float(c.calib.get("base_allowances", {}).get("income", a))
	var payers := float(c.indicators.get("employed", c.population * 0.45)) * 1.15   # Erwerbstätige und steuerpflichtige Rentner
	return (a - a0) * payers * INCOME_ENTRY_RATE / 1000.0


## Beim Spielstart: Erhebungsfaktoren so bestimmen, dass die echten Einnahmen herauskommen
static func calibrate(defs: Definitions, c: CountryState, y0: float) -> float:
	var data := country_data(defs, c.id)
	c.calib["wealth_ratio"] = float(data["wealth_ratio"])
	c.calib["property_ratio"] = float(data["property_ratio"])
	c.calib["inheritance_flow"] = float(defs.tax_bases.get("inheritance_flow", 0.02))
	c.calib["base_allowances"] = c.allowances.duplicate()
	var f := {}
	var total := 0.0
	for id in IDS:
		var target := float(data["revenue_pct"].get(id, 0.0)) / 100.0 * y0
		var r := raw(c, id, y0)
		f[id] = target / r if r > 0.0 and target > 0.0 else 1.0
		total += r * float(f[id])
	c.calib["tax_factor"] = f
	return total


## Mietwirkung der Grundsteuer: relativer Aufschlag auf das Mietniveau
static func rent_factor(c: CountryState) -> float:
	var t := float(c.taxes.get("property", 0.0))
	var t0 := float(c.calib.get("base_taxes", {}).get("property", t))
	var rent_yield := 0.045   # Jahresmiete / Immobilienwert
	return 1.0 + PROPERTY_RENT_PASS * (t - t0) / rent_yield


## Wirkung auf die Investitionen (Faktor): Gewerbesteuer wie Körperschaftsteuer, Vermögensteuer über
## Kapitalflucht der Vermögenden, Erbschaftsteuer schwach (Familienunternehmen)
static func investment_factor(c: CountryState) -> float:
	var bt: Dictionary = c.calib.get("base_taxes", {})
	var d_trade := float(c.taxes.get("trade", 0.0)) - float(bt.get("trade", 0.0))
	var d_w := float(c.taxes.get("wealth", 0.0)) - float(bt.get("wealth", 0.0))
	var d_i := float(c.taxes.get("inheritance", 0.0)) - float(bt.get("inheritance", 0.0))
	var w := wealth(c, maxf(1.0, c.gdp))
	var share := taxable_share(float(c.allowances.get("wealth", 1e6)), per_capita(c, w), 0.6) * 1.5
	return exp(-0.7 * d_trade - 5.0 * d_w * share - 0.15 * d_i)


## Verteilung der vier Steuern auf die Einkommensgruppen (Mrd. € je Gruppe)
static func household_burden(rev: Dictionary) -> Array:
	var out := [0.0, 0.0, 0.0, 0.0, 0.0]
	for id in PAYERS:
		for q in 5:
			out[q] += float(PAYERS[id][q]) * float(rev.get(id, 0.0))
	return out
