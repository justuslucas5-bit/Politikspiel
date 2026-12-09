class_name PopulationSystem
extends RefCounted
## Bevölkerungsgruppen, ihre Einkommen und ihre Zufriedenheit, monatlich.
##
## Jede Gruppe bewertet Themen (Preise, Jobs, Steuern, Renten ...) mit eigenen Gewichten.
## Die Zufriedenheit folgt langsam dem Zielwert. Die Zustimmung zur Regierung ist der
## nach Gruppengröße gewichtete Durchschnitt. Sie wird nie direkt gesetzt.

const ADULT_LABOR_SHARE := 0.55   ## Erwerbspersonen je Erwachsenem (für Arbeitslosen-Anteil)

var defs: Definitions


func _init(p_defs: Definitions) -> void:
	defs = p_defs


func initialize(state: GameState) -> void:
	for id in state.country_ids:
		var c := state.country(id)
		c.calib["income_start"] = _income_sources(c)
		c.calib["approval_offset"] = 0.0
		_update_shares(c)
		var issues := _issue_scores(c)
		for gid in c.groups:
			var g: Dictionary = c.groups[gid]
			g["income_index"] = 1.0
			g["satisfaction"] = _target_satisfaction(c, gid, issues, 1.0)["value"]
		var raw := _approval(c)
		var start := float(defs.countries[id]["start_approval"])
		c.calib["approval_offset"] = start - raw
		for gid in c.groups:
			c.groups[gid]["satisfaction"] = clampf(c.groups[gid]["satisfaction"] + start - raw, 0.0, 100.0)
		c.approval = _approval(c)
		c.gini = _gini(c)
		c.push_history("approval", c.approval)


func monthly(state: GameState) -> void:
	for id in state.country_ids:
		_step_country(state, state.country(id))


func _step_country(state: GameState, c: CountryState) -> void:
	_update_shares(c)
	var issues := _issue_scores(c)
	var sources := _income_sources(c)
	var start: Dictionary = c.calib["income_start"]
	for gid in c.groups:
		var g: Dictionary = c.groups[gid]
		var def: Dictionary = defs.group_index[gid]
		var idx := 0.0
		for src in (def["income_source"] as Dictionary):
			idx += float(def["income_source"][src]) * float(sources[src]) / maxf(0.0001, float(start[src]))
		g["income_index"] = idx
		var t := _target_satisfaction(c, gid, issues, idx)
		g["satisfaction"] = g["satisfaction"] + (t["value"] - g["satisfaction"]) * 0.15
		c.explain["group_" + gid] = t["parts"]
	var old := c.approval
	c.approval = _approval(c)
	c.gini = _gini(c)
	c.push_history("approval", c.approval)
	var ex := []
	for gid in c.groups:
		var g: Dictionary = c.groups[gid]
		ex.append([defs.group_index[gid]["name"], g["share"] / 100.0 * g["satisfaction"]])
	c.explain["approval"] = ex
	if state.is_player(c.id):
		if old >= 25.0 and c.approval < 25.0:
			state.add_event(c.id, "Die Zustimmung zur Regierung fällt unter 25 %.", 2)
		elif old < 50.0 and c.approval >= 50.0:
			state.add_event(c.id, "Die Mehrheit unterstützt jetzt die Regierung.", 0)


## Gruppengrößen: Arbeitslose folgen der Arbeitslosenquote, der Rest anteilig.
func _update_shares(c: CountryState) -> void:
	var base: Dictionary = defs.countries[c.id]["population_groups_pct"]
	var unemployed := c.unemployment * ADULT_LABOR_SHARE
	var total_base := 0.0
	for gid in base:
		total_base += float(base[gid])
	for def in defs.groups:
		var gid: String = def["id"]
		if not c.groups.has(gid):
			c.groups[gid] = {"share": 0.0, "satisfaction": 50.0, "income_index": 1.0}
		if gid == "unemployed":
			c.groups[gid]["share"] = unemployed
		else:
			c.groups[gid]["share"] = float(base.get(gid, 0.0)) / total_base * (100.0 - unemployed)


