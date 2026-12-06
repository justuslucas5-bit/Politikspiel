extends RefCounted
## Schritt 4: Wahlverfahren, freie Startkonfiguration, Koalitionsklima statt Blockade,
## Abstimmungen über große Reformen, Ressortverteilung.


func _sim(id: String = "DEU") -> Simulation:
	return Simulation.new_game(Definitions.load_all(), id)


## Sainte-Laguë mit 5-%-Hürde ergibt die echte Sitzverteilung der Bundestagswahl 2025
func test_seats_bundestag_2025() -> String:
	var sim := _sim()
	var c := sim.state.country("DEU")
	var p := c.politics
	p["seats_total"] = 630
	# Zweitstimmen 2025 (vorläufiges amtliches Endergebnis), Parteien wie im Spiel
	var real := {"CD": 28.5, "RP": 20.8, "SD": 16.4, "GR": 11.6, "LI": 8.8, "LK": 4.97, "LIB": 4.3, "REG": 0.15}
	var votes := {}
	for pid in p["parties"]:
		votes[pid] = float(real.get(pid, 0.0))
	var seats := sim.politics.allocate_seats(p, votes)
	var expected := {"CD": 208, "RP": 152, "SD": 120, "GR": 85, "LI": 64, "REG": 1, "LIB": 0, "LK": 0}
	for pid in expected:
		if absi(int(seats.get(pid, 0)) - int(expected[pid])) > 1:
			return "%s: %d Sitze statt %d (%s)" % [pid, seats.get(pid, 0), expected[pid], str(seats)]
	print("    Bundestag 2025 nach Sainte-Laguë: %s" % str(seats))
	return ""


## Freie Startkonfiguration: Wahlergebnis und Wahlbeteiligung einstellen, Sitze werden berechnet
func test_free_start_configuration() -> String:
	var sim := _sim()
	var c := sim.state.country("DEU")
	var p := c.politics
	var votes := {}
	for pid in p["parties"]:
		votes[pid] = 100.0 / p["parties"].size()
	votes["GR"] = 30.0
	var cmd := SetStartElectionCommand.new("DEU", votes, 85.0)
	var err := cmd.validate(sim.state, sim.defs)
	if err != "":
		return "Abgelehnt: " + err
	sim.issue(cmd)
	var total := 0
	for pid in p["parties"]:
		total += int(p["parties"][pid]["seats"])
	if total != int(p["seats_total"]):
		return "Sitzsumme %d statt %d" % [total, p["seats_total"]]
	var largest := ""
	for pid in p["parties"]:
		if largest == "" or int(p["parties"][pid]["seats"]) > int(p["parties"][largest]["seats"]):
			largest = pid
	if largest != "GR":
		return "Stärkste Partei ist %s statt der Grünen" % largest
	if absf(float(p["turnout"]) - 85.0) > 0.01:
		return "Wahlbeteiligung nicht übernommen"
	if absf(float(p["parties"]["GR"]["poll"]) - float(votes["GR"]) / _sum(votes) * 100.0) > 0.5:
		return "Umfragen folgen nicht dem eingestellten Ergebnis"
	# Danach eine ungewöhnliche Regierung frei bilden
	if not sim.issue(FormGovernmentCommand.new("DEU", ["GR", "RP"])):
		return "Freie Regierungsbildung abgelehnt"
	if p["head"] != "GR":
		return "Größte Partei stellt nicht den Regierungschef"
	sim.advance_days(40)
	if sim.issue(SetStartElectionCommand.new("DEU", votes, 70.0)):
		return "Startwahl nach Spielbeginn noch änderbar"
	return ""


func _sum(d: Dictionary) -> float:
	var s := 0.0
	for k in d:
		s += float(d[k])
	return s


