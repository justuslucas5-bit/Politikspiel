class_name SocialSystem
extends RefCounted
## Sozialstaat mit konkreten Stellschrauben: Rentenalter, Rentenniveau, Grundsicherung (Regelsatz und
## Anspruchsregeln), Arbeitslosengeld (Höhe und Dauer) und Kindergeld.
##
## Die Ausgaben für Renten und Soziales werden nicht mehr per Schieberegler festgelegt, sondern
## ergeben sich jeden Monat aus "Empfänger × Leistung":
##   Renten        = Rentner × Rentenniveau × Durchschnittslohn
##   Arbeitslosengeld = Arbeitslose × Anteil mit Anspruch (hängt von der Dauer ab) × Lohnersatz × Lohn
##   Grundsicherung = Empfänger × Regelsatz (Empfänger hängen von Arbeitslosigkeit, Regelsatz und Regeln ab)
##   Kindergeld    = Kinder × Betrag
## Dazu kommen feste Posten (Beamtenpensionen, Wohngeld, Pflege, Sonstiges) als Anteil am BIP.
## Beim Start wird so geeicht, dass genau die echten Ausgaben herauskommen. Die Beträge sind echte
## Euro-Werte, eine Erhöhung des Regelsatzes um 50 € kostet also so viel, wie es real kosten würde.
##
## Wirkungen (in CountryState.soc_mods, gelesen über CountryState.mod()):
## - Rentenalter: mehr Arbeitskräfte (etwa 1,5 % je Jahr), weniger Rentner, sehr unbeliebt.
## - Großzügige Leistungen erhöhen die strukturelle Arbeitslosigkeit (längere Jobsuche, geringerer
##   Abstand zwischen Lohn und Grundsicherung), senken Armut und machen Empfänger zufriedener.
## - Kindergeld: etwas mehr Geburten, zufriedenere Familien.

const LEVERS: PackedStringArray = ["retirement_age", "pension_level", "basic_rate", "basic_rules", "ub_rate", "ub_months", "child_benefit"]
const PHASE_IN_PER_YEAR := 0.5      ## so schnell wird ein neues Rentenalter eingeführt (Jahre pro Jahr)
## % mehr Arbeitskräfte je Jahr späterer Rente. Studien: Ein höheres Rentenalter erhöht die Beschäftigung
## der betroffenen Jahrgänge um 7 (Männer) bis 10 Punkte (Frauen) (Staubli/Zweimüller, IZA DP 5863);
## viele wechseln in Arbeitslosigkeit oder Erwerbsminderung statt in Arbeit.
const LABOR_PER_YEAR := 1.1
const RULES_RECIPIENTS: Array = [1.15, 1.0, 0.88, 0.75]
const RULES_UNEMP: Array = [0.3, 0.0, -0.25, -0.45]
const RULES_UNEMPLOYED_PTS: Array = [6.0, 0.0, -8.0, -15.0]
const RULES_LOW_INCOME_PTS: Array = [3.0, 0.0, -4.0, -8.0]
const RULES_BUSINESS_PTS: Array = [-2.0, 0.0, 2.0, 3.0]
const SPELL_MONTHS := 12.0          ## typische Dauer einer Arbeitslosigkeit (für den Anteil mit Anspruch)

var defs: Definitions


func _init(p_defs: Definitions) -> void:
	defs = p_defs


# ---------------------------------------------------------------------------
# Start und Eichung
# ---------------------------------------------------------------------------

