extends RefCounted
## Gesetzesvorlagen, Reformpakete, Zugeständnisse und Verbände.


func _sim() -> Simulation:
	var defs := Definitions.load_all()
	var sim := Simulation.new_game(defs, "DEU")
	sim.advance_days(70)   # nach der Bundestagswahl 2025 steht die Regierung
	var c := sim.state.country("DEU")
	c.politics["capital"] = 100.0
	return sim


## Vorlage wird im Folgemonat abgestimmt und tritt dann in Kraft
func test_bill_passes_next_month() -> String:
	var sim := _sim()
	var c := sim.state.country("DEU")
	var lg := Legislation.new(sim.defs)
	# eine Änderung suchen, die eine Mehrheit hat
	var item := {}
	for law in sim.defs.laws:
		for step in [-1, 1]:
			var nl: int = int(c.politics["laws"][law["id"]]) + int(step)
			if nl < 0 or nl >= (law["levels"] as Array).size():
				continue
			var it := {"law": law["id"], "level": nl}
			if lg.validate_items(c, [it], sim.state) == "" and lg.tally(c, [it])["passed"]:
				item = it
				break
		if not item.is_empty():
			break
	if item.is_empty():
		return "Keine mehrheitsfähige Änderung gefunden"
	var cap0 := float(c.politics["capital"])
	if not sim.issue(IntroduceBillCommand.new("DEU", [item])):
		return "Vorlage abgelehnt"
	if int(c.politics["laws"][item["law"]]) == int(item["level"]):
		return "Gesetz gilt schon vor der Abstimmung"
	if float(c.politics["capital"]) >= cap0:
		return "Einbringen kostet nichts"
	sim.advance_days(62)
	if int(c.politics["laws"][item["law"]]) != int(item["level"]):
		return "Gesetz nach Abstimmung nicht in Kraft"
	return ""


## Zurückziehen: Gesetz ändert sich nicht
func test_withdraw() -> String:
	var sim := _sim()
	var c := sim.state.country("DEU")
	var cur := int(c.politics["laws"]["holidays"])
	if not sim.issue(IntroduceBillCommand.new("DEU", [{"law": "holidays", "level": cur - 1}])):
		return "Vorlage abgelehnt"
	var bid := int((c.politics["bills"] as Array).back()["id"])
	if not sim.issue(WithdrawBillCommand.new("DEU", bid)):
		return "Zurückziehen abgelehnt"
	sim.advance_days(62)
	if int(c.politics["laws"]["holidays"]) != cur:
		return "Zurückgezogenes Gesetz trotzdem in Kraft"
	return ""


## Zugeständnis holt eine Partei ins Ja-Lager; Pakete kosten weniger je Gesetz
func test_concession_and_package() -> String:
	var sim := _sim()
	var c := sim.state.country("DEU")
	var lg := Legislation.new(sim.defs)
	var items := [{"law": "min_wage", "level": int(c.politics["laws"]["min_wage"]) + 1},
		{"law": "dismissal", "level": int(c.politics["laws"]["dismissal"]) + 1}]
	var single := lg.cost(c, [items[0]]) + lg.cost(c, [items[1]])
	if lg.cost(c, items) >= single:
		return "Paket nicht günstiger"
	var t := lg.tally(c, items)
	var target := ""
	for pid in t["by_party"]:
		if not t["by_party"][pid] and float(t["margin"][pid]) > -Legislation.CONCESSION_BONUS:
			target = pid
	if target == "":
		return ""   # alle Parteien schon dafür oder zu weit weg: nichts zu prüfen
	var t2 := lg.tally(c, items, {target: true})
	if not t2["by_party"][target]:
		return "Zugeständnis wirkt nicht"
	return ""


## Verbände: Gewerkschaften gegen weniger Kündigungsschutz, Arbeitgeber dafür
func test_interest_groups() -> String:
	var sim := _sim()
	var c := sim.state.country("DEU")
	var lg := Legislation.new(sim.defs)
	var cur := int(c.politics["laws"]["dismissal"])
	var reac := lg.reactions(lg.effect_delta(c, [{"law": "dismissal", "level": cur - 1}]))
	var by := {}
	for r in reac:
		by[r["id"]] = float(r["score"])
	print("    Kündigungsschutz lockern: Gewerkschaften %+.2f, Arbeitgeber %+.2f" % [by.get("unions", 0.0), by.get("employers", 0.0)])
	if float(by.get("unions", 0.0)) >= -0.2:
		return "Gewerkschaften nicht dagegen"
	if float(by.get("employers", 0.0)) <= 0.2:
		return "Arbeitgeber nicht dafür"
	return ""


## Steuern und Sozialleistungen als Vorlage: erst nach der Abstimmung in Kraft, mit Verbandsreaktion
func test_tax_and_social_bill() -> String:
	var sim := _sim()
	var c := sim.state.country("DEU")
	var lg := Legislation.new(sim.defs)
	var vat0 := float(c.taxes["vat"])
	var age0 := float(c.social["law"]["retirement_age"])
	var items := [{"type": "tax", "tax": "vat", "value": vat0 - 0.01},
		{"type": "social", "key": "retirement_age", "value": age0 + 1.0}]
	var err := lg.validate_items(c, items, sim.state)
	if err != "":
		return "Vorlage ungültig: " + err
	var reac := lg.reactions(lg.effect_delta(c, items))
	var by := {}
	for r in reac:
		by[r["id"]] = float(r["score"])
	print("    MwSt −1 Pp. und Rentenalter +1: Rentnerverbände %+.2f, Gewerkschaften %+.2f, Arbeitgeber %+.2f" % [
		by.get("pensioners", 0.0), by.get("unions", 0.0), by.get("employers", 0.0)])
	if float(by.get("employers", 0.0)) <= 0.0:
		return "Arbeitgeber nicht für längeres Arbeiten"
	c.politics["capital"] = 100.0
	if not sim.issue(IntroduceBillCommand.new("DEU", items, "Testreform")):
		return "Einbringen abgelehnt"
	if absf(float(c.taxes["vat"]) - vat0) > 0.0001:
		return "Steuer gilt schon vor der Abstimmung"
	var t := lg.tally(c, items, {})
	sim.advance_days(62)
	var passed := absf(float(c.taxes["vat"]) - (vat0 - 0.01)) < 0.0001
	if passed != bool(t["passed"]):
		return "Ergebnis passt nicht zur Erwartung"
	if passed and absf(float(c.social["law"]["retirement_age"]) - (age0 + 1.0)) > 0.0001:
		return "Rentenalter nicht übernommen"
	return ""


## Alle vorgefertigten Pakete ergeben zum Start gültige Vorlagen mit mindestens zwei Änderungen
func test_package_templates() -> String:
	var sim := _sim()
	var c := sim.state.country("DEU")
	var lg := Legislation.new(sim.defs)
	for pkg in sim.defs.packages:
		var res := lg.template_items(c, pkg, sim.state)
		if (res["items"] as Array).size() < 2:
			return "%s: zu wenige Änderungen (%s)" % [pkg["name"], "; ".join(res["skipped"])]
		var err := lg.validate_items(c, res["items"], sim.state)
		if err != "":
			return "%s ungültig: %s" % [pkg["name"], err]
		var t := lg.tally(c, res["items"], {})
		var d := lg.effect_delta(c, res["items"])
		print("    %-36s %d Änderungen, %d Ja / %d Nein, %d Kapital" % [pkg["name"], (res["items"] as Array).size(),
			t["yes"], t["no"], ceili(lg.cost(c, res["items"]))])
	return ""
