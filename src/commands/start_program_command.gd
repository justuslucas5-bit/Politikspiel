class_name StartProgramCommand
extends Command
## Regierungsprogramm zum Spielbeginn: legt die Ausrichtung der neuen Regierung fest (sozial bis
## wirtschaftsliberal). Die Maßnahmen gelten als Teil des Koalitionsvertrags: ohne Abstimmung und ohne
## politisches Kapital, aber Parteien, die weit von der Ausrichtung entfernt sind, starten unzufriedener.
## Alle Maßnahmen laufen über die normalen Wirkungswege (Gesetze, Steuern, Sozialgesetze, Haushalt).

var program_id: String


func _init(p_country: String, p_program: String) -> void:
	country_id = p_country
	program_id = p_program


static func find(defs: Definitions, id: String) -> Dictionary:
	for pr in defs.start_programs:
		if pr["id"] == id:
			return pr
	return {}


func validate(state: GameState, defs: Definitions) -> String:
	var c := state.country(country_id)
	if c == null or c.politics.is_empty():
		return "Unbekanntes Land"
	if find(defs, program_id).is_empty():
		return "Unbekanntes Programm"
	if not (state.date.year == 2025 and state.date.month == 1) or not FormGovernmentCommand.can_form(state, c):
		return "Das Regierungsprogramm wird nur zu Spielbeginn festgelegt."
	if c.politics.has("start_program"):
		return "Das Regierungsprogramm steht bereits fest."
	return ""


func execute(state: GameState, defs: Definitions) -> void:
	var c := state.country(country_id)
	var pr := find(defs, program_id)
	c.politics["start_program"] = program_id
	var ps := PoliticsSystem.new(defs)
	# Koalitionsvertrag: keine Einzelabstimmungen, kein politisches Kapital
	var capital := float(c.politics.get("capital", 0.0))
	var skip: bool = state.world.get("skip_votes", false)
	state.world["skip_votes"] = true
	for law_id in pr.get("laws", {}):
		var law: Dictionary = defs.law_index[law_id]
		var cur := int(c.politics["laws"][law_id])
		var lv := clampi(cur + int(pr["laws"][law_id]), 0, (law["levels"] as Array).size() - 1)
		if lv != cur:
			ps.apply_law(state, c, law_id, lv)
	for t in pr.get("taxes", {}):
		var rate := clampf(float(c.taxes.get(t, 0.0)) + float(pr["taxes"][t]), 0.0, 0.9)
		SetTaxCommand.new(c.id, t, rate).execute(state, defs)
	for t in pr.get("taxes_min", {}):
		if float(c.taxes.get(t, 0.0)) < float(pr["taxes_min"][t]):
			SetTaxCommand.new(c.id, t, float(pr["taxes_min"][t])).execute(state, defs)
	for key in pr.get("social", {}):
		var lever: Dictionary = defs.social_lever_index[key]
		var v := float(c.social["law"][key]) + float(pr["social"][key])
		if lever.has("min") and lever.has("max"):
			v = clampf(v, float(lever["min"]), float(lever["max"]))
		SetSocialCommand.new(c.id, key, v).execute(state, defs)
	for item in pr.get("budget", {}):
		if c.budget.has(item):
			SetBudgetCommand.new(c.id, item, maxf(0.0, float(c.budget[item]) + float(pr["budget"][item]))).execute(state, defs)
	state.world["skip_votes"] = skip
	c.politics["capital"] = capital
	if program_id != "keep":
		state.add_event(c.id, "Regierungsprogramm beschlossen: %s." % pr["name"], 1)


## Abstand der Parteien zum Programm drückt das Koalitionsklima zu Beginn (wird bei der Regierungsbildung angewandt)
static func mood_penalty(defs: Definitions, c: CountryState, pid: String) -> float:
	var pr := find(defs, String(c.politics.get("start_program", "keep")))
	if pr.is_empty() or pr["id"] == "keep":
		return 0.0
	var dist := absf(float(pr["pos"]) - float(c.politics["parties"][pid]["econ"]))
	return 25.0 * maxf(0.0, dist - 0.3)


func describe(_defs: Definitions) -> String:
	return "%s: Regierungsprogramm %s" % [country_id, program_id]