## Erwartet, dass c.budget, c.population, c.unemployment und c.calib["y0"] gesetzt sind.
func init_country(c: CountryState) -> void:
	var src: Dictionary = defs.social["countries"].get(c.id, defs.social["countries"]["DEU"])
	var law := {}
	for k in LEVERS:
		law[k] = float(src.get(k, 1.0))
	law["basic_rules"] = 1.0
	var y0 := float(c.calib.get("y0", c.gdp))
	var s := {
		"law": law,
		"base": law.duplicate(),
		"age_eff": law["retirement_age"],
		"old_share": float(src["old_share"]),
		"child_share": float(src["child_share"]),
		"basic_share": float(src["basic_share"]),
		"avg_wage0": float(src["avg_wage"]),
		"wage_per_worker0": c.wages / maxf(0.01, _employed(c)) if c.wages > 0.0 else 0.0,
		"u0": c.unemployment,
		"price0": c.price_level,
		"k": {"pen": 1.0, "ub": 1.0, "basic": 1.0, "fam": 1.0},
		"fixed": {},
		"stats": {},
	}
	c.social = s
	# Rohkosten in echten Euro, dann Eichung auf die echten Haushaltszahlen
	var raw := _raw_costs(c)
	var pens_total := float(c.budget["pensions"]) / 100.0 * y0
	var soc_total := float(c.budget["social"]) / 100.0 * y0
	var civil := pens_total * _base_share("civil_pensions", 0.15)
	var k: Dictionary = s["k"]
	k["pen"] = (pens_total - civil) / maxf(0.001, raw["pen"])
	var fixed_pens := civil
	# Soziales: Komponenten in echten Euro; ist ein Teil teurer als sein Startanteil, wird er herunterskaliert
	var targets := {
		"ub": soc_total * _base_share("unemployment", 0.35),
		"basic": soc_total * _base_share("basic_support", 0.3),
		"fam": soc_total * _base_share("family", 0.25),
	}
	var fixed_soc := soc_total * _base_share("housing_benefit", 0.1)
	for key in targets:
		var r := float(raw[key])
		var t := float(targets[key])
		if r > t:
			k[key] = t / maxf(0.001, r)
		else:
			fixed_soc += t - r
	s["fixed"] = {"pensions": fixed_pens / y0 * 100.0, "social": fixed_soc / y0 * 100.0}
	s["k"] = k
	_apply(c, y0)
	# Startanteile der Unterposten an die geeichte Aufteilung anpassen
	var bp: Dictionary = c.calib.get("base_programs", {})
	for m in ["social", "pensions"]:
		if c.programs.has(m):
			bp[m] = (c.programs[m] as Dictionary).duplicate()
	c.calib["base_programs"] = bp
	c.soc_mods = {}


func _base_share(prog_id: String, fallback: float) -> float:
	if defs.program_index.has(prog_id):
		return float(defs.program_index[prog_id]["share"])
	return fallback


# ---------------------------------------------------------------------------
# Monatlicher Schritt (wird von EconomySystem vor der Haushaltsrechnung aufgerufen)
# ---------------------------------------------------------------------------

func monthly(c: CountryState, ypot_n: float, month: int) -> void:
	if c.social.is_empty():
		init_country(c)
	var s := c.social
	var law: Dictionary = s["law"]
	# Neues Rentenalter wird schrittweise eingeführt
	var age: float = s["age_eff"]
	var target := float(law["retirement_age"])
	var step := PHASE_IN_PER_YEAR / 12.0
	s["age_eff"] = minf(target, age + step) if target > age else maxf(target, age - step)
	# Alterung der Gesellschaft
	s["old_share"] = float(s["old_share"]) + float(defs.social.get("aging_pp_per_year", 0.15)) / 12.0
	# Feste Euro-Beträge werden jeden Januar an die Inflation angepasst
	if month == 1:
		var f := 1.0 + maxf(0.0, c.inflation) / 100.0
		law["basic_rate"] = float(law["basic_rate"]) * f
		law["child_benefit"] = float(law["child_benefit"]) * f
	_index_pensions(c)
	_apply(c, ypot_n)
	c.soc_mods = effects(c)


## Rentenanpassung: Gesetzlich an die Löhne gebunden (Startwert) oder, per Gesetz, ganz oder teilweise an die
## Preise. Bei Preisindexierung fällt das Rentenniveau langsam, wenn die Reallöhne steigen (und umgekehrt).
func _index_pensions(c: CountryState) -> void:
	var s := c.social
	var wage := avg_wage(c)
	var prev := float(s.get("wage_prev", wage))
	s["wage_prev"] = wage
	if prev <= 0.0:
		return
	var w := clampf(1.0 + c.mod("pension_index"), 0.0, 1.0)
	if w >= 0.999:
		return
	var wg := wage / prev - 1.0
	var pg := pow(1.0 + maxf(-50.0, c.inflation) / 100.0, 1.0 / 12.0) - 1.0
	s["pen_index"] = clampf(float(s.get("pen_index", 1.0)) * (1.0 + w * wg + (1.0 - w) * pg) / (1.0 + wg), 0.5, 1.5)


