class_name EconomySystem
extends RefCounted
## Volkswirtschaft aller Länder, monatlich.
##
## Kurzfassung des Modells (Details in docs/ECONOMY.md):
## - Angebot: Produktionspotenzial aus Kapital, Arbeitskräften und Produktivität.
## - Nachfrage: Konsum + Investitionen + Staat + Exporte - Importe bestimmt das tatsächliche BIP.
## - Liegt die Nachfrage über dem Potenzial, steigen Inflation und Beschäftigung, sonst umgekehrt.
## - Steuern verändern Einkommen, Investitionen und Preise; Haushaltsposten wirken mit Verzögerung.
## - Länder sind über den Handel verbunden: Importe des einen sind Exporte des anderen.

const DT := 1.0 / 12.0
const ALPHA := 0.35            ## Kapitalanteil in der Produktionsfunktion
const DEPRECIATION := 0.06     ## Abschreibung pro Jahr
const CAPITAL_OUTPUT := 3.0    ## Kapitalstock / BIP zu Beginn
const LABOR_FORCE_SHARE := 0.5
const WAGE_SHARE := 0.58
const PROFIT_SHARE := 0.27
const PROFIT_TAX_BASE := 0.12   ## steuerpflichtige Gewinne als Anteil am BIP (nach Abzügen)
const CONSUMPTION_SHARE := 0.52
const INVESTMENT_SHARE := 0.21
const VAT_BASE := 0.75         ## Anteil des Konsums, auf den der volle Satz fällt
const TERM_PREMIUM := 0.5
const OTHER_REVENUE_SHARE := 0.03
const ENERGY_SHARE := 0.07      ## Anteil von Energie am Konsum (Bemessung der Energiesteuer)
const EXCISE_SHARE := 0.023     ## Anteil von Tabak, Alkohol und Zucker am Konsum
const CAPITAL_INCOME := 0.03    ## Kapitalerträge der Haushalte als Anteil am BIP
const CONSUMPTION_SMOOTHING := 0.2  ## Haushalte passen ihren Konsum pro Monat zu 20 % an das neue Einkommen an
const CAPACITY_BASE := 0.015   ## Überstunden und Sonderschichten: so weit geht es immer über das Potenzial
const CAPACITY_PER_SLACK := 0.6 ## zusätzlich je Prozentpunkt freier Arbeitskräfte (Arbeitslose über dem Minimum)
const CONVERGENCE := 0.025      ## Aufholwachstum: Pp. Produktivitätswachstum je Einheit Rückstand × Qualität
const QUALITY_ITEMS: PackedStringArray = ["education", "research", "infrastructure", "transport", "administration", "police"]
const BUDGET_EXECUTION := 0.18  ## Anteil pro Monat, mit dem Ministerien neue Haushaltsbeschlüsse umsetzen
const INFLATION_TARGET := 2.0
## Lohnbildung (Lohn-Phillips-Kurve, EZB Occasional Paper 232: −0,32 bis −0,36 Pp. Lohnwachstum je Pp.
## Arbeitslosigkeit über dem Gleichgewicht; Anteil vergangener Inflation 0,4)
const WAGE_SLACK := 0.35        ## Pp. reales Lohnwachstum (über Produktivität) je Pp. Arbeitslosenlücke
const WAGE_CATCHUP := 0.6       ## Anteil einer Inflationsüberraschung, den Löhne im Jahr nachholen
const WAGE_REVERSION := 0.15    ## so schnell kehrt die Lohnquote pro Jahr zum Normalwert zurück (Margen, Kapitaleinsatz)
const WAGE_GAP_MAX := 0.08      ## Lohnquote höchstens 8 Punkte über oder unter dem Normalwert
const ULC_PASS := 0.4           ## Anteil steigender Lohnstückkosten, der in die Preise geht
const WAGE_JOBS := 0.4          ## Pp. mehr Arbeitslosigkeit je Punkt höherer Lohnquote (teurere Arbeit)
## Produktivität durch Politik: abnehmende Erträge. Studien finden Niveaueffekte (öffentliche Forschung:
## Elastizität 0,17, OECD 2001; öffentliches Kapital 0,08, Bom/Ligthart), kein dauerhaft höheres Wachstum.
const TFP_POLICY_LIMIT := 0.20  ## höchstens 20 % mehr Produktivitätsniveau als ohne die Politik
## Einkommensteuer: Elastizität des zu versteuernden Einkommens 0,25 (Saez, Slemrod, Giertz 2012)
const ETI := 0.25
const ETI_SOCIAL := 0.1
const INVEST_ACCEL := 1.2       ## Investitionen schwanken stärker als das BIP (je Punkt Auslastung)
const BRACKET_CREEP := 0.9      ## kalte Progression: Steueraufkommen steigt je Pp. Inflation ohne Anpassung um 0,9 %
const STOCK_ITEMS: PackedStringArray = [
	"education", "health", "social", "pensions", "defense", "police", "infrastructure",
	"research", "administration", "development_aid", "environment", "economy_support", "transport", "care",
]
const PURCHASE_ITEMS: PackedStringArray = [
	"education", "health", "defense", "police", "infrastructure", "research", "administration",
	"environment", "economy_support", "transport", "care",
]

var defs: Definitions
var programs: ProgramSystem
var projects: ProjectSystem
var social: SocialSystem
var finance: FinanceSystem
var sector_sys: SectorSystem
var indicator_sys: IndicatorSystem


func _init(p_defs: Definitions) -> void:
	defs = p_defs
	programs = ProgramSystem.new(defs)
	projects = ProjectSystem.new(defs)
	social = SocialSystem.new(defs)
	finance = FinanceSystem.new()
	sector_sys = SectorSystem.new(defs)
	indicator_sys = IndicatorSystem.new(defs)


# ---------------------------------------------------------------------------
# Start: Werte aus data/countries übernehmen und das Modell so kalibrieren,
# dass der erste Monat genau die echten Startwerte ergibt.
# ---------------------------------------------------------------------------

func initialize(state: GameState) -> void:
	for id in state.country_ids:
		_init_country(state.country(id))
	_init_central_banks(state)


