extends RefCounted
## Realismus der Volkswirtschaft und Spielregeln für Steuern, Haushalt und Koalition.


func _sim(player: String = "DEU") -> Simulation:
	return Simulation.new_game(Definitions.load_all(), player)


func test_realistic_tax_cut_small_effect() -> String:
	var defs := Definitions.load_all()
	var a := Simulation.new_game(defs, "DEU")
	var b := Simulation.new_game(defs, "DEU")
	b.state.world["skip_votes"] = true   # Modelltest: ohne Abstimmung im Parlament
	SetTaxCommand.new("DEU", "income", a.state.country("DEU").taxes["income"] - 0.03).execute(b.state, defs)
	var gaps := []
	for days in [90, 270, 720]:
		a.advance_days(days)
		b.advance_days(days)
		gaps.append(b.state.country("DEU").gdp_real / a.state.country("DEU").gdp_real - 1.0)
	print("    Einkommensteuer -3 Pp.: BIP-Unterschied nach 3/12/36 Monaten: %.2f / %.2f / %.2f %%" % [
		gaps[0] * 100.0, gaps[1] * 100.0, gaps[2] * 100.0])
	if gaps[1] <= 0.0:
		return "Steuersenkung wirkt nicht"
	if gaps[1] > 0.03:
		return "Steuersenkung wirkt zu stark (%.1f %% mehr BIP nach einem Jahr)" % (gaps[1] * 100.0)
	if gaps[0] >= gaps[1]:
		return "Wirkung baut sich nicht über die Zeit auf"
	return ""


func test_budget_is_executed_gradually() -> String:
	var sim := _sim()
	var c := sim.state.country("DEU")
	var old: float = c.budget["infrastructure"]
	sim.state.world["skip_votes"] = true
	SetBudgetCommand.new("DEU", "infrastructure", old + 1.0).execute(sim.state, sim.defs)
	sim.advance_days(31)
	var after1 := float(c.budget_eff["infrastructure"])
	sim.advance_days(365)
	var after12 := float(c.budget_eff["infrastructure"])
	if after1 > old + 0.4:
		return "Haushaltsänderung sofort voll ausgegeben"
	if after12 < old + 0.9:
		return "Haushaltsänderung nach einem Jahr nicht umgesetzt"
	return ""


func test_rules_limit_steps_and_frequency() -> String:
	var sim := _sim()
	var c := sim.state.country("DEU")
	# Koalition, die Steuersenkungen mitträgt (Minderheitsregierung: doppelte Kosten)
	sim.issue(FormGovernmentCommand.new("DEU", ["CD", "LIB"]))
	c.politics["capital"] = 100.0
	var inc: float = c.taxes["income"]
	if sim.issue(SetTaxCommand.new("DEU", "income", 0.0)):
		return "Einkommensteuer auf 0 % in einem Schritt erlaubt"
	if not sim.issue(SetTaxCommand.new("DEU", "income", inc - 0.01)) or absf(float(c.taxes["income"]) - (inc - 0.01)) > 0.0001:
		return "Kleine Steuersenkung nicht direkt umgesetzt"
	if sim.issue(SetTaxCommand.new("DEU", "income", inc - 0.02)):
		return "Zweite Änderung im selben Quartal erlaubt"
	sim.advance_days(100)
	# Nach der Bundestagswahl im Februar 2025 darf der Spieler neu bilden (Liberale scheitern an 5 %)
	if not sim.issue(FormGovernmentCommand.new("DEU", ["CD"])):
		return "Nach der Wahl keine Regierungsbildung möglich"
	c.politics["capital"] = 100.0
	if not sim.issue(SetTaxCommand.new("DEU", "income", inc - 0.02)) or absf(float(c.taxes["income"]) - (inc - 0.02)) > 0.0001:
		return "Änderung nach Sperrfrist abgelehnt"
	if c.politics["capital"] >= 100.0:
		return "Steueränderung kostet kein politisches Kapital"
	if sim.issue(SetBudgetCommand.new("DEU", "defense", float(c.budget["defense"]) * 3.0)):
		return "Verteidigung verdreifacht in einem Schritt"
	return ""