## Tatsächliches Rentenniveau in % (gesetzliches Niveau × Wirkung der Rentenanpassung)
static func effective_pension_level(c: CountryState) -> float:
	return float(c.social["law"]["pension_level"]) * float(c.social.get("pen_index", 1.0))


## Rechnet Empfänger und Kosten aus und schreibt sie in Haushalt und Unterposten.
func _apply(c: CountryState, ypot_n: float) -> void:
	var s := c.social
	var raw := _raw_costs(c)
	var k: Dictionary = s["k"]
	var fixed: Dictionary = s["fixed"]
	var pen := float(raw["pen"]) * float(k["pen"])
	var ub := float(raw["ub"]) * float(k["ub"])
	var basic := float(raw["basic"]) * float(k["basic"])
	var fam := float(raw["fam"]) * float(k["fam"])
	var civil := float(fixed["pensions"]) / 100.0 * ypot_n
	var other := float(fixed["social"]) / 100.0 * ypot_n
	var pens_total := pen + civil
	var soc_total := ub + basic + fam + other
	var pens_pct := pens_total / ypot_n * 100.0
	var soc_pct := soc_total / ypot_n * 100.0
	c.budget["pensions"] = pens_pct
	c.budget["social"] = soc_pct
	# Gesetzliche Leistungen fließen ohne Umsetzungsverzögerung
	c.budget_eff["pensions"] = pens_pct
	c.budget_eff["social"] = soc_pct
	c.programs["pensions"] = {"statutory": pen / pens_total, "civil_pensions": civil / pens_total}
	c.programs["social"] = {"unemployment": ub / soc_total, "basic_support": basic / soc_total,
		"family": fam / soc_total, "housing_benefit": other / soc_total}
	var st: Dictionary = raw["stats"]
	st["cost_pensions"] = pen
	st["cost_civil"] = civil
	st["cost_ub"] = ub
	st["cost_basic"] = basic
	st["cost_family"] = fam
	st["cost_other"] = other
	s["stats"] = st


## Kosten in Mrd. € pro Jahr ohne Eichfaktor, plus Empfängerzahlen.
func _raw_costs(c: CountryState) -> Dictionary:
	var s := c.social
	var law: Dictionary = s["law"]
	var pop := c.population
	var wage := avg_wage(c)
	var cohort := float(defs.social.get("cohort_share", 1.3))
	var pensioners := pop * maxf(2.0, float(s["old_share"]) + cohort * (65.0 - float(s["age_eff"]))) / 100.0
	var unemployed := pop * EconomySystem.LABOR_FORCE_SHARE * c.unemployment / 100.0
	var cov := coverage(float(law["ub_months"]))
	var ub_people := unemployed * cov
	var basic_people := basic_recipients(c)
	var children := pop * float(s["child_share"]) / 100.0
	return {
		"pen": pensioners * effective_pension_level(c) / 100.0 * wage * 12.0 / 1000.0,
		"ub": ub_people * float(law["ub_rate"]) / 100.0 * wage * 12.0 / 1000.0,
		"basic": basic_people * float(law["basic_rate"]) * 12.0 / 1000.0,
		"fam": children * float(law["child_benefit"]) * 12.0 / 1000.0,
		"stats": {"pensioners": pensioners, "unemployed": unemployed, "ub_people": ub_people,
			"basic_people": basic_people, "children": children, "avg_wage": wage},
	}


## Anteil der Arbeitslosen, die noch Arbeitslosengeld bekommen
static func coverage(months: float) -> float:
	return 1.0 - exp(-months / SPELL_MONTHS)


## Empfänger der Grundsicherung in Millionen
func basic_recipients(c: CountryState) -> float:
	var s := c.social
	var law: Dictionary = s["law"]
	var base: Dictionary = s["base"]
	var f_u := maxf(0.3, 1.0 + 0.06 * (c.unemployment - float(s["u0"])))
	var f_rate := pow(maxf(0.0, real_rel(c, "basic_rate")), 0.6)
	var f_rules := float(RULES_RECIPIENTS[clampi(int(law["basic_rules"]), 0, 3)])
	var f_ub := 1.0 + 0.25 * (coverage(float(base["ub_months"])) - coverage(float(law["ub_months"])))
	return c.population * float(s["basic_share"]) / 100.0 * f_u * f_rate * f_rules * f_ub


