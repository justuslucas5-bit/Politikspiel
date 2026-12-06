class_name IndicatorSystem
extends RefCounted
## Preise nach Gütergruppen und Kennzahlen für das Wirtschafts-Dashboard. Alles wird aus der
## Simulation abgeleitet, nichts ist Zufall:
## - Energie: Weltmarktpreis (state.world["energy_price"], 1 = 2025) und Energiesteuer.
## - Lebensmittel: folgen den Kernpreisen, plus ein Teil der Energiekosten (Dünger, Transport).
## - Mieten: steigen, wenn die realen Einkommen schneller wachsen als gebaut wird.
## - Verbraucherpreise = gewichteter Warenkorb (Energie 10 %, Lebensmittel 12 %, Wohnen 22 %, Rest 56 %).
## Arbeitsmarkt, Konsum- und Investitionsklima, Wettbewerbsfähigkeit und Fachkräftemangel ebenso.

const W_ENERGY := 0.10
const W_FOOD := 0.12
const W_RENT := 0.22
const W_CORE := 0.56

var defs: Definitions


func _init(p_defs: Definitions) -> void:
	defs = p_defs


func init_country(c: CountryState) -> void:
	var st: Dictionary = defs.structure["countries"].get(c.id, defs.structure["countries"]["DEU"])
	c.prices = {"energy": 1.0, "food": 1.0, "rent": 1.0, "cpi": c.price_level, "housing": 1.0,
		"recent": {"core": [], "energy": [], "food": [], "rent": [], "real_wage": [], "productivity": [], "real_disp": []}}
	var k := c.calib
	k["employed0"] = SectorSystem.employed_total(c)
	k["employment_rate0"] = float(st["employment_rate"])
	k["youth_factor"] = float(st["youth_factor"])
	k["saving_rate0"] = float(st.get("saving_rate", 11.0))
	k["pop0"] = c.population
	var pc := c.disposable_income / c.population
	k["real_disp_pc0"] = pc
	k["prod0"] = c.gdp_real / maxf(0.001, float(k["employed0"]))
	k["wage_pw0"] = c.wages / maxf(0.001, float(k["employed0"]))
	# Verlauf rückwärts mit der Startinflation füllen, damit Jahresraten sofort stimmen
	var rec: Dictionary = c.prices["recent"]
	for key in ["core", "energy", "food", "rent"]:
		var arr: Array = rec[key]
		for i in range(12, -1, -1):
			arr.append(1.0 / pow(1.0 + c.inflation / 100.0, i / 12.0))
	var emp := float(k["employed0"])
	var now := {"real_wage": c.wages / emp / c.price_level, "productivity": c.gdp_real / emp, "real_disp": c.disposable_income / c.price_level}
	for key in now:
		var arr2: Array = rec[key]
		for i in range(12, -1, -1):
			arr2.append(float(now[key]) / pow(1.0 + float(k.get("trend_growth", 1.0)) / 200.0, i / 12.0))
	c.indicators = {}


## Weltmarktpreis für Energie: kehrt langsam zum Normalniveau zurück (Schocks kommen aus Krieg und Sanktionen)
static func update_world(state: GameState) -> void:
	var e := float(state.world.get("energy_price", 1.0))
	var shock := float(state.world.get("energy_shock", 0.0))
	e += (1.0 + shock - e) * 0.05
	state.world["energy_price"] = e
	state.world["energy_shock"] = shock * 0.97


## Energiekosten im Land im Verhältnis zum Start (Weltmarkt × Energiesteuer)
static func energy_rel(state: GameState, c: CountryState) -> float:
	var t := float(c.taxes.get("energy", 0.0))
	var t0 := float(c.calib.get("base_taxes", {}).get("energy", t))
	# eigener Strom aus Bauprojekten (Wind, Sonne, Atom) hängt nicht am Weltmarkt (siehe ProjectSystem)
	return ProjectSystem.energy_price(float(state.world.get("energy_price", 1.0)), c) * (1.0 + t) / (1.0 + t0)