func _init_country(c: CountryState) -> void:
	var src: Dictionary = defs.countries[c.id]
	var y0 := float(src["gdp_bn_eur"])
	c.population = float(src["population_m"])
	c.population_growth = float(src["population_growth"])
	c.gdp = y0
	c.gdp_real = y0
	c.price_level = 1.0
	c.unemployment = float(src["unemployment"])
	c.natural_unemployment = c.unemployment
	c.inflation = float(src["inflation"])
	c.underlying_inflation = 0.5 * (c.inflation + INFLATION_TARGET)
	c.expected_inflation = 0.75 * INFLATION_TARGET + 0.25 * c.inflation
	c.policy_rate = float(src["policy_rate"])
	c.debt = float(src["debt_pct_gdp"]) / 100.0 * y0
	c.taxes = (src["taxes"] as Dictionary).duplicate()
	_add_missing_taxes(c)
	_add_missing_allowances(c)
	c.budget = (src["budget_pct_gdp"] as Dictionary).duplicate()
	_carve_budget(c.budget, c.id)
	_add_missing_budget(c)
	c.budget_eff = c.budget.duplicate()
	c.sectors = (src["sectors_pct_gdp"] as Dictionary).duplicate()
	c.investment_share = INVESTMENT_SHARE
	c.confidence = 1.0
	for item in STOCK_ITEMS:
		c.stocks[item] = 1.0

	var k := {}
	k["base_taxes"] = c.taxes.duplicate()
	k["base_budget"] = c.budget.duplicate()
	k["u0"] = c.unemployment
	k["y0"] = y0
	k["pop0"] = c.population
	k["trend_growth"] = float(src["trend_growth"])
	k["infl0"] = float(src["inflation"]) + 1.0
	k["debt0"] = float(src["debt_pct_gdp"]) / 100.0 + 0.05
	k["deficit0"] = float(src["deficit_pct_gdp"]) + 1.0
	k["maturity"] = float(defs.debt_maturity.get(c.id, 7.0))

	# Zinsen: Durchschnittszins der Schulden so, dass die echte Zinslast herauskommt
	var interest := float(src["interest_pct_gdp"]) / 100.0 * y0
	c.avg_debt_rate = interest / c.debt * 100.0 if c.debt > 0.0 else 0.0
	var start_rating := String(defs.social["countries"].get(c.id, {}).get("rating", "A"))
	c.finance = {"score": FinanceSystem.score_of(start_rating)}
	c.calib = k
	var sp := FinanceSystem.spread(float(c.finance["score"]))
	var room := c.avg_debt_rate + 2.0 - c.policy_rate - TERM_PREMIUM
	k["spread_scale"] = clampf(room / sp, 0.15, 1.0) if sp > 0.01 else 1.0
	c.bond_yield = finance.bond_yield(c, TERM_PREMIUM)
	k["r_real0"] = c.bond_yield - 0.5 * FinanceSystem.country_spread(c) - c.expected_inflation

	# Angebotsseite: Kapital und Produktivität so, dass Potenzial = BIP
	c.capital = CAPITAL_OUTPUT * y0
	var labor := _labor(c)
	c.tfp = y0 / (pow(c.capital, ALPHA) * pow(labor, 1.0 - ALPHA))
	c.potential_real = y0
	var capital_growth := INVESTMENT_SHARE / CAPITAL_OUTPUT - DEPRECIATION
	k["trend_tfp"] = k["trend_growth"] / 100.0 - ALPHA * capital_growth - (1.0 - ALPHA) * c.population_growth / 100.0

	# Nachfrageseite
	c.calib = k
	# Gewerbe-, Vermögen-, Erbschaft- und Grundsteuer: Erhebungsfaktoren auf echte Einnahmen 2023
	var own0 := TaxBases.calibrate(defs, c, y0)
	var parts := _spending_parts(c, y0)
	var flows := _income_flows(c, y0, parts)
	var c0 := CONSUMPTION_SHARE * y0
	var i0 := INVESTMENT_SHARE * y0
	var x0 := float(src["exports_pct_gdp"]) / 100.0 * y0
	var m0 := float(src["imports_pct_gdp"]) / 100.0 * y0
	k["x0"] = x0
	k["m_share"] = m0 / (c0 + i0 + parts["purchases"])
	k["auto_share"] = (y0 - (c0 + i0 + parts["purchases"] + x0 - m0)) / y0
	# Wirkung der Selbstkorrektur je Einheit: auf Konsum und Investitionen umgelegt, abzüglich Importanteil
	k["adj_scale"] = 1.0 / maxf(0.3, (c0 + i0) / y0 * (1.0 - float(k["m_share"])))

	# Einnahmen: ein Ausgleichsposten sorgt dafür, dass das echte Defizit herauskommt
	programs.init_country(c)
	var spend0: float = parts["purchases"] + parts["social"] + parts["pensions"] + parts["aid"] + interest
	var deficit0 := float(src["deficit_pct_gdp"]) / 100.0 * y0
	var vat0 := _vat_revenue(c, c0)
	var extra0 := _extra_taxes(c, y0, c0)
	var extra_sum: float = extra0["capital_gains"] + extra0["energy"] + extra0["excise"]
	var modeled: float = flows["income_tax"] + flows["social_contrib"] + flows["corporate_tax"] + vat0
	# Unterschiede zwischen vereinfachtem Steuermodell und echten Einnahmen werden zu gleichen
	# Teilen auf die Steuern verteilt (Erhebungsfaktor). Sonstige Einnahmen: 5 % des BIP.
	# Die vier neuen Steuern steckten bisher in den sonstigen Einnahmen; diese schrumpfen entsprechend.
	k["other_revenue_share"] = maxf(0.005, OTHER_REVENUE_SHARE - own0 / y0)
	k["tax_scale"] = (spend0 - deficit0 - float(k["other_revenue_share"]) * y0 - extra_sum - own0) / modeled
	flows = _income_flows(c, y0, parts)
	vat0 = _vat_revenue(c, c0)
	k["c_rate"] = c0 / flows["disposable"]
	# Konsum aus fünf Einkommensgruppen mit unterschiedlicher Sparneigung (HouseholdModel)
	var disp_q := HouseholdModel.disposable(flows, parts["social"] + parts["pensions"])
	k["c_scale"] = c0 / HouseholdModel.consumption(disp_q)

	k["ypot_prev"] = y0
	k["labor_tax_factor"] = 1.0
	k["demand_pressure"] = 0.0
	c.consumption = c0
	c.investment = i0
	c.government = parts["purchases"]
	c.transfers = parts["social"] + parts["pensions"]
	c.exports = x0
	c.imports = m0
	c.wages = flows["wages"]
	c.profits = flows["profits"]
	c.disposable_income = flows["disposable"]
	social.init_country(c)
	_update_budget(c, parts, flows, vat0, interest, extra0)
	finance.init_country(c, start_rating)
	sector_sys.init_country(c, y0, _final_demand(c0, i0, parts), x0)
	indicator_sys.init_country(c)
	c.projects = {}
	ProjectSystem.ensure(c)

	# Verlauf der letzten 12 Monate rückwärts ergänzen, damit Jahresraten sofort stimmen
	c.recent_real_gdp.clear()
	c.recent_prices.clear()
	for i in range(12, -1, -1):
		c.recent_real_gdp.append(y0 / pow(1.0 + k["trend_growth"] / 100.0, i / 12.0))
		c.recent_prices.append(1.0 / pow(1.0 + c.inflation / 100.0, i / 12.0))
	c.growth = k["trend_growth"]
	_record_history(c)


func _init_central_banks(state: GameState) -> void:
	var banks := {}
	for area in _currency_areas(state):
		var agg := _area_aggregate(state, area)
		# neutraler Zins so, dass die Taylor-Regel zu Beginn den echten Leitzins liefert
		var rate: float = agg["rate"]
		var neutral: float = rate - agg["inflation"] - 0.5 * (agg["inflation"] - INFLATION_TARGET)
		# Länder mit hoher Inflation (Argentinien, Türkei …) liegen weit unter der Regel. Ein daraus
		# berechneter neutraler Zins von −40 % würde die Inflation endlos anheizen: auf übliche Werte begrenzen.
		neutral = clampf(neutral, -1.5, 3.5)
		banks[area] = {"rate": rate, "neutral": neutral}
	state.world["central_banks"] = banks


# ---------------------------------------------------------------------------
# Monatlicher Schritt
# ---------------------------------------------------------------------------