## Durchschnittslohn brutto €/Monat (wächst mit den Löhnen je Beschäftigtem)
func avg_wage(c: CountryState) -> float:
	var s := c.social
	var w0 := float(s.get("wage_per_worker0", 0.0))
	if w0 <= 0.0 or c.wages <= 0.0:
		return float(s["avg_wage0"])
	return float(s["avg_wage0"]) * (c.wages / maxf(0.01, _employed(c))) / w0


func _employed(c: CountryState) -> float:
	return c.population * EconomySystem.LABOR_FORCE_SHARE * (1.0 - c.unemployment / 100.0)


## Euro-Betrag im Verhältnis zum Start, bereinigt um die Inflation (1 = gleiche Kaufkraft wie 2025)
static func real_rel(c: CountryState, key: String) -> float:
	var s := c.social
	var b := float(s["base"][key])
	if b <= 0.0:
		return 1.0 + float(s["law"][key]) / 100.0
	return float(s["law"][key]) / b / maxf(0.01, c.price_level / float(s.get("price0", 1.0)))


# ---------------------------------------------------------------------------
# Wirkungen auf Arbeitsmarkt, Bevölkerung und Gruppen (immer relativ zum Start)
# ---------------------------------------------------------------------------

func effects(c: CountryState) -> Dictionary:
	var s := c.social
	var law: Dictionary = s["law"]
	var base: Dictionary = s["base"]
	var d_age := float(s["age_eff"]) - float(base["retirement_age"])
	var d_age_law := float(law["retirement_age"]) - float(base["retirement_age"])
	var d_level := effective_pension_level(c) - float(base["pension_level"])
	var basic_rel := real_rel(c, "basic_rate")
	var child_rel := real_rel(c, "child_benefit")
	var d_ub := float(law["ub_rate"]) - float(base["ub_rate"])
	var d_months := float(law["ub_months"]) - float(base["ub_months"])
	var rules := clampi(int(law["basic_rules"]), 0, 3)
	var rules0 := clampi(int(base["basic_rules"]), 0, 3)

	var fx := {"groups": {}, "issues": {}}
	# Wie viel ein höheres Rentenalter bringt, hängt von Gesundheit und Arbeitsmarkt ab
	fx["labor"] = d_age * LABOR_PER_YEAR * PoliticsSystem.condition(c, "health", d_age) - 0.02 * maxf(0.0, d_level)
	fx["nat_unemp"] = clampf(0.035 * d_ub + 0.04 * d_months + clampf(1.6 * (basic_rel - 1.0), -1.2, 4.0) \
		+ float(RULES_UNEMP[rules]) - float(RULES_UNEMP[rules0]), -2.0, 6.0)
	fx["pop_growth"] = clampf(0.05 * (child_rel - 1.0), -0.05, 0.15)

	var g: Dictionary = fx["groups"]
	_add(g, "workers", -4.0 * d_age_law + 3.0 * clampf(child_rel - 1.0, -1.0, 1.5) - 4.0 * maxf(0.0, basic_rel - 1.3))
	_add(g, "pensioners", -2.5 * d_age_law)
	_add(g, "entrepreneurs", 1.5 * d_age_law + float(RULES_BUSINESS_PTS[rules]) - float(RULES_BUSINESS_PTS[rules0]))
	_add(g, "wealthy", 1.0 * d_age_law + float(RULES_BUSINESS_PTS[rules]) - float(RULES_BUSINESS_PTS[rules0]))
	_add(g, "unemployed", 0.3 * d_ub + 0.4 * d_months + clampf(15.0 * (basic_rel - 1.0), -20.0, 15.0)
		+ float(RULES_UNEMPLOYED_PTS[rules]) - float(RULES_UNEMPLOYED_PTS[rules0]))
	_add(g, "low_income", clampf(10.0 * (basic_rel - 1.0), -15.0, 10.0) + clampf(5.0 * (child_rel - 1.0), -6.0, 6.0)
		+ float(RULES_LOW_INCOME_PTS[rules]) - float(RULES_LOW_INCOME_PTS[rules0]))
	_add(g, "farmers", clampf(2.0 * (child_rel - 1.0), -2.0, 3.0))
	for gid in g:
		g[gid] = clampf(float(g[gid]), -25.0, 25.0)

	# Themen: Renten (Niveau und Alter) und Soziales (Großzügigkeit des Sozialstaats)
	var iss: Dictionary = fx["issues"]
	iss["pensions"] = clampf(d_level / 15.0 - 0.3 * d_age_law, -1.0, 1.0)
	iss["social"] = clampf(1.2 * (basic_rel - 1.0) + 0.01 * d_ub + 0.01 * d_months + 0.4 * (child_rel - 1.0)
		- 0.15 * (rules - rules0), -1.0, 1.0)
	return fx


