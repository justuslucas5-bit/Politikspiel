extends RefCounted
## Tests für Parteien, Parlament, Gesetze, Wahlen und Unruhen.


func _sim(player: String = "") -> Simulation:
	return Simulation.new_game(Definitions.load_all(), player, 4242)


func test_start_matches_data() -> String:
	var sim := _sim()
	for id in sim.state.country_ids:
		var c := sim.state.country(id)
		var src: Dictionary = sim.defs.politics[id]
		var total := 0
		for sp in src["parties"]:
			total += int(sp["seats"])
		if int(c.politics["seats_total"]) != total:
			return "%s: Sitze %d statt %d" % [id, c.politics["seats_total"], total]
		var poll_sum := 0.0
		for pid in c.politics["parties"]:
			poll_sum += float(c.politics["parties"][pid]["poll"])
		if absf(poll_sum - 100.0) > 0.01:
			return "%s: Umfragen ergeben %.2f %%" % [id, poll_sum]
		if c.politics["cabinet"].size() != 6:
			return "%s: Kabinett unvollständig" % id
		# Zum Start dürfen Gesetze die Wirtschaft nicht verschieben
		for k in PoliticsSystem.SCALAR_MODS:
			if k in ["risk", "tfp", "confidence", "nat_unemp"]:
				continue  # Minister sind relativ zum Startkabinett, also auch 0
			if absf(c.mod(k)) > 0.0001:
				return "%s: Startwirkung %s = %.4f" % [id, k, c.mod(k)]
		if absf(c.mod("risk")) > 0.0001 or absf(c.mod("tfp")) > 0.0001:
			return "%s: Minister wirken schon zum Start" % id
	return ""


func test_seat_allocation_threshold() -> String:
	var sim := _sim()
	var c := sim.state.country("DEU")
	var votes := {}
	for pid in c.politics["parties"]:
		votes[pid] = 0.0
	votes["SD"] = 30.0
	votes["CD"] = 40.0
	votes["GR"] = 26.0
	votes["LI"] = 4.0   # unter 5 %
	var seats := sim.politics.allocate_seats(c.politics, votes)
	var s := 0
	for pid in seats:
		s += int(seats[pid])
	if s != 736:
		return "Summe %d statt 736" % s
	if int(seats["LI"]) != 0:
		return "Partei unter 5 %% bekommt %d Sitze" % seats["LI"]
	if int(seats["CD"]) <= int(seats["SD"]):
		return "Stärkste Partei hat nicht die meisten Sitze"
	# Mehrheitswahl: die stärkste Partei bekommt deutlich mehr Sitze als Stimmen
	var g := sim.state.country("GBR")
	var gv := {}
	for pid in g.politics["parties"]:
		gv[pid] = 0.0
	gv["SD"] = 35.0
	gv["KON"] = 25.0
	gv["RP"] = 20.0
	gv["LIB"] = 12.0
	gv["REG"] = 4.0
	gv["GR"] = 4.0
	var gs := sim.politics.allocate_seats(g.politics, gv)
	if float(gs["SD"]) / 650.0 < 0.5:
		return "Mehrheitswahl: 35 %% ergibt nur %d von 650 Sitzen" % gs["SD"]
	return ""


func test_majority_law_passes_and_works() -> String:
	# Großbritannien: Alleinregierung mit Mehrheit
	var a := _sim("GBR")
	var b := _sim("GBR")
	var c := a.state.country("GBR")
	c.politics["capital"] = 100.0
	var t := a.politics.tally(c, "basic_income", 1)
	if not t["passed"]:
		return "Mehrheitsregierung verliert Abstimmung: %d zu %d" % [t["yes"], t["no"]]
	var cap_before := float(c.politics["capital"])
	if not a.issue(ChangeLawCommand.new("GBR", "basic_income", 1)):
		return "Gesetz abgelehnt"
	if int(c.politics["laws"]["basic_income"]) != 1:
		return "Gesetz nicht übernommen"
	if float(c.politics["capital"]) >= cap_before:
		return "Kein Kapital verbraucht"
	# Sofort noch einmal ändern ist gesperrt
	if a.issue(ChangeLawCommand.new("GBR", "basic_income", 2)):
		return "Sperrfrist wirkt nicht"
	a.advance_days(365 * 2)
	b.advance_days(365 * 2)
	var ca := a.state.country("GBR")
	var cb := b.state.country("GBR")
	if ca.spending.get("laws", 0.0) <= 0.0:
		return "Modellprojekte kosten nichts"
	var sa: float = ca.groups["unemployed"]["satisfaction"]
	var sb: float = cb.groups["unemployed"]["satisfaction"]
	if sa <= sb:
		return "Arbeitslose nicht zufriedener (%.1f / %.1f)" % [sa, sb]
	return ""