func monthly(state: GameState) -> void:
	IndicatorSystem.update_world(state)
	_update_central_banks(state)
	# Produktivität des führenden Landes (Maßstab für Aufholwachstum)
	var frontier := 0.0
	for id in state.country_ids:
		var fc := state.country(id)
		frontier = maxf(frontier, fc.potential_real / maxf(0.001, _labor(fc)))
	state.world["frontier"] = frontier
	var p_world := _world_price(state)
	var fx: Dictionary = state.world["fx"]
	# Nachfrage der Handelspartner: tatsächliche Importe im Vergleich zu dem, was sie bei
	# normaler Auslastung importieren würden. Eine Rezession beim Nachbarn senkt die eigenen Exporte.
	# Beträge in Weltwährung (durch den Wechselkurs), sonst blähen Länder mit hoher Inflation die Summe auf.
	var actual := 0.0
	var normal := 0.0
	var by_country := {}
	for id in state.country_ids:
		var c := state.country(id)
		var f := float(fx.get(_area_of(c), 1.0))
		var n: float = _start_imports(c) * c.potential_real * c.price_level / float(c.calib["y0"]) / f
		by_country[id] = [c.imports / f, n]
		actual += c.imports / f
		normal += n
	for id in state.country_ids:
		var c := state.country(id)
		var others_actual: float = actual - by_country[id][0]
		var others_normal: float = normal - by_country[id][1]
		var partner_idx := others_actual / others_normal if others_normal > 0.0 else 1.0
		# Weltmarktpreis in Landeswährung
		_step_country(state, c, partner_idx, p_world * float(fx.get(_area_of(c), 1.0)))


## Detailländer werden mit voller Genauigkeit gerechnet: das Spielerland, die ursprünglichen
## Europa-Länder und die 40 größten Volkswirtschaften. Die Liste entsteht einmal je Spielstand.
const DETAIL_LARGEST := 40

static func is_detail(state: GameState, cid: String) -> bool:
	if not state.world.has("detail_ids"):
		var ids: Array = Array(state.country_ids)
		ids.sort_custom(func(a, b): return state.country(a).gdp > state.country(b).gdp)
		var d := {}
		for cid2 in ids.slice(0, DETAIL_LARGEST):
			d[cid2] = true
		for cid2 in ["DEU", "FRA", "ITA", "ESP", "POL", "NLD", "BEL", "AUT", "CHE", "CZE", "DNK", "GBR"]:
			d[cid2] = true
		state.world["detail_ids"] = d
	return state.is_player(cid) or (state.world["detail_ids"] as Dictionary).has(cid)


func _start_imports(c: CountryState) -> float:
	var src: Dictionary = defs.countries[c.id]
	return float(src["imports_pct_gdp"]) / 100.0 * float(src["gdp_bn_eur"])