static func _add(d: Dictionary, key: String, v: float) -> void:
	if absf(v) > 0.01:
		d[key] = float(d.get(key, 0.0)) + v


# ---------------------------------------------------------------------------
# Hilfen für Befehle, Koalition und Oberfläche
# ---------------------------------------------------------------------------

## Jährliche Mehrkosten (Mrd. €, heute) wenn ein Hebel auf value gesetzt wird. Negativ = Einsparung.
## Beim Rentenalter: Wirkung nach vollständiger Einführung.
func cost_delta(c: CountryState, key: String, value: float) -> float:
	var s := c.social
	var law: Dictionary = s["law"]
	var old := float(law[key])
	var old_age := float(s["age_eff"])
	if key == "retirement_age":
		s["age_eff"] = old
	var before := _total_cost(c)
	law[key] = value
	if key == "retirement_age":
		s["age_eff"] = value
	var after := _total_cost(c)
	law[key] = old
	s["age_eff"] = old_age
	return after - before


func _total_cost(c: CountryState) -> float:
	var raw := _raw_costs(c)
	var k: Dictionary = c.social["k"]
	return float(raw["pen"]) * float(k["pen"]) + float(raw["ub"]) * float(k["ub"]) \
		+ float(raw["basic"]) * float(k["basic"]) + float(raw["fam"]) * float(k["fam"])


## Position eines Hebelwerts auf der Wirtschaftsachse (für Koalitionsprüfung):
## positiv = marktliberal (sparsamer Sozialstaat), negativ = links (großzügig).
func econ_position(c: CountryState, key: String, value: float) -> float:
	var s := c.social
	var base := float(s["base"][key])
	match key:
		"retirement_age":
			return (value - base) * 0.3
		"basic_rules":
			return (value - base) * 0.35
		"pension_level":
			return -(value - base) / maxf(1.0, base) * 2.0
		"ub_rate":
			return -(value - base) / maxf(10.0, base) * 1.5
		"ub_months":
			return -(value - base) / maxf(6.0, base) * 1.2
		"basic_rate", "child_benefit":
			return -(value / maxf(1.0, base) - 1.0) * 1.6
	return 0.0


## Erlaubter Bereich für einen Beschluss: [min, max]
func lever_range(c: CountryState, key: String) -> Vector2:
	var lv: Dictionary = defs.social_lever_index[key]
	var cur := float(c.social["law"][key])
	var step := float(lv["step"])
	if bool(lv.get("relative", false)):
		step = maxf(cur * step, 25.0)
	return Vector2(maxf(float(lv["min"]), cur - step), minf(float(lv["max"]), cur + step))


## Lesbarer Wert eines Hebels
func format_value(key: String, value: float) -> String:
	var lv: Dictionary = defs.social_lever_index[key]
	if lv.has("options"):
		return String(lv["options"][clampi(roundi(value), 0, (lv["options"] as Array).size() - 1)])
	var txt := Fmt.number(value, int(lv.get("decimals", 0)))
	match key:
		"retirement_age":
			return txt + " Jahre"
		"pension_level", "ub_rate":
			return txt + " %"
		"ub_months":
			return txt + " Monate"
		_:
			return txt + " €"
