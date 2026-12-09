extends SceneTree
## Prüflauf für die Überarbeitung vom 09.12.2026 (Lohnbildung, Produktivitätsgrenze, Einkommensteuer,
## kalte Progression, Rentenanpassung, neue Gesetze). Deutschland, Spieler ohne KI-Eingriffe, 10 Jahre,
## Abweichung gegenüber der Basis nach 1 / 3 / 5 / 10 Jahren.
## Aufruf: godot --headless -s res://tools/econ/reform_probe.gd

const ID := "DEU"

func _init() -> void:
	var defs := Definitions.load_all()
	for scen in ["basis", "bildung_forschung", "einkommensteuer_plus20", "mindestlohn_70", "boom_ausgaben",
			"lohnleitlinien", "rente_preise", "keine_tarifanpassung", "patentbox"]:
		var a := Simulation.new_game(defs, ID)
		var b := Simulation.new_game(defs, ID)
		for s in [a, b]:
			s.state.world["skip_votes"] = true
			s.advance_days(31)
		var c := a.state.country(ID)
		var c0 := b.state.country(ID)
		match scen:
			"bildung_forschung":
				for item in ["education", "research"]:
					c.budget[item] = float(c.budget[item]) * 2.0
			"einkommensteuer_plus20":
				c.taxes["income"] = float(c.taxes["income"]) + 0.20
			"mindestlohn_70":
				a.politics.apply_law(a.state, c, "min_wage", 6)
			"boom_ausgaben":
				c.budget["infrastructure"] = float(c.budget["infrastructure"]) + 3.0
			"lohnleitlinien":
				a.politics.apply_law(a.state, c, "wage_pact", 1)
			"rente_preise":
				a.politics.apply_law(a.state, c, "pension_indexation", 2)
			"keine_tarifanpassung":
				a.politics.apply_law(a.state, c, "tax_indexation", 0)
			"patentbox":
				a.politics.apply_law(a.state, c, "ip_box", 1)
		var line := "%-22s" % scen
		for days in [365, 730, 730, 1826]:
			a.advance_days(days)
			b.advance_days(days)
			if scen == "basis":
				line += " | Wa %.2f Inf %.1f AL %.1f LQ %+.2f TFPv %.3f Kalt %.3f Def %.1f" % [c.growth, c.inflation, c.unemployment,
					float(c.calib.get("ws_gap", 0.0)) * 100.0, float(c.calib.get("tfp_boost", 0.0)), float(c.calib.get("creep", 1.0)),
					c.deficit_pct()]
			else:
				line += " | BIP %+.2f%% Inf %+.2f AL %+.2f LQ %+.2f TFPv %.3f Einn %+.2f Def %+.2f Zust %+.1f" % [
					(c.gdp_real / c0.gdp_real - 1.0) * 100.0, c.inflation - c0.inflation, c.unemployment - c0.unemployment,
					(float(c.calib.get("ws_gap", 0.0)) - float(c0.calib.get("ws_gap", 0.0))) * 100.0,
					float(c.calib.get("tfp_boost", 0.0)), (c.total_revenue / c0.total_revenue - 1.0) * 100.0,
					c.deficit_pct() - c0.deficit_pct(), c.approval - c0.approval]
		print(line)
	quit()