func _step_country(state: GameState, c: CountryState, partner_idx: float, p_world: float) -> void:
	var k := c.calib
	var ex := {}
	_migrate(c)
	# Sozialgesetze: Empfänger × Leistung ergibt die Ausgaben für Renten und Soziales
	social.monthly(c, c.potential_real * c.price_level, state.date.month)

	# 0) Ministerien setzen Haushaltsbeschlüsse schrittweise um (Ausschreibungen, Personal, Projekte)
	for item in c.budget:
		var cur := float(c.budget_eff.get(item, c.budget[item]))
		c.budget_eff[item] = cur + (float(c.budget[item]) - cur) * BUDGET_EXECUTION

	# 1) Verzögerte Wirkung der Haushaltsposten
	for item in STOCK_ITEMS:
		var base: float = k["base_budget"].get(item, 0.0)
		var ratio: float = _bud(c, item) / base if base > 0.0 else 1.0
		var lag := float(defs.budget_index[item]["lag_years"])
		c.stocks[item] += (ratio - c.stocks[item]) * DT / lag

	# Unterposten (Schulen, Krankenhäuser, Kitas ...) wirken mit eigener Verzögerung
	programs.monthly(c, DT)
	# Bauprojekte: Baufortschritt, Fertigstellung, Wirkungen
	projects.monthly(state, c)

	# 2) Angebot: Produktivität, Bevölkerung, Kapital
	k["catch_up"] = _catch_up(state, c)
	var g_tfp: float = k["trend_tfp"] + _policy_tfp(c) + float(k["catch_up"])
	c.tfp *= pow(1.0 + g_tfp, DT)
	c.population *= pow(1.0 + (c.population_growth + c.mod("pop_growth")) / 100.0, DT)
	# Gesetze verschieben die strukturelle Arbeitslosigkeit langsam
	# Untergrenze: Jobwechsel und Saison sorgen immer für etwas Arbeitslosigkeit (friktionell)
	var u_nat_target := maxf(minf(2.0, float(k.get("u0", 2.0))), float(k.get("u0", c.natural_unemployment)) + c.mod("nat_unemp"))
	c.natural_unemployment += (u_nat_target - c.natural_unemployment) * 0.04
	c.capital += (c.investment / c.price_level - DEPRECIATION * c.capital) * DT
	c.potential_real = c.tfp * pow(c.capital, ALPHA) * pow(_labor(c), 1.0 - ALPHA) \
		* (1.0 - c.mod("strike")) * (1.0 + c.mod("territory")) * (1.0 - 0.8 * c.mod("occupied"))

	# 3) Zinsen
	c.policy_rate = state.world["central_banks"][_area_of(c)]["rate"]
	c.bond_yield = finance.bond_yield(c, TERM_PREMIUM)
	# Alte Anleihen laufen aus und werden zum aktuellen Zins ersetzt (Laufzeit je Land), neue Schulden
	# kommen zum aktuellen Zins hinzu. Ohne Marktzugang gibt es keine neuen Anleihen: der Durchschnittszins bleibt.
	if FinanceSystem.access_open(c) and c.debt > 0.0:
		var mat := float(k.get("maturity", 7.0))
		var renewed := clampf((c.debt / mat + maxf(0.0, c.deficit)) * DT / c.debt, 0.0, 0.2)
		c.avg_debt_rate += (c.bond_yield - c.avg_debt_rate) * renewed
	# Unternehmen und Haushalte zahlen nur einen Teil des staatlichen Risikoaufschlags mit
	var real_rate := c.bond_yield - 0.5 * FinanceSystem.country_spread(c) - c.expected_inflation
	var interest := c.avg_debt_rate / 100.0 * c.debt

	# 4) Preise dieses Monats: zugrunde liegende Inflation plus Mehrwertsteuer-Effekt
	var vat_part := c.vat_shock_pending * 0.2
	c.vat_shock_pending -= vat_part
	c.price_level *= pow(1.0 + c.underlying_inflation / 100.0, DT) * (1.0 + vat_part)

	# 5) Nachfrage: BIP als Gleichgewicht von Einkommen und Ausgaben (Multiplikator).
	#    Haushalte passen ihren Konsum nur langsam an ein neues Einkommen an.
	var ypot_n := c.potential_real * c.price_level
	var parts := _spending_parts(c, ypot_n)
	var export_market := partner_idx * ypot_n / float(k["y0"])
	# Exporte je Branche (Nachfrage der Partner, Kosten, Energiepreise), zusammen die Exporte des Landes
	var e_rel := IndicatorSystem.energy_rel(state, c)
	var x := sector_sys.exports(c, export_market, p_world, e_rel)
	var rate_effect := exp(-0.01 * (real_rate - k["r_real0"]))
	var conf_c := 1.0 + 0.5 * (c.confidence - 1.0)
	var cons_prev := c.consumption * ypot_n / float(k.get("ypot_prev", ypot_n))
	k["ypot_prev"] = ypot_n
	var y := c.gdp
	var flows := {}
	var cons := 0.0
	var inv := 0.0
	var imp := 0.0
	var consume_mod := 1.0 + c.mod("consume") / 100.0
	# Selbstkorrektur (Löhne, Preise, Zinsen bringen die Wirtschaft zum Potenzial zurück) wirkt über die
	# private Nachfrage, nicht als eigener Posten: So ergeben die BIP-Anteile zusammen wirklich 100 %.
	var priv_adj := maxf(0.5, 1.0 + c.demand_adjustment * float(k.get("adj_scale", 2.0)))
	# Kleinere Länder: weniger Rechenschritte (Startwert ist das Vormonats-BIP, das Gleichgewicht ändert sich kaum)
	for i in (12 if is_detail(state, c.id) else 5):
		flows = _income_flows(c, y, parts)
		var disp_q := HouseholdModel.disposable(flows, parts["social"] + parts["pensions"])
		var cons_target: float = float(k["c_scale"]) * HouseholdModel.consumption(disp_q) * conf_c * rate_effect * consume_mod
		cons = cons_prev + (cons_target * priv_adj - cons_prev) * CONSUMPTION_SMOOTHING
		inv = c.investment_share * y * priv_adj
		imp = float(k["m_share"]) * (cons + inv + parts["purchases"]) * pow(c.price_level / p_world, 0.3)
		var y_new: float = cons + inv + parts["purchases"] + x - imp + float(k["auto_share"]) * ypot_n
		y = 0.5 * y + 0.5 * y_new

	# Kapazität: Über das Potenzial hinaus kann nur produziert werden, solange es freie Arbeitskräfte
	# gibt (Arbeitslose über dem Minimum) plus etwas Überstunden. Was darüber hinaus nachgefragt
	# wird, fließt zur Hälfte in Importe, der Rest treibt Preise und Löhne.
	var demand_ratio := y / ypot_n
	var output_ratio := demand_ratio
	var margin := capacity_margin(c)
	if demand_ratio > 1.0:
		output_ratio = 1.0 + margin * tanh((demand_ratio - 1.0) / margin)
	var excess := (demand_ratio - output_ratio) * ypot_n
	imp += 0.5 * excess
	y = output_ratio * ypot_n
	k["demand_pressure"] = demand_ratio - output_ratio
	flows = _income_flows(c, y, parts)

	c.gdp = y
	c.consumption = cons
	c.investment = inv
	c.government = parts["purchases"]
	c.transfers = parts["social"] + parts["pensions"]
	c.exports = x
	c.imports = imp
	c.wages = flows["wages"]
	c.profits = flows["profits"]
	c.disposable_income = flows["disposable"]
	# Branchen: Nachfrage verteilen, Lieferketten durchrechnen, mit dem BIP abgleichen
	sector_sys.distribute(c, _final_demand(cons, inv, parts), y, imp, flows["wages"], e_rel, real_rate - float(k["r_real0"]))

	c.gdp_real = c.gdp / c.price_level
	var gap := c.output_gap()
	# Langfristig passen sich Löhne und Preise an, die Wirtschaft kehrt zum Potenzial zurück
	# Ein Dämpfungsglied (Änderung der Auslastung) verhindert, dass die Wirtschaft nach einem Schock
	# über das Ziel hinausschießt: Konjunkturreaktionen verlaufen wie in Studien buckelförmig statt wellenförmig.
	var gap_prev := float(k.get("gap_prev", gap))
	k["gap_prev"] = gap
	c.demand_adjustment = clampf(c.demand_adjustment - 0.025 * gap - 0.3 * (gap - gap_prev), -0.08, 0.15)

	# 6) Investitionen passen sich langsam an Steuern, Zinsen und Vertrauen an
	var t_corp: float = c.taxes["corporate"]
	var t_corp0: float = k["base_taxes"]["corporate"]
	var t_cg: float = c.taxes["capital_gains"]
	var t_cg0: float = k["base_taxes"]["capital_gains"]
	var f_tax: float = pow((1.0 - t_corp) / (1.0 - t_corp0), 1.2) * pow((1.0 - t_cg) / (1.0 - t_cg0), 0.3) \
		* (1.0 - 0.15 * (c.taxes["energy"] - k["base_taxes"]["energy"]))
	var f_rate := exp(-0.04 * (real_rate - k["r_real0"]))
	var f_conf := clampf(1.0 + 1.0 * (c.confidence - 1.0), 0.6, 1.3)
	var f_law := 1.0 + c.mod("invest") / 100.0
	# Ertragslage: Sinken die Gewinne (z. B. durch höhere Lohnkosten), investieren Unternehmen weniger
	var f_profit := clampf(1.0 + 0.8 * (flows["profits"] / maxf(1.0, PROFIT_SHARE * y) - 1.0), 0.7, 1.3)
	f_law *= f_profit
	f_tax *= TaxBases.investment_factor(c)
	# Akzelerator: Bei ausgelasteten Kapazitäten bauen Firmen aus, bei leeren Hallen nicht
	var f_acc := clampf(1.0 + INVEST_ACCEL * gap, 0.85, 1.12)
	# Abnehmender Kapitalertrag: Je mehr Kapital je Produktion schon da ist, desto weniger lohnt sich
	# jede weitere Maschine (neoklassisch: Grenzprodukt des Kapitals sinkt). Hält die Quote realistisch.
	var ky := c.capital / maxf(1.0, c.potential_real)
	var f_mpk := pow(maxf(0.5, ky / CAPITAL_OUTPUT), -1.2)
	f_acc *= f_mpk
	var inv_target: float = INVESTMENT_SHARE * f_tax * f_rate * f_conf * f_law * f_acc
	c.investment_share += (inv_target - c.investment_share) * 0.08
	ex["investment"] = [
		["Unternehmens-, Gewerbe-, Vermögen-, Kapital- und Energiesteuern", (f_tax - 1.0) * 100.0],
		["Zinsniveau", (f_rate - 1.0) * 100.0],
		["Wirtschaftsvertrauen", (f_conf - 1.0) * 100.0],
		["Gesetze und Ertragslage der Unternehmen", (f_law - 1.0) * 100.0],
		["Auslastung und vorhandener Kapitalbestand", (f_acc - 1.0) * 100.0],
	]

	# 7) Arbeitsmarkt (Okun-Gesetz): Unterauslastung kostet Arbeitsplätze
	var okun := 0.45 * maxf(0.2, 1.0 + c.mod("okun"))
	var wage_jobs := WAGE_JOBS * float(k.get("ws_gap", 0.0)) * 100.0
	var u_target := clampf(c.natural_unemployment - okun * gap * 100.0 + wage_jobs, 1.0, 45.0)
	c.unemployment += (u_target - c.unemployment) * 0.2
	ex["unemployment"] = [
		["Strukturelle Arbeitslosigkeit", c.natural_unemployment],
		["Lohnkosten (Lohnquote über normal)", wage_jobs],
		["Konjunktur", c.unemployment - c.natural_unemployment - wage_jobs],
	]
	# 7b) Lohnbildung: knapper Arbeitsmarkt treibt die Löhne über die Produktivität hinaus,
	#     Inflationsüberraschungen holen Löhne mit Verzögerung nach.
	_update_wages(c)

	# 8) Inflation (Phillips-Kurve): Erwartungen + Auslastung
	var pressure := float(k.get("demand_pressure", 0.0))
	# Gelddrucken: Finanziert die Zentralbank den Staat, verliert die Währung an Wert
	var printing := 2.0 * float(c.finance.get("monetized", 0.0))
	# Geldpolitik wirkt nicht nur über die Nachfrage, sondern auch direkt über Wechselkurs und Erwartungen:
	# Ein um 1 Punkt höherer realer Leitzins drückt die Preise um etwa 0,25 Punkte (Studien der EZB: 0,2 bis 0,4
	# nach zwei Jahren, zusammen mit dem Nachfragekanal).
	var stance := c.policy_rate - c.expected_inflation
	if not k.has("stance0"):
		k["stance0"] = stance
	var monetary := -0.25 * (stance - float(k["stance0"]))
	# Lohnstückkosten: Steigt die Lohnquote, geben Firmen einen Teil über die Preise weiter
	var ulc := ULC_PASS * float(k.get("ws_growth", 0.0))
	var pi_star := c.expected_inflation + 0.3 * gap * 100.0 + 0.25 * pressure * 100.0 + c.mod("inflation") + printing + monetary + ulc
	# Löhne und Preise sinken nur widerwillig: Deflation bleibt schwach
	if pi_star < 0.0:
		pi_star *= 0.35
	c.underlying_inflation += (pi_star - c.underlying_inflation) * 0.12
	# Erwartungen bleiben am Ziel verankert, solange die Zentralbank glaubwürdig ist. Hohe Inflation und
	# Gelddrucken lösen den Anker: dann erwarten alle weiter steigende Preise (Lohn-Preis-Spirale).
	var anchor := 0.75
	if c.inflation > 5.0:
		anchor -= 0.04 * (c.inflation - 5.0)
	anchor = clampf(anchor - 0.04 * float(c.finance.get("monetized", 0.0)), 0.05, 0.75)
	var exp_speed := 0.05 if anchor >= 0.75 else 0.12
	c.expected_inflation += (anchor * INFLATION_TARGET + (1.0 - anchor) * c.inflation - c.expected_inflation) * exp_speed
	# Verbraucherpreise: Kernpreise plus Energie, Lebensmittel und Mieten (IndicatorSystem)
	_push_recent(c.recent_prices, indicator_sys.update_prices(state, c))
	_push_recent(c.recent_real_gdp, c.gdp_real)
	c.inflation = (c.recent_prices[-1] / c.recent_prices[0] - 1.0) * 100.0
	c.growth = (c.recent_real_gdp[-1] / c.recent_real_gdp[0] - 1.0) * 100.0
	ex["inflation"] = [
		["Inflationserwartung", c.expected_inflation],
		["Auslastung der Wirtschaft", 0.3 * gap * 100.0],
		["Übernachfrage (mehr Nachfrage als Produktion)", 0.25 * pressure * 100.0],
		["Gelddrucken der Zentralbank für den Staat", printing],
		["Geldpolitik (Wechselkurs, Erwartungen)", monetary],
		["Lohnstückkosten (Löhne steigen schneller als die Produktivität)", ulc],
		["Mehrwertsteuer und Sondereffekte", c.inflation - c.underlying_inflation],
	]
	ex["growth"] = [
		["Wachstum des Potenzials (Produktivität, Kapital, Arbeitskräfte)", _potential_growth(c)],
		["Konjunktur (Änderung der Auslastung)", c.growth - _potential_growth(c)],
	]

	# 8b) Kalte Progression: Ohne Anpassung des Tarifs rutschen Einkommen durch Inflation in höhere Stufen
	var indexed := clampf(1.0 + c.mod("tax_index"), 0.0, 1.0)
	k["creep"] = float(k.get("creep", 1.0)) * (1.0 + BRACKET_CREEP * maxf(0.0, c.inflation) / 100.0 * (1.0 - indexed) * DT)

	# 9) Staatshaushalt und Schulden
	var vat := _vat_revenue(c, cons)
	_update_budget(c, parts, flows, vat, interest, _extra_taxes(c, y, cons))
	c.debt = maxf(0.0, c.debt + c.deficit * DT)
	finance.monthly(state, c, float(parts["cut_amount"]))
	ex["bond_yield"] = [
		["Leitzins der Zentralbank", c.policy_rate],
		["Laufzeitprämie", TERM_PREMIUM],
		["Risikoaufschlag (Bonität %s)" % FinanceSystem.rating(c), c.bond_yield - c.policy_rate - TERM_PREMIUM],
	]

	# 10) Vertrauen
	# Schwellen: übliche Werte, bei Ländern mit schon hoher Inflation, Schuld oder Defizit der Startwert
	# (Japan mit 240 % Schulden oder Nigeria mit 25 % Inflation starten nicht in einer Vertrauenskrise,
	# erst eine Verschlechterung gegenüber dem Start kostet Vertrauen)
	var conf_target := 1.0 + 0.5 * gap - 0.02 * maxf(0.0, c.inflation - maxf(4.0, float(k.get("infl0", 0.0)))) \
		- 0.3 * maxf(0.0, c.debt_ratio() - maxf(1.3, float(k.get("debt0", 0.0)))) \
		- 0.012 * maxf(0.0, c.deficit_pct() - maxf(4.0, float(k.get("deficit0", 0.0)))) \
		+ c.mod("confidence")
	c.confidence = clampf(c.confidence + (conf_target - c.confidence) * 0.1, 0.7, 1.2)

	var disp_q := HouseholdModel.disposable(flows, parts["social"] + parts["pensions"])
	c.indicators["households"] = HouseholdModel.summary(c, disp_q, float(k["c_scale"]), c.prices["inflation"])
	indicator_sys.update_indicators(c, real_rate - float(k["r_real0"]), pressure, quality(c), p_world, e_rel)
	c.explain.merge(ex, true)
	_record_history(c)
	_check_warnings(state, c)