## Preise des Monats. Gibt den Verbraucherpreisindex zurück (daraus die Inflationsrate).
func update_prices(state: GameState, c: CountryState) -> float:
	var p := c.prices
	var world_e := float(state.world.get("energy_price", 1.0))
	var e_rel := energy_rel(state, c)
	var f_rel := (1.0 + 0.15 * (world_e - 1.0)) * (1.0 - 0.5 * SectorSystem.sector_mod(c, "agriculture_cap"))
	# Wohnen: reale Einkommen je Kopf gegen Bautätigkeit je Kopf
	var k := c.calib
	var real_pc := c.disposable_income / maxf(0.001, float(p.get("cpi", c.price_level))) / c.population
	var inc_rel := real_pc / maxf(0.001, float(k.get("real_disp_pc0", real_pc)))
	var constr: Dictionary = c.sectors.get("construction", {})
	var build_rel := 1.0
	if not constr.is_empty():
		build_rel = (float(constr["va"]) / c.price_level / c.population) / (float(constr["va0"]) / float(k.get("pop0", c.population)))
	var target := pow(maxf(0.2, inc_rel), 0.6) / pow(maxf(0.2, build_rel), 0.4) * (1.0 + c.mod("rent") / 100.0)
	p["housing"] = float(p.get("housing", 1.0)) + (target - float(p.get("housing", 1.0))) * 0.015
	# Grundsteuer wird über die Nebenkosten innerhalb etwa eines Jahres an Mieter weitergegeben
	p["prop_tax"] = float(p.get("prop_tax", 1.0)) + (TaxBases.rent_factor(c) - float(p.get("prop_tax", 1.0))) * 0.15
	var r_rel := float(p["housing"]) * float(p["prop_tax"])
	p["energy"] = c.price_level * e_rel
	p["food"] = c.price_level * f_rel
	p["rent"] = c.price_level * r_rel
	var cpi := c.price_level * (W_CORE + W_ENERGY * e_rel + W_FOOD * f_rel + W_RENT * r_rel)
	p["cpi"] = cpi
	var rec: Dictionary = p["recent"]
	_push(rec["core"], c.price_level)
	_push(rec["energy"], p["energy"])
	_push(rec["food"], p["food"])
	_push(rec["rent"], p["rent"])
	var comp := {}
	for key in ["core", "energy", "food", "rent"]:
		var arr: Array = rec[key]
		comp[key] = (float(arr[-1]) / float(arr[0]) - 1.0) * 100.0
	p["inflation"] = comp
	return cpi