## Reale Einkommensquellen pro Kopf (für die Entwicklung der Gruppeneinkommen).
func _income_sources(c: CountryState) -> Dictionary:
	var p := c.price_level * c.population
	var net_wages: float = c.wages - c.revenue.get("income", 0.0) - c.revenue.get("social", 0.0)
	var net_profits: float = c.profits - c.revenue.get("corporate", 0.0)
	var public_wages: float = c.spending.get("administration", 0.0) + c.spending.get("education", 0.0) \
		+ c.spending.get("police", 0.0)
	return {
		"wages": net_wages / p,
		"profits": net_profits / p,
		"pensions": c.spending.get("pensions", 0.0) / p * _pension_dilution(c),
		"social": c.spending.get("social", 0.0) / p,
		"public_wages": public_wages / p,
	}


## Renten je Rentner statt je Einwohner: Mehr Rentner bedeuten nicht höhere Renten
func _pension_dilution(c: CountryState) -> float:
	var st: Dictionary = c.social.get("stats", {})
	if not st.has("pensioners") or float(st["pensioners"]) <= 0.0:
		return 1.0
	return c.population / float(st["pensioners"])


## Bewertung der Themen von -1 (sehr schlecht) bis +1 (sehr gut).
func _issue_scores(c: CountryState) -> Dictionary:
	var bt: Dictionary = c.calib["base_taxes"]
	var law_issues: Dictionary = c.mods.get("issues", {})
	var scores := {
		"prices": clampf(-(c.inflation - 2.0) / 6.0, -1.0, 0.3),
		"jobs": clampf(-(c.unemployment - 5.0) / 8.0, -1.0, 0.4),
		"income_tax": clampf(-(c.taxes["income"] * float(c.calib.get("creep", 1.0)) - bt["income"]) * 5.0 - (c.taxes["social"] - bt["social"]) * 4.0
			+ (float(c.allowances.get("income", 0.0)) - float(c.calib.get("base_allowances", {}).get("income", 0.0))) / 10000.0, -1.0, 1.0),
		"corporate_tax": clampf(-(c.taxes["corporate"] - bt["corporate"]) * 4.0
			- (float(c.taxes.get("capital_gains", 0.0)) - float(bt.get("capital_gains", 0.0))) * 1.5
			- (float(c.taxes.get("trade", 0.0)) - float(bt.get("trade", 0.0))) * 3.0
			- (float(c.taxes.get("wealth", 0.0)) - float(bt.get("wealth", 0.0))) * 40.0
			- (float(c.taxes.get("inheritance", 0.0)) - float(bt.get("inheritance", 0.0))) * 2.0, -1.0, 1.0),
		"vat": clampf(-(c.taxes["vat"] - bt["vat"]) * 6.0
			- (float(c.taxes.get("energy", 0.0)) - float(bt.get("energy", 0.0))) * 2.0
			- (float(c.taxes.get("excise", 0.0)) - float(bt.get("excise", 0.0))) * 0.8
			- (float(c.taxes.get("property", 0.0)) - float(bt.get("property", 0.0))) * 30.0, -1.0, 1.0),
		"pensions": 0.0 if not c.social.is_empty() else clampf((c.stocks["pensions"] - 1.0) * 3.0, -1.0, 1.0),
		"social": 0.0 if not c.social.is_empty() else clampf((c.stocks["social"] - 1.0) * 3.0, -1.0, 1.0),
		"health": clampf((0.7 * float(c.stocks["health"]) + 0.3 * float(c.stocks.get("care", 1.0)) - 1.0) * 3.0, -1.0, 1.0),
		"education": clampf((c.stocks["education"] - 1.0) * 3.0, -1.0, 1.0),
		"security": clampf((c.stocks["police"] - 1.0) * 3.0, -1.0, 1.0),
		"debt": clampf(-(c.debt_ratio() - 0.9), -1.0, 0.5),
		"growth": clampf(c.growth / 3.0, -1.0, 1.0),
		"environment": 0.0,
	}
	# Unterposten der Ressorts (z. B. Krankenhäuser, Polizei, Erneuerbare) verschieben einzelne Themen
	var prog_issues: Dictionary = c.prog_mods.get("issues", {})
	for issue in prog_issues:
		if scores.has(issue):
			scores[issue] = clampf(float(scores[issue]) + float(prog_issues[issue]), -1.0, 1.0)
	# Bauprojekte (Kliniken, Schulen, Windparks ...) verschieben einzelne Themen
	var proj_issues: Dictionary = c.projects.get("mods", {}).get("issues", {})
	for issue in proj_issues:
		if scores.has(issue):
			scores[issue] = clampf(float(scores[issue]) + float(proj_issues[issue]), -1.0, 1.0)
	# Sozialgesetze (Rentenniveau, Rentenalter, Regelsatz ...) bestimmen die Themen Renten und Soziales
	var soc_issues: Dictionary = c.soc_mods.get("issues", {})
	for issue in soc_issues:
		if scores.has(issue):
			scores[issue] = clampf(float(scores[issue]) + float(soc_issues[issue]), -1.0, 1.0)
	# Zwangskürzungen ohne Zugang zu den Finanzmärkten treffen Renten und Soziales sofort
	var cut := float(c.finance.get("cut", 0.0))
	if cut > 0.0:
		for issue in ["pensions", "social", "health", "education", "security"]:
			scores[issue] = clampf(float(scores[issue]) - 3.0 * cut, -1.0, 1.0)
	# Gesetze und Minister verschieben einzelne Themen (z. B. Sicherheit, Gesundheit)
	for issue in law_issues:
		if scores.has(issue):
			scores[issue] = clampf(float(scores[issue]) + float(law_issues[issue]), -1.0, 1.0)
	return scores