# ---------------------------------------------------------------------------
# Bausteine
# ---------------------------------------------------------------------------

func _labor(c: CountryState) -> float:
	return c.population * LABOR_FORCE_SHARE * (1.0 - c.natural_unemployment / 100.0) * (1.0 + c.mod("labor") / 100.0) \
		* float(c.calib.get("labor_tax_factor", 1.0))


## Produktivitätswachstum durch Politik (Gesetze, Programme, Bauprojekte, Minister, Abwanderung ...)
## mit abnehmenden Erträgen: Je näher der aufgebaute Vorsprung an TFP_POLICY_LIMIT, desto weniger
## bringt jede weitere Maßnahme. Verschlechterungen wirken voll.
func _policy_tfp(c: CountryState) -> float:
	var k := c.calib
	var g := c.mod("tfp") / 100.0
	var boost := float(k.get("tfp_boost", 0.0))
	if g > 0.0:
		g *= clampf(1.0 - boost / TFP_POLICY_LIMIT, 0.0, 1.0)
	k["tfp_boost"] = boost + g * DT
	k["tfp_policy_eff"] = g
	return g


## Lohnquote (Abweichung vom Normalwert) und ihr Wachstum in Pp. pro Jahr
func _update_wages(c: CountryState) -> void:
	var k := c.calib
	var ws_gap := float(k.get("ws_gap", 0.0))
	var u_gap := c.unemployment - c.natural_unemployment
	# Gemessen am Start, damit Länder mit schon hoher Inflation (Türkei, Argentinien) nicht sofort kippen
	if not k.has("wage_surprise0"):
		k["wage_surprise0"] = c.expected_inflation - c.inflation
	var surprise := c.expected_inflation - c.inflation - float(k["wage_surprise0"])
	# reales Lohnwachstum über der Produktivität, Pp. pro Jahr
	var push := -WAGE_SLACK * u_gap + WAGE_CATCHUP * clampf(surprise, -10.0, 10.0) + c.mod("wage_push")
	var growth := push - WAGE_REVERSION * ws_gap / (WAGE_SHARE + ws_gap) * 100.0
	var new_gap := clampf(ws_gap + (WAGE_SHARE + ws_gap) * growth / 100.0 * DT, -WAGE_GAP_MAX, WAGE_GAP_MAX)
	k["ws_growth"] = (new_gap - ws_gap) / (WAGE_SHARE + ws_gap) * 100.0 / DT
	k["ws_gap"] = new_gap
	c.explain["wages"] = [
		["Arbeitsmarkt (Arbeitslosigkeit über/unter dem Gleichgewicht)", -WAGE_SLACK * u_gap],
		["Nachholen der Inflation", WAGE_CATCHUP * clampf(surprise, -10.0, 10.0)],
		["Lohnpolitik (Gesetze)", c.mod("wage_push")],
		["Rückkehr zur normalen Lohnquote", -WAGE_REVERSION * ws_gap / (WAGE_SHARE + ws_gap) * 100.0],
	]