## Koalitionspartner blockieren nicht. Einzelne Entscheidungen stürzen keine Regierung,
## anhaltender Streit über Monate kann einen Partner aus der Koalition treiben.
func test_coalition_conflicts_are_soft() -> String:
	var sim := _sim()
	var c := sim.state.country("DEU")
	var p := c.politics
	sim.advance_days(80)   # nach der Wahl 2025
	sim.issue(FormGovernmentCommand.new("DEU", ["CD", "SD"]))
	p["capital"] = 100.0
	var partner := "SD"
	var mood0 := float(p["mood"][partner])
	var soc: float = c.budget["education"]
	sim.state.world["skip_votes"] = true
	# Steuersenkung für Unternehmen gegen den Willen der Sozialdemokraten: geht durch, kostet Klima
	var corp: float = c.taxes["corporate"]
	if not sim.issue(SetTaxCommand.new("DEU", "corporate", corp - 0.05)):
		return "Steuersenkung abgelehnt"
	if absf(float(c.taxes["corporate"]) - (corp - 0.05)) > 0.0001:
		return "Steuersenkung nicht umgesetzt"
	var mood1 := float(p["mood"][partner])
	if mood1 >= mood0 - 1.0:
		return "Klima der Sozialdemokraten sinkt nicht (%.1f -> %.1f)" % [mood0, mood1]
	if mood0 - mood1 > Coalition.MAX_HIT + 0.01:
		return "Eine Entscheidung kostet mehr als %d Klima" % int(Coalition.MAX_HIT)
	if not (partner in p["government"]):
		return "Eine einzelne Entscheidung hat die Koalition gesprengt"
	# Dauerstreit: Klima bleibt über Monate im Keller
	for i in 10:
		p["mood"][partner] = 5.0
		sim.advance_days(31)
	if partner in p["government"]:
		return "Partner bleibt trotz monatelangem Streit in der Koalition"
	print("    Unternehmensteuer -5 Pp.: Klima SPD-artige Partei %.0f -> %.0f; nach Dauerstreit verlässt sie die Regierung" % [mood0, mood1])
	return ""


## Große Reformen brauchen eine Mehrheit; Oppositionsparteien können zustimmen.
func test_major_reforms_need_parliament() -> String:
	var sim := _sim()
	var c := sim.state.country("DEU")
	var p := c.politics
	sim.advance_days(80)
	sim.issue(FormGovernmentCommand.new("DEU", ["CD", "SD"]))
	p["capital"] = 100.0
	if Parliament.is_major_tax(sim.defs, c, "income", float(c.taxes["income"]) - 0.01):
		return "Kleiner Steuerschritt gilt als Reform"
	if not Parliament.is_major_tax(sim.defs, c, "wealth", 0.0025):
		return "Einführung der Vermögensteuer gilt nicht als Reform"
	# Minderheitsregierung der Union: eine Steuersenkung findet Stimmen bei Rechten bzw. Liberalen
	p["government"] = ["CD"]
	p["head"] = "CD"
	var t := Parliament.tally_axis(c, "econ", 0.0, 0.12)
	var opp_yes := false
	for pid in t["by_party"]:
		if t["by_party"][pid] and pid != "CD":
			opp_yes = true
	if not opp_yes:
		return "Keine Oppositionspartei stimmt einer Steuersenkung zu"
	# Abgelehnte Reform ändert nichts
	var t2 := Parliament.tally_axis(c, "econ", 0.0, 0.4)
	var votes_before: int = (p["votes"] as Array).size()
	var wealth0: float = c.taxes["wealth"]
	sim.issue(SetTaxCommand.new("DEU", "wealth", 0.0025))
	if (p["votes"] as Array).size() != votes_before + 1:
		return "Keine Abstimmung über die Vermögensteuer"
	var passed: bool = (p["votes"] as Array).back()["passed"]
	if not passed and absf(float(c.taxes["wealth"]) - wealth0) > 0.00001:
		return "Abgelehnte Vermögensteuer trotzdem eingeführt"
	print("    Vermögensteuer in Minderheitsregierung der Union: %s; Steuersenkung %d zu %d" % ["angenommen" if passed else "abgelehnt", t["yes"], t["no"]])
	return ""


## Ressorts werden nach Sitzen verteilt; wer zu wenig bekommt, wird unzufrieden
func test_portfolio_allocation() -> String:
	var sim := _sim()
	var c := sim.state.country("DEU")
	var p := c.politics
	sim.advance_days(80)
	sim.issue(FormGovernmentCommand.new("DEU", ["CD", "SD"]))
	var fair := PoliticsSystem.portfolio_fairness(c)
	for pid in fair:
		if absf(float(fair[pid]) - 1.0) > 0.35:
			return "Startverteilung ungerecht: %s" % str(fair)
	if p["cabinet"].size() != 10:
		return "Nicht 10 Ressorts"
	# Spieler gibt alle Ressorts an die Union: Sozialdemokraten werden unzufrieden
	p["capital"] = 100.0
	var m0 := float(p["mood"]["SD"])
	for m in p["cabinet"]:
		if p["cabinet"][m]["party"] == "SD":
			var cand: Dictionary = sim.politics.make_minister(c, "CD")
			p["capital"] = 100.0
			if not sim.issue(AppointMinisterCommand.new("DEU", m, cand)):
				return "Ernennung abgelehnt"
	sim.advance_days(185)
	var m1 := float(p["mood"].get("SD", 0.0))
	if m1 >= m0 - 8.0:
		return "Sozialdemokraten ohne Ressorts nicht unzufriedener (%.0f -> %.0f)" % [m0, m1]
	print("    Ohne eigene Ressorts: Klima Sozialdemokraten %.0f -> %.0f nach 6 Monaten" % [m0, m1])
	return ""