func test_retirement_age_raises_potential() -> String:
	var a := _sim("GBR")
	var b := _sim("GBR")
	var c := a.state.country("GBR")
	c.politics["capital"] = 100.0
	var from := int(c.politics["laws"]["retirement_age"])
	if not a.issue(ChangeLawCommand.new("GBR", "retirement_age", from + 1)):
		return "Rentenreform abgelehnt"
	a.advance_days(365 * 5)
	b.advance_days(365 * 5)
	var ca := a.state.country("GBR")
	var cb := b.state.country("GBR")
	if ca.potential_real <= cb.potential_real:
		return "Höheres Rentenalter erhöht das Potenzial nicht"
	if ca.groups["pensioners"]["satisfaction"] >= cb.groups["pensioners"]["satisfaction"]:
		return "Rentner sind über späteren Ruhestand nicht unzufriedener"
	print("    Rentenalter +1 Stufe nach 5 Jahren: Potenzial %+.2f %%, Defizit %.2f statt %.2f %% des BIP" % [
		(ca.potential_real / cb.potential_real - 1.0) * 100.0, ca.deficit_pct(), cb.deficit_pct()])
	return ""


func test_minority_cannot_pass_against_opposition() -> String:
	var sim := _sim("DEU")
	var c := sim.state.country("DEU")
	c.politics["capital"] = 100.0
	# Rot-Grün ohne Mehrheit: Vermögensteuer findet keine Mehrheit bei Union, Liberalen, Rechten
	var t := sim.politics.tally(c, "wealth_tax", 1)
	if t["passed"]:
		return "Minderheitsregierung bringt Vermögensteuer durch (%d zu %d)" % [t["yes"], t["no"]]
	sim.issue(ChangeLawCommand.new("DEU", "wealth_tax", 1))
	if int(c.politics["laws"]["wealth_tax"]) != 0:
		return "Gescheitertes Gesetz trotzdem in Kraft"
	if (c.politics["votes"] as Array).is_empty():
		return "Abstimmung nicht protokolliert"
	return ""


func test_decree_in_france() -> String:
	var sim := _sim("FRA")
	var c := sim.state.country("FRA")
	c.politics["capital"] = 100.0
	var before := c.approval
	if not sim.issue(ChangeLawCommand.new("FRA", "retirement_age", 2, true)):
		return "Dekret abgelehnt"
	if int(c.politics["laws"]["retirement_age"]) != 2:
		return "Dekret wirkt nicht"
	if sim.issue(ChangeLawCommand.new("GBR", "retirement_age", 2, true)):
		return "Dekret in Großbritannien erlaubt"
	sim.advance_days(31)
	if c.approval >= before:
		return "Dekret kostet keine Zustimmung"
	return ""


func test_german_election_2025() -> String:
	var sim := _sim("DEU")
	sim.advance_days(70)   # Wahl im Februar 2025
	var c := sim.state.country("DEU")
	var el: Array = c.politics["elections"]
	if el.size() != 1:
		return "Erwartet 1 Wahl, gefunden %d" % el.size()
	var total := 0
	for pid in c.politics["parties"]:
		total += int(c.politics["parties"][pid]["seats"])
	if total != 736:
		return "Sitze nach der Wahl: %d" % total
	if c.politics["head"] != "CD":
		return "Stärkste Partei nach Umfragen (Union) führt nicht die Regierung, sondern %s" % c.politics["head"]
	if "RP" in c.politics["government"]:
		return "Isolierte Partei in der Regierung"
	if PoliticsSystem.government_seats(c) * 2 <= 736:
		return "Keine Mehrheit gebildet: %s" % PoliticsSystem.coalition_text(c)
	var ne: Array = c.politics["next_election"]
	if int(ne[0]) != 2029:
		return "Nächste Wahl %d statt 2029" % ne[0]
	print("    Wahl 2025: Regierung %s (%d Sitze)" % [PoliticsSystem.coalition_text(c), PoliticsSystem.government_seats(c)])
	return ""


func test_unrest_from_unhappy_groups() -> String:
	var sim := _sim("ITA")
	var c := sim.state.country("ITA")
	for i in 6:
		for gid in c.groups:
			c.groups[gid]["satisfaction"] = 8.0
		sim.politics.monthly(sim.state)
	if float(c.politics["unrest"]) < 15.0:
		return "Unruhe nur %.1f bei sehr unzufriedenen Gruppen" % c.politics["unrest"]
	return ""


func test_politics_deterministic_and_long_run() -> String:
	var a := _sim("ESP")
	var b := _sim("ESP")
	a.advance_days(365 * 3)
	b.advance_days(365 * 3)
	for id in a.state.country_ids:
		var pa: Dictionary = a.state.country(id).politics["parties"]
		var pb: Dictionary = b.state.country(id).politics["parties"]
		for pid in pa:
			if absf(float(pa[pid]["poll"]) - float(pb[pid]["poll"])) > 0.000001:
				return "%s: Umfragen nicht reproduzierbar" % id
	a.advance_days(365 * 27)
	for id in a.state.country_ids:
		var c := a.state.country(id)
		var p := c.politics
		if (p["government"] as Array).is_empty() or not p["parties"].has(p["head"]):
			return "%s: keine Regierung" % id
		if (p["elections"] as Array).size() < 4:
			return "%s: nur %d Wahlen in 30 Jahren" % [id, (p["elections"] as Array).size()]
		var changed := 0
		for law in p["laws"]:
			if p["laws"][law] != p["law_start"][law]:
				changed += 1
		print("    %s  Regierung: %-45s  Kapital %3.0f  Unruhe %4.1f  geänderte Gesetze %2d  Zustimmung %4.1f  Wachstum %4.1f" % [
			id, PoliticsSystem.coalition_text(c).left(45), p["capital"], p["unrest"], changed, c.approval, c.growth])
	return ""