## Wie weit die Wirtschaft kurzfristig über ihr Potenzial hinaus produzieren kann (Anteil)
func capacity_margin(c: CountryState) -> float:
	var floor_u := maxf(1.5, 0.4 * c.natural_unemployment)
	return clampf(CAPACITY_BASE + CAPACITY_PER_SLACK * maxf(0.0, c.unemployment - floor_u) / 100.0, 0.01, 0.15)


## Aufholwachstum: Länder mit niedrigerer Produktivität als das führende Land können schneller
## wachsen, aber nur mit guten Institutionen (Bildung, Forschung, Infrastruktur, Verwaltung, Justiz).
## Zu Beginn (alle Bestände = 1) ist der Beitrag 0, denn das heutige Aufholtempo steckt im Trend.
func _catch_up(state: GameState, c: CountryState) -> float:
	var frontier := float(state.world.get("frontier", 0.0))
	var prod := c.potential_real / maxf(0.001, _labor(c))
	if frontier <= 0.0 or prod <= 0.0:
		return 0.0
	var gap := log(maxf(1.0, frontier / prod))
	return CONVERGENCE * gap * clampf(quality(c) - 1.0, -0.5, 1.5)


## Qualität der Institutionen, 1 = wie zu Spielbeginn
func quality(c: CountryState) -> float:
	var q := 0.0
	for item in QUALITY_ITEMS:
		q += float(c.stocks.get(item, 1.0))
	return q / QUALITY_ITEMS.size()


## Staatsausgaben aus dem Haushalt. Basis ist das nominale Produktionspotenzial,
## damit Ausgaben in einer Rezession nicht automatisch mitschrumpfen.
func _spending_parts(c: CountryState, ypot_n: float) -> Dictionary:
	var purchases := 0.0
	var items := {}
	for item in PURCHASE_ITEMS:
		var v: float = _bud(c, item) / 100.0 * ypot_n
		items[item] = v
		purchases += v
	# Soziales und Renten ergeben sich aus den Sozialgesetzen (siehe SocialSystem) und steigen
	# automatisch, wenn mehr Menschen arbeitslos sind oder in Rente gehen
	var social_spend: float = _bud(c, "social") / 100.0 * ypot_n
	var pensions: float = _bud(c, "pensions") / 100.0 * ypot_n
	var aid: float = _bud(c, "development_aid") / 100.0 * ypot_n
	items["social"] = social_spend
	items["pensions"] = pensions
	items["development_aid"] = aid
	# Zusatzkosten durch Gesetze (z. B. Grundeinkommen), wirken wie Staatsausgaben
	var law_cost := c.mod("spend") / 100.0 * ypot_n
	items["laws"] = law_cost
	purchases += law_cost
	# Bauprojekte: Baustellen und Betrieb fertiger Anlagen
	var pr := projects.annual_spending(c)
	var proj_cost := float(pr["build"]) + float(pr["run"])
	if proj_cost > 0.0:
		items["projects"] = proj_cost
		purchases += proj_cost
	# Krieg und Außenpolitik (DiplomacySystem): Einsatzkosten, Wiederaufbau, Versorgung von Flüchtlingen
	for key in ["war", "rebuild", "refugees"]:
		var v := c.mod(key + "_cost") / 100.0 * ypot_n
		if v > 0.0:
			items[key] = v
			purchases += v
	# Ohne Zugang zu den Finanzmärkten muss der Staat zwangsweise kürzen (alle Posten gleichmäßig)
	var keep := 1.0 - float(c.finance.get("cut", 0.0))
	var cut_amount := (purchases + social_spend + pensions + aid) * (1.0 - keep)
	if keep < 1.0:
		for key in items:
			items[key] = float(items[key]) * keep
	return {"purchases": purchases * keep, "social": social_spend * keep, "pensions": pensions * keep, "aid": aid * keep,
		"items": items, "cut_amount": cut_amount}


## Einkommen, direkte Steuern und verfügbares Einkommen bei gegebenem BIP.
func _income_flows(c: CountryState, y: float, parts: Dictionary) -> Dictionary:
	var k := c.calib
	var bt: Dictionary = k["base_taxes"]
	# Lohnquote: Normalwert plus Abweichung aus der Lohnbildung (Arbeitsmarkt, Inflation, Lohnpolitik).
	# Höhere Lohnquote geht zulasten der Gewinne; die Preiswirkung läuft über die Inflation (Lohnstückkosten).
	var ws_gap := float(k.get("ws_gap", 0.0))
	var wages := (WAGE_SHARE + ws_gap) * y
	var profits := (PROFIT_SHARE - ws_gap) * y
	# Lohngesetze (Mindestlohn, Tarifbindung, Arbeitszeit): höhere Löhne sind Kaufkraft für die Beschäftigten
	# und Kosten für die Unternehmen. Etwa 30 % geben Unternehmen über höhere Preise weiter (Gesetzeswirkung
	# "price_level"), den Rest tragen die Gewinne. Beschäftigungsverluste wirken über die strukturelle Arbeitslosigkeit.
	var low_extra := c.mod("low_wage") / 100.0 * wages
	var cost_extra := c.mod("labor_cost") / 100.0 * wages
	wages += low_extra + cost_extra
	profits -= 0.7 * (low_extra + cost_extra)
	var t_inc: float = c.taxes["income"]
	var t_soc: float = c.taxes["social"]
	var t_corp: float = c.taxes["corporate"]
	# Höhere Sätze verkleinern die Bemessungsgrundlage (Ausweichen, Abwanderung)
	var scale: float = k.get("tax_scale", 1.0)
	# Ausweichen: Das zu versteuernde Einkommen hängt am Netto-Anteil (1 − Steuer − Abgaben), Elastizität 0,25.
	# Ertragsmaximum damit bei etwa (1 − Abgaben) / 1,25, also rund 60 bis 65 % Einkommensteuer.
	# Weich abgerundet: Liegen Steuer und Abgaben zusammen bei 100 % oder mehr, bricht die Grundlage weg
	var net_rel := _net_share(1.0 - t_inc - t_soc) / _net_share(1.0 - float(bt["income"]) - float(bt["social"]))
	var income_tax := scale * t_inc * wages * pow(net_rel, ETI) * float(k.get("creep", 1.0))
	var social_contrib := scale * t_soc * wages * pow(net_rel, ETI_SOCIAL)
	var corporate_tax := scale * t_corp * PROFIT_TAX_BASE * y * exp(-2.0 * (t_corp - bt["corporate"]))
	# Steuern mit eigener Bemessungsgrundlage (Gewerbe, Vermögen, Erbschaft, Grund) und Grundfreibetrag
	var own := TaxBases.revenues(c, y)
	var relief := TaxBases.income_relief(c)
	income_tax = maxf(0.0, income_tax - relief)
	var asset: float = own["wealth"] + own["inheritance"] + own["property"]
	var disposable: float = wages - income_tax - social_contrib + parts["social"] + parts["pensions"] \
		+ 0.5 * (profits - corporate_tax - own["trade"]) - asset
	return {
		"wages": wages, "profits": profits, "income_tax": income_tax,
		"social_contrib": social_contrib, "corporate_tax": corporate_tax, "disposable": disposable,
		"trade_tax": own["trade"], "asset_taxes": own, "income_relief": relief, "low_wage": low_extra,
	}


## Netto-Anteil vom Bruttolohn, weich auf über 0 begrenzt (verhält sich darüber wie 1 − Abgabenquote)
static func _net_share(x: float) -> float:
	return 0.05 * log(1.0 + exp(clampf(x, -2.0, 2.0) / 0.05))