func test_coalition_blocks_against_profile() -> String:
	var sim := _sim()
	var c := sim.state.country("DEU")
	if not sim.issue(FormGovernmentCommand.new("DEU", ["CD", "LIB", "SD"])):
		return "Regierungsbildung Union, Liberale, Sozialdemokraten abgelehnt"
	if sim.issue(FormGovernmentCommand.new("DEU", ["CD"])):
		return "Zweite Regierungsbildung ohne Wahl erlaubt"
	c.flags["formation_until"] = sim.state.date.month_index()
	if not sim.issue(FormGovernmentCommand.new("DEU", ["CD", "LIB"])):
		return "Union und Liberale abgelehnt"
	# Freie Regierungsbildung: auch ungewöhnliche Bündnisse sind erlaubt, starten aber mit schlechtem Klima
	if Coalition.check_members(c, ["LI", "RP"]) != "":
		return "Linke und Rechtspopulisten nicht bildbar: " + Coalition.check_members(c, ["LI", "RP"])
	if Coalition.warnings(c, ["LI", "RP"]).is_empty():
		return "Keine Warnung bei Linke und Rechtspopulisten"
	var odd: Dictionary = Coalition.start_mood(c, ["LI", "RP"])
	var normal: Dictionary = Coalition.start_mood(c, ["CD", "LIB"])
	if float(odd["LI"]) >= float(normal["LIB"]) - 10.0:
		return "Ungewöhnliche Koalition startet nicht mit schlechterem Klima"
	# Liberale blockieren nicht mehr, aber mehr Sozialausgaben kosten Koalitionsklima, Kürzungen nicht
	c.politics["capital"] = 100.0
	var soc: float = c.budget["social"]
	var up := Coalition.budget_conflicts(c, "social", soc * 1.15)
	var down := Coalition.budget_conflicts(c, "social", soc * 0.9)
	print("    Union + Liberale: Sozialausgaben +15 %%: %s | -10 %%: %s" % [Coalition.conflict_text(c, up), Coalition.conflict_text(c, down)])
	if up.is_empty():
		return "Ausbau des Sozialstaats kostet bei wirtschaftsliberaler Koalition kein Klima"
	if not down.is_empty() and down.any(func(e): return e[0] == "LIB"):
		return "Liberale verärgert über eine Kürzung, die zu ihrem Profil passt"
	if Coalition.tax_conflicts(c, "corporate", float(c.taxes["corporate"]) + 0.05).is_empty():
		return "Höhere Unternehmenssteuern ohne Streit mit den Liberalen"
	return ""


func test_programs_have_own_effects() -> String:
	var defs := Definitions.load_all()
	var a := Simulation.new_game(defs, "DEU")
	var b := Simulation.new_game(defs, "DEU")
	var cb := b.state.country("DEU")
	# Bildung: mehr Kitas statt Hochschulen -> mehr Arbeitskräfte, Studenten unzufriedener
	var shares := SetProgramsCommand.rebalanced(cb.programs["education"], "childcare", 0.30)
	if not b.issue(SetProgramsCommand.new("DEU", "education", shares)):
		return "Umverteilung im Bildungsressort abgelehnt"
	if b.issue(SetProgramsCommand.new("DEU", "education", SetProgramsCommand.rebalanced(cb.programs["education"], "childcare", 0.6))):
		return "Zu große oder zu häufige Umverteilung erlaubt"
	a.advance_days(365 * 3)
	b.advance_days(365 * 3)
	var ca := a.state.country("DEU")
	print("    Kitas 15 -> 30 %% der Bildung: Arbeitskräfte %+.2f %%, Studenten %+.1f Punkte" % [
		cb.mod("labor") - ca.mod("labor"), float(cb.groups["students"]["satisfaction"]) - float(ca.groups["students"]["satisfaction"])])
	if cb.mod("labor") <= ca.mod("labor"):
		return "Mehr Kitas bringen keine zusätzlichen Arbeitskräfte"
	if cb.mod("tfp") >= ca.mod("tfp"):
		return "Weniger Hochschulgeld kostet keine Produktivität"
	return ""


func test_defense_programs_reach_military() -> String:
	var defs := Definitions.load_all()
	var sim := Simulation.new_game(defs, "POL")
	var c := sim.state.country("POL")
	var pool0 := sim.military.manpower_pool(sim.state, c)
	var budget0 := sim.military.procurement_budget(c)
	# Doppeltes Geld für Logistik und Personal (Modelltest ohne Regeln)
	c.programs["defense"] = SetProgramsCommand.rebalanced(c.programs["defense"], "personnel", 0.55)
	sim.advance_days(365)
	if sim.military.manpower_pool(sim.state, c) <= pool0:
		return "Mehr Geld für Personal vergrößert das Personal nicht"
	if sim.military.procurement_budget(c) >= budget0:
		return "Weniger Anteil für Beschaffung verringert das Beschaffungsbudget nicht"
	if c.mod("mil_manpower") <= 0.0:
		return "Wirkung mil_manpower fehlt"
	return ""
