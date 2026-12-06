extends RefCounted
## Gesetze mit vollem Wechselspiel und harte Folgen falscher Politik.


func _pair() -> Array:
	var defs := Definitions.load_all()
	var a := Simulation.new_game(defs, "DEU")
	var b := Simulation.new_game(defs, "DEU")
	for s in [a, b]:
		s.state.world["skip_votes"] = true
		s.advance_days(31)
	return [a, b]


## Mindestlohn hoch: Geringverdiener gewinnen Kaufkraft, Unternehmen tragen Kosten
func test_min_wage_tradeoff() -> String:
	var p := _pair()
	var a: Simulation = p[0]
	var b: Simulation = p[1]
	ChangeLawCommand.new("DEU", "min_wage", 5, true).execute(a.state, a.defs)
	a.advance_days(730)
	b.advance_days(730)
	var ca := a.state.country("DEU")
	var cb := b.state.country("DEU")
	var poor := float(ca.indicators["households"][0]["income_month"]) / float(cb.indicators["households"][0]["income_month"]) - 1.0
	print("    Mindestlohn hoch nach 2 Jahren: Geringverdiener %+.1f %%, Konsum %+.2f %%, Gewinne %+.1f %%, Investitionen %+.1f %%, Arbeitslosigkeit %+.2f" % [
		poor * 100, (ca.consumption / cb.consumption - 1) * 100, (ca.profits / cb.profits - 1) * 100,
		(ca.investment / cb.investment - 1) * 100, ca.unemployment - cb.unemployment])
	if poor < 0.02:
		return "Geringverdiener haben kaum mehr Geld"
	if ca.consumption <= cb.consumption:
		return "Mehr Kaufkraft erhöht den Konsum nicht"
	if ca.profits >= cb.profits:
		return "Unternehmen tragen keine Kosten"
	if ca.investment >= cb.investment:
		return "Investitionen reagieren nicht auf geringere Gewinne"
	if ca.unemployment <= cb.unemployment:
		return "Keine Wirkung auf Einstiegsjobs"
	return ""


## Mietendeckel senkt die Mieten, aber auch den Wohnungsbau
func test_rent_cap() -> String:
	var p := _pair()
	var a: Simulation = p[0]
	var b: Simulation = p[1]
	ChangeLawCommand.new("DEU", "housing", 3, true).execute(a.state, a.defs)
	a.advance_days(730)
	b.advance_days(730)
	var ca := a.state.country("DEU")
	var cb := b.state.country("DEU")
	if float(ca.prices["housing"]) >= float(cb.prices["housing"]):
		return "Mieten sinken nicht"
	if float(ca.sectors["construction"]["va"]) >= float(cb.sectors["construction"]["va"]):
		return "Bau leidet nicht"
	return ""


## Frührente abschaffen: mehr Arbeitskräfte und weniger Defizit, aber Unmut
func test_early_retirement() -> String:
	var p := _pair()
	var a: Simulation = p[0]
	var b: Simulation = p[1]
	ChangeLawCommand.new("DEU", "early_retirement", 0, true).execute(a.state, a.defs)
	a.advance_days(730)
	b.advance_days(730)
	var ca := a.state.country("DEU")
	var cb := b.state.country("DEU")
	if ca.gdp_real <= cb.gdp_real:
		return "Mehr Arbeitskräfte erhöhen das BIP nicht"
	if ca.deficit_pct() >= cb.deficit_pct():
		return "Rentenkasse spart nichts"
	if float(ca.politics["unrest"]) <= float(cb.politics["unrest"]):
		return "Kein Unmut bei Arbeitnehmern"
	return ""


## Industriestrompreis wirkt auf die Exporte der Branchen
func test_sector_law() -> String:
	var p := _pair()
	var a: Simulation = p[0]
	var b: Simulation = p[1]
	ChangeLawCommand.new("DEU", "industry_power", 1, true).execute(a.state, a.defs)
	a.advance_days(365)
	b.advance_days(365)
	var ca := a.state.country("DEU")
	var cb := b.state.country("DEU")
	if SectorSystem.sector_mod(ca, "steel") <= 0.02:
		return "Branchenwirkung kommt nicht an"
	if ca.exports <= cb.exports:
		return "Exporte steigen nicht"
	if ca.deficit_pct() <= cb.deficit_pct():
		return "Subvention kostet nichts"
	return ""


## Massive Steuererhöhungen: Abwanderung und Kapitalflucht
func test_harsh_consequences() -> String:
	var p := _pair()
	var a: Simulation = p[0]
	var b: Simulation = p[1]
	var ca := a.state.country("DEU")
	var cb := b.state.country("DEU")
	SetTaxCommand.new("DEU", "income", float(ca.taxes["income"]) + 0.12).execute(a.state, a.defs)
	SetTaxCommand.new("DEU", "corporate", float(ca.taxes["corporate"]) + 0.12).execute(a.state, a.defs)
	a.advance_days(730)
	b.advance_days(730)
	print("    Steuern +12 Pp.: Abwanderung %.2f, Kapitalflucht %.2f, Bevölkerung %+.2f %%, Investitionen %+.1f %%" % [
		float(ca.politics["emigration"]), float(ca.politics["capital_flight"]), (ca.population / cb.population - 1) * 100,
		(ca.investment / cb.investment - 1) * 100])
	if float(ca.politics["emigration"]) < 0.2:
		return "Keine Abwanderung"
	if float(ca.politics["capital_flight"]) < 0.2:
		return "Keine Kapitalflucht"
	if ca.population >= cb.population:
		return "Bevölkerung schrumpft nicht"
	if float(cb.politics.get("emigration", 0.0)) > 0.05:
		return "Abwanderung ohne Grund"
	return ""


## Jedes Gesetz gehört zu einem Ressort, Startstufen liegen im gültigen Bereich
func test_law_data_consistent() -> String:
	var defs := Definitions.load_all()
	for law in defs.laws:
		if not PoliticsSystem.MINISTRIES.has(law.get("ministry", "")):
			return "Gesetz ohne Ressort: " + String(law["id"])
	var sim := Simulation.new_game(defs, "DEU")
	for c in sim.state.countries.values():
		for law in defs.laws:
			var lvl := int(c.politics["laws"][law["id"]])
			if lvl < 0 or lvl >= (law["levels"] as Array).size():
				return "%s: Startstufe von %s außerhalb" % [c.id, law["id"]]
	return ""