func _vat_revenue(c: CountryState, cons: float) -> float:
	var t: float = c.taxes["vat"]
	var t0: float = c.calib["base_taxes"]["vat"]
	return float(c.calib.get("tax_scale", 1.0)) * t / (1.0 + t) * cons * VAT_BASE * exp(-1.0 * (t - t0))


func _update_budget(c: CountryState, parts: Dictionary, flows: Dictionary, vat: float, interest: float, extra: Dictionary) -> void:
	var admin := 1.0 + 0.1 * clampf(c.stocks.get("administration", 1.0) - 1.0, -0.5, 0.5)
	c.revenue = {
		"income": flows["income_tax"],
		"social": flows["social_contrib"],
		"corporate": flows["corporate_tax"],
		"trade": flows["trade_tax"],
		"vat": vat,
		"capital_gains": extra["capital_gains"],
		"energy": extra["energy"],
		"excise": extra["excise"],
		"wealth": flows["asset_taxes"]["wealth"],
		"inheritance": flows["asset_taxes"]["inheritance"],
		"property": flows["asset_taxes"]["property"],
		"other": float(c.calib["other_revenue_share"]) * c.gdp * admin,
		"laws": c.mod("revenue") / 100.0 * c.gdp,
	}
	c.spending = (parts["items"] as Dictionary).duplicate()
	c.spending["interest"] = interest
	c.total_revenue = 0.0
	for v in c.revenue.values():
		c.total_revenue += v
	c.total_spending = 0.0
	for v in c.spending.values():
		c.total_spending += v
	c.deficit = c.total_spending - c.total_revenue


## Kapitalertrag-, Energie- und Verbrauchsteuern. Höhere Sätze verkleinern die Bemessungsgrundlage
## (Kapital wandert ab, weniger Energie- und Tabakverbrauch).
func _extra_taxes(c: CountryState, y: float, cons: float) -> Dictionary:
	var bt: Dictionary = c.calib.get("base_taxes", c.taxes)
	var t_cg: float = c.taxes["capital_gains"]
	var t_en: float = c.taxes["energy"]
	var t_ex: float = c.taxes["excise"]
	return {
		"capital_gains": t_cg * CAPITAL_INCOME * y * exp(-1.5 * (t_cg - float(bt.get("capital_gains", t_cg)))),
		"energy": t_en / (1.0 + t_en) * ENERGY_SHARE * cons * exp(-0.6 * (t_en - float(bt.get("energy", t_en)))),
		"excise": t_ex / (1.0 + t_ex) * EXCISE_SHARE * cons * exp(-1.0 * (t_ex - float(bt.get("excise", t_ex)))),
	}


func _add_missing_budget(c: CountryState) -> void:
	for item in defs.budget_items:
		if not c.budget.has(item["id"]):
			c.budget[item["id"]] = float(item.get("default_pct", 0.0))


## Verkehr und Pflege aus Infrastruktur bzw. Gesundheit herauslösen (Summe bleibt gleich)
func _carve_budget(budget: Dictionary, id: String) -> void:
	var carve: Dictionary = defs.budget_carve
	for item in carve:
		if item.begins_with("_") or budget.has(item):
			continue
		var src: String = carve[item]["from"]
		var pct := minf(float(carve[item]["pct"].get(id, carve[item]["default"])), 0.7 * float(budget.get(src, 0.0)))
		budget[item] = pct
		budget[src] = float(budget.get(src, 0.0)) - pct


func _add_missing_allowances(c: CountryState) -> void:
	for a in defs.allowances:
		if not c.allowances.has(a["id"]):
			c.allowances[a["id"]] = float(a.get("defaults", {}).get(c.id, a.get("default", 0.0)))


func _add_missing_taxes(c: CountryState) -> void:
	for t in defs.taxes:
		if not c.taxes.has(t["id"]):
			c.taxes[t["id"]] = float(t.get("defaults", {}).get(c.id, t.get("default", 0.0)))


## Ältere Spielstände nachrüsten (neue Steuern, Haushaltsumsetzung)
func _migrate(c: CountryState) -> void:
	# Spielstände vor den 16 Branchen, Einkommensgruppen und Preisindizes
	if not c.calib.has("c_scale"):
		var fl := {"wages": c.wages, "income_tax": float(c.revenue.get("income", 0.0)), "social_contrib": float(c.revenue.get("social", 0.0)),
			"profits": c.profits, "corporate_tax": float(c.revenue.get("corporate", 0.0))}
		c.calib["c_scale"] = c.consumption / maxf(1.0, HouseholdModel.consumption(HouseholdModel.disposable(fl, c.transfers)))
	if c.sectors.is_empty() or not (c.sectors.values()[0] is Dictionary):
		var d := float(c.spending.get("defense", 0.0))
		sector_sys.init_country(c, c.gdp, {"consumption": c.consumption, "investment": c.investment,
			"government": c.government - d, "defense": d}, c.exports)
	if c.prices.is_empty():
		indicator_sys.init_country(c)
	if not c.calib.has("maturity"):
		c.calib["maturity"] = float(defs.debt_maturity.get(c.id, 7.0))
	if not c.budget.has("transport"):
		# Spielstände vor den Ressorts Verkehr und Pflege
		for d in [c.budget, c.budget_eff, c.calib["base_budget"]]:
			_carve_budget(d, c.id)
		for item in ["transport", "care"]:
			c.stocks[item] = 1.0
		programs.init_country(c)
	var new_taxes := c.taxes.size() < defs.taxes.size()
	if new_taxes:
		_add_missing_taxes(c)
	_add_missing_allowances(c)
	var bt: Dictionary = c.calib["base_taxes"]
	for t in c.taxes:
		if not bt.has(t):
			bt[t] = c.taxes[t]
	if not c.calib.has("tax_factor"):
		# Spielstände vor den Steuern mit eigener Bemessungsgrundlage: Einnahmen aus "sonstige" umbuchen
		var own := TaxBases.calibrate(defs, c, c.gdp)
		c.calib["other_revenue_share"] = maxf(0.005, float(c.calib["other_revenue_share"]) - own / c.gdp)
	if c.budget.size() < defs.budget_items.size():
		_add_missing_budget(c)
		for item in c.budget:
			if not c.calib["base_budget"].has(item):
				c.calib["base_budget"][item] = c.budget[item]
				c.stocks[item] = 1.0
	if c.budget_eff.is_empty() or c.budget_eff.size() < c.budget.size():
		for item in c.budget:
			if not c.budget_eff.has(item):
				c.budget_eff[item] = c.budget[item]
	# Arbeitsangebot reagiert langsam auf die Abgabenlast (Steuern und Sozialabgaben auf Arbeit)
	var wedge: float = c.taxes["income"] * float(c.calib.get("creep", 1.0)) + c.taxes["social"] - bt["income"] - bt["social"]
	var target := clampf(1.0 - 0.2 * wedge, 0.92, 1.06)
	c.calib["labor_tax_factor"] = float(c.calib.get("labor_tax_factor", 1.0)) + (target - float(c.calib.get("labor_tax_factor", 1.0))) * 0.03


## Tatsächlich ausgegebener Anteil eines Haushaltspostens (in % des BIP)
func _bud(c: CountryState, item: String) -> float:
	return float(c.budget_eff.get(item, c.budget.get(item, 0.0)))