func _target_satisfaction(c: CountryState, gid: String, issues: Dictionary, income_idx: float) -> Dictionary:
	var def: Dictionary = defs.group_index[gid]
	var value := 50.0 + float(c.calib.get("approval_offset", 0.0))
	var parts := []
	for issue in (def["issues"] as Dictionary):
		var score: float
		if issue == "income":
			score = clampf((income_idx - 1.0) * 5.0, -1.0, 1.0)
		else:
			score = issues[issue]
		var points := float(def["issues"][issue]) * score * 50.0
		value += points
		parts.append([defs.issues[issue], points])
	# Einkommen wirkt bei allen Gruppen mit, zusätzlich zu den Themen
	if not (def["issues"] as Dictionary).has("income"):
		var points := clampf((income_idx - 1.0) * 5.0, -1.0, 1.0) * 10.0
		value += points
		parts.append([defs.issues["income"], points])
	# Gesetze wirken direkt auf einzelne Gruppen
	var law_points := float(c.mods.get("groups", {}).get(gid, 0.0)) + c.mod("approval")
	if absf(law_points) > 0.05:
		value += law_points
		parts.append(["Gesetze und Reformen", law_points])
	var prog_points := float(c.prog_mods.get("groups", {}).get(gid, 0.0))
	if absf(prog_points) > 0.05:
		value += prog_points
		parts.append(["Ausgabenprogramme des Staates", prog_points])
	var proj_points := float(c.projects.get("mods", {}).get("groups", {}).get(gid, 0.0))
	if absf(proj_points) > 0.05:
		value += proj_points
		parts.append(["Bauprojekte", proj_points])
	var soc_points := float(c.soc_mods.get("groups", {}).get(gid, 0.0))
	if absf(soc_points) > 0.05:
		value += soc_points
		parts.append(["Sozialgesetze (Rente, Grundsicherung, Kindergeld)", soc_points])
	parts.sort_custom(func(a, b): return absf(a[1]) > absf(b[1]))
	return {"value": clampf(value, 0.0, 100.0), "parts": parts}


func _approval(c: CountryState) -> float:
	var total := 0.0
	var weight := 0.0
	for gid in c.groups:
		var g: Dictionary = c.groups[gid]
		total += g["share"] * g["satisfaction"]
		weight += g["share"]
	return total / weight if weight > 0.0 else 50.0


## Ungleichheit zwischen den Gruppen (Gini-Koeffizient, 0 = gleich, 1 = maximal ungleich).
func _gini(c: CountryState) -> float:
	var rows := []
	for gid in c.groups:
		var g: Dictionary = c.groups[gid]
		var income := float(defs.group_index[gid]["income_rel"]) * float(g["income_index"])
		rows.append([income, float(g["share"])])
	rows.sort_custom(func(a, b): return a[0] < b[0])
	var total_pop := 0.0
	var total_inc := 0.0
	for r in rows:
		total_pop += r[1]
		total_inc += r[0] * r[1]
	var cum_inc := 0.0
	var area := 0.0
	for r in rows:
		var share_pop: float = r[1] / total_pop
		var inc: float = r[0] * r[1] / total_inc
		area += share_pop * (2.0 * cum_inc + inc)
		cum_inc += inc
	return 1.0 - area