## Kennzahlen am Ende des Monats
func update_indicators(c: CountryState, real_rate_gap: float, pressure: float, quality: float, p_world: float,
		energy_rel_v: float) -> void:
	var k := c.calib
	var ind := c.indicators
	var rec: Dictionary = c.prices["recent"]
	var employed := SectorSystem.employed_total(c)
	var pop_rel := c.population / maxf(0.001, float(k.get("pop0", c.population)))
	var emp_rel := employed / maxf(0.001, float(k.get("employed0", employed)))
	ind["employed"] = employed
	ind["employment_rate"] = clampf(float(k.get("employment_rate0", 70.0)) * emp_rel / pop_rel, 30.0, 92.0)
	var u_gap := c.unemployment - c.natural_unemployment
	ind["youth_unemployment"] = clampf(float(k.get("youth_factor", 2.2)) * c.unemployment + 0.8 * maxf(0.0, u_gap), 0.5, 70.0)
	var wage_pw := c.wages / maxf(0.001, employed)
	ind["avg_wage"] = float(c.social.get("stats", {}).get("avg_wage", 0.0))
	var cpi := float(c.prices.get("cpi", c.price_level))
	_push(rec["real_wage"], wage_pw / cpi)
	var prod := c.gdp_real / maxf(0.001, employed)
	_push(rec["productivity"], prod)
	var real_disp := c.disposable_income / cpi
	_push(rec["real_disp"], real_disp)
	ind["real_wage_growth"] = _yoy(rec["real_wage"])
	ind["productivity"] = prod * 1e3   # Tsd. € (Preise 2025) je Erwerbstätigem -> €
	ind["productivity_growth"] = _yoy(rec["productivity"])
	ind["real_disp_growth"] = _yoy(rec["real_disp"])
	ind["core_inflation"] = float(c.prices["inflation"]["core"])
	# Fachkräftemangel (0 bis 100, 50 = wie 2025): enger Arbeitsmarkt, Übernachfrage, Bildung, Zuwanderung
	ind["shortage"] = clampf(50.0 - 8.0 * u_gap + 250.0 * pressure - 25.0 * (float(c.stocks.get("education", 1.0)) - 1.0)
		- 2.0 * c.mod("labor"), 0.0, 100.0)
	# Konsumklima (100 = normal): Vertrauen, reale Einkommen, Arbeitsplatzsorgen, Inflation
	ind["consumer_climate"] = clampf(100.0 + 40.0 * (c.confidence - 1.0) + 2.0 * float(ind["real_disp_growth"])
		- 2.5 * maxf(0.0, u_gap) - 1.5 * maxf(0.0, c.inflation - 2.5), 40.0, 140.0)
	# Investitionsklima: Vertrauen, Gewinnmargen, Zinsen, Unternehmenssteuern
	var margin_rel := 0.0
	var w := 0.0
	for sid in c.sectors:
		var row: Dictionary = c.sectors[sid]
		margin_rel += float(row["va"]) * float(row["margin"]) / maxf(0.005, float(row["margin0"]))
		w += float(row["va"])
	margin_rel = margin_rel / w if w > 0.0 else 1.0
	var t_corp := float(c.taxes.get("corporate", 0.0)) - float(k.get("base_taxes", {}).get("corporate", 0.0))
	ind["investment_climate"] = clampf(100.0 + 50.0 * (c.confidence - 1.0) + 30.0 * (margin_rel - 1.0) - 3.0 * real_rate_gap
		- 80.0 * t_corp, 40.0, 140.0)
	# Wettbewerbsfähigkeit (100 = wie 2025): Lohnstückkosten und Preise im Vergleich zum Ausland, Energiekosten
	var ulc := (wage_pw / maxf(0.001, float(k.get("wage_pw0", wage_pw)))) / (prod / maxf(0.001, float(k.get("prod0", prod))))
	ind["competitiveness"] = clampf(100.0 * pow(p_world / maxf(0.01, ulc), 0.7) * pow(1.0 / maxf(0.2, energy_rel_v), 0.1)
		* (1.0 + 0.1 * (quality - 1.0)), 30.0, 200.0)
	# Unternehmen
	var firms := float(k.get("firms0", 1.0)) * pop_rel
	ind["firms"] = firms
	ind["insolvencies"] = SectorSystem.insolvencies(c)
	ind["startups"] = firms * 0.08 * clampf(float(ind["investment_climate"]) / 100.0, 0.4, 1.6) * (1.0 + 0.5 * c.mod("startups"))
	# Einkommensverteilung: Einkommen der obersten 20 % geteilt durch die untersten 20 %
	var hh: Array = ind.get("households", [])
	if hh.size() == 5:
		ind["s80s20"] = float(hh[4]["income_month"]) / maxf(1.0, float(hh[0]["income_month"]))


static func _yoy(arr: Array) -> float:
	return (float(arr[-1]) / float(arr[0]) - 1.0) * 100.0 if arr.size() > 1 and float(arr[0]) > 0.0 else 0.0


static func _push(arr: Array, v: float) -> void:
	arr.append(v)
	while arr.size() > 13:
		arr.pop_front()