func _potential_growth(c: CountryState) -> float:
	var k := c.calib
	var g_k := c.investment_share / (c.capital / c.gdp_real) - DEPRECIATION
	var g_tfp: float = k["trend_tfp"] + float(k.get("tfp_policy_eff", 0.0)) + float(k.get("catch_up", 0.0))
	return (g_tfp + ALPHA * g_k + (1.0 - ALPHA) * c.population_growth / 100.0) * 100.0


## Endnachfrage für die Branchen: Konsum, Investitionen, Staat (ohne Verteidigung), Verteidigung
func _final_demand(cons: float, inv: float, parts: Dictionary) -> Dictionary:
	var it: Dictionary = parts["items"]
	# Kriegskosten gehen an die Rüstungsbranche, Wiederaufbau vor allem an den Bau
	var defense := float(it.get("defense", 0.0)) + float(it.get("war", 0.0))
	var rebuild := float(it.get("rebuild", 0.0))
	return {"consumption": cons, "investment": inv, "government": float(parts["purchases"]) - defense - rebuild,
		"defense": defense, "rebuild": rebuild}


func _push_recent(arr: Array, v: float) -> void:
	arr.append(v)
	while arr.size() > 13:
		arr.pop_front()


func _record_history(c: CountryState) -> void:
	c.push_history("growth", c.growth)
	c.push_history("inflation", c.inflation)
	c.push_history("unemployment", c.unemployment)
	c.push_history("debt", c.debt_ratio() * 100.0)
	c.push_history("deficit", c.deficit_pct())
	c.push_history("gdp", c.gdp)
	c.push_history("bond_yield", c.bond_yield)
	var ind := c.indicators
	if ind.has("employment_rate"):
		c.push_history("core_inflation", float(ind["core_inflation"]))
		c.push_history("energy_inflation", float(c.prices["inflation"]["energy"]))
		c.push_history("rent_inflation", float(c.prices["inflation"]["rent"]))
		c.push_history("employment_rate", float(ind["employment_rate"]))
		c.push_history("youth_unemployment", float(ind["youth_unemployment"]))
		c.push_history("real_wage_growth", float(ind["real_wage_growth"]))
		c.push_history("consumer_climate", float(ind["consumer_climate"]))
		c.push_history("investment_climate", float(ind["investment_climate"]))
		c.push_history("insolvencies", float(ind["insolvencies"]))


# ---------------------------------------------------------------------------
# Zentralbanken: eine pro Währungsraum, Taylor-Regel
# ---------------------------------------------------------------------------

func _area_of(c: CountryState) -> String:
	return c.currency


func _currency_areas(state: GameState) -> PackedStringArray:
	var areas := PackedStringArray()
	for id in state.country_ids:
		var a := _area_of(state.country(id))
		if not areas.has(a):
			areas.append(a)
	return areas


func _area_aggregate(state: GameState, area: String) -> Dictionary:
	var w := 0.0
	var infl := 0.0
	var gap := 0.0
	var rate := 0.0
	for id in state.country_ids:
		var c := state.country(id)
		if _area_of(c) != area:
			continue
		w += c.gdp
		infl += c.inflation * c.gdp
		gap += c.output_gap() * c.gdp
		rate += c.policy_rate * c.gdp
	return {"inflation": infl / w, "gap": gap / w, "rate": rate / w}


func _update_central_banks(state: GameState) -> void:
	var banks: Dictionary = state.world["central_banks"]
	# ein Durchgang über alle Länder statt einer je Währungsgebiet (bei ~190 Ländern sonst n²)
	var acc := {}
	for id in state.country_ids:
		var c := state.country(id)
		var area := _area_of(c)
		if not banks.has(area):
			continue
		if not acc.has(area):
			acc[area] = [0.0, 0.0, 0.0]
		var a: Array = acc[area]
		a[0] += c.gdp
		a[1] += c.inflation * c.gdp
		a[2] += c.output_gap() * c.gdp
	for area in banks:
		if not acc.has(area) or float(acc[area][0]) <= 0.0:
			continue
		var a: Array = acc[area]
		var infl: float = a[1] / a[0]
		var gap: float = a[2] / a[0]
		var bank: Dictionary = banks[area]
		var target: float = bank["neutral"] + infl + 0.5 * (infl - INFLATION_TARGET) + 0.5 * gap * 100.0
		target = maxf(-0.5, target)
		bank["rate"] = bank["rate"] + (target - bank["rate"]) * 0.06


## Weltmarktpreis in Weltwährung und Wechselkurse je Währung (state.world["fx"], Start 1).
## Länder mit hoher Inflation werten ab: Der Wechselkurs folgt dem Preisniveau mit Verzögerung
## (Kaufkraftparität, Halbwertszeit gut ein halbes Jahr). Innerhalb einer Währung (Euro) gibt es keinen
## Ausgleich: Dort zählt die eigene Lohn- und Preisentwicklung voll für die Wettbewerbsfähigkeit.
## Gewichte: BIP zum Start (feste Gewichte, damit Inflation keinem Land mehr Gewicht gibt).
const FX_SPEED := 0.1

func _world_price(state: GameState) -> float:
	var fx: Dictionary = state.world.get_or_add("fx", {})
	var area_p := {}
	var area_w := {}
	for id in state.country_ids:
		var c := state.country(id)
		var a := _area_of(c)
		var w := float(c.calib.get("y0", c.gdp))
		area_p[a] = float(area_p.get(a, 0.0)) + c.price_level * w
		area_w[a] = float(area_w.get(a, 0.0)) + w
	var total := 0.0
	var p := 0.0
	for a in area_p:
		area_p[a] = float(area_p[a]) / float(area_w[a])
		if not fx.has(a):
			fx[a] = 1.0
		total += float(area_w[a])
		p += float(area_p[a]) / float(fx[a]) * float(area_w[a])
	var p_world := p / total if total > 0.0 else 1.0
	for a in area_p:
		fx[a] = float(fx[a]) + (float(area_p[a]) / p_world - float(fx[a])) * FX_SPEED
	return p_world


# ---------------------------------------------------------------------------
# Meldungen bei wichtigen Entwicklungen
# ---------------------------------------------------------------------------

func _check_warnings(state: GameState, c: CountryState) -> void:
	_check_warning_flags(state, c)
	c.flags["warn_seen"] = true


func _check_warning_flags(state: GameState, c: CountryState) -> void:
	_flag(state, c, "recession", c.growth < -0.5, c.growth > 0.5,
		"%s rutscht in die Rezession." % c.name, "%s wächst wieder." % c.name, 2)
	_flag(state, c, "inflation", c.inflation > 6.0, c.inflation < 4.0,
		"Inflation in %s steigt über 6 %%." % c.name, "Inflation in %s ist wieder gesunken." % c.name, 2)
	_flag(state, c, "unemployment", c.unemployment > 10.0, c.unemployment < 8.0,
		"Arbeitslosigkeit in %s über 10 %%." % c.name, "Arbeitslosigkeit in %s sinkt wieder." % c.name, 1)
	_flag(state, c, "debt", c.debt_ratio() > 1.5, c.debt_ratio() < 1.4,
		"Schulden von %s übersteigen 150 %% des BIP. Die Zinsen steigen." % c.name,
		"Schuldenquote von %s wieder unter 140 %%." % c.name, 2)


func _flag(state: GameState, c: CountryState, key: String, on: bool, off: bool, text_on: String,
		text_off: String, level: int) -> void:
	var active: bool = c.flags.get(key, false)
	if not active and on:
		c.flags[key] = true
		# Andere Länder, die schon so starten (Japans Schulden, Inflation in der Türkei): keine Meldung
		if c.flags.get("warn_seen", false) or state.is_player(c.id):
			state.add_event(c.id, text_on, level)
	elif active and off:
		c.flags[key] = false
		state.add_event(c.id, text_off, 0)
