extends SceneTree
## Krieg, Sanktionen und Wiederaufbau im Vergleich zur Basis.
## Aufruf: godot --headless -s res://tools/econ/war_probe.gd

func _line(tag: String, c: CountryState, b: CountryState, st: GameState) -> void:
	var d := c.diplomacy
	var sec := func(s: String) -> float: return (float(c.sectors[s]["va"]) / float(b.sectors[s]["va"]) - 1.0) * 100.0
	print("%-22s %s: BIP %+5.1f %% Infl %4.1f AL %4.1f Defizit %4.1f %% Schulden %5.1f %% | Handel %+5.1f %% Rüstung %+6.1f %% Bau %+5.1f %% Auto %+5.1f %% | Krieg %.1f Mrd Wiederaufb %.1f Mrd Flücht %.0f Mrd | Schäden %.0f Mrd Flüchtl. %.2f Mio geflohen %.2f Mio | Energie %.2f Pop %.1f" % [
		tag, c.id, (c.gdp_real / b.gdp_real - 1) * 100, c.inflation, c.unemployment, c.deficit / c.gdp * 100, c.debt / c.gdp * 100,
		float(d["mods"].get("trade", 0.0)), sec.call("defense"), sec.call("construction"), sec.call("automotive"),
		float(c.spending.get("war", 0.0)), float(c.spending.get("rebuild", 0.0)), float(c.spending.get("refugees", 0.0)),
		float(d["damage"]), DiplomacySystem.refugees_total(c), float(d.get("fled", 0.0)), float(st.world["energy_price"]), c.population])


func _init() -> void:
	var defs := Definitions.load_all()
	var base := Simulation.new_game(defs, "")
	var war := Simulation.new_game(defs, "")
	var sanc := Simulation.new_game(defs, "")
	for sim in [base, war, sanc]:
		sim.state.world["skip_votes"] = true
		sim.advance_days(31)
	war.military.declare_war(war.state, "DEU", "FRA")
	war.issue(MobilizationCommand.new("DEU", 1))
	sanc.issue(SetSanctionCommand.new("DEU", "GBR", 3))
	sanc.issue(SetSanctionCommand.new("GBR", "DEU", 3))
	for m in [3, 6, 12, 18, 24]:
		for sim in [base, war, sanc]:
			sim.advance_days(int(30.4 * (m - (0 if m == 3 else [3, 6, 12, 18, 24][[3, 6, 12, 18, 24].find(m) - 1]))))
		print("--- Monat %d, Kriege: %d" % [m, war.state.wars.size()])
		for id in ["DEU", "FRA", "NLD", "POL"]:
			_line("Krieg", war.state.country(id), base.state.country(id), war.state)
		for id in ["DEU", "GBR"]:
			_line("Embargo", sanc.state.country(id), base.state.country(id), sanc.state)
	if not war.state.wars.is_empty():
		war.military.end_wars_between(war.state, "DEU", "FRA")
		print("Frieden geschlossen")
	for y in 3:
		for sim in [base, war, sanc]:
			sim.advance_days(365)
		print("--- %d Jahr(e) nach Kriegsende" % (y + 1))
		for id in ["DEU", "FRA", "NLD"]:
			_line("Nachkrieg", war.state.country(id), base.state.country(id), war.state)
	var rel: Dictionary = DiplomacySystem.data(war.state)["relations"]
	print("Beziehungen DEU-FRA %.0f, DEU-NLD %.0f, FRA-GBR %.0f" % [rel["DEU|FRA"], rel["DEU|NLD"], rel["FRA|GBR"]])
	print("Sanktionen: ", DiplomacySystem.data(war.state)["sanctions"])
	for id in ["FRA", "DEU"]:
		var a := war.state.country(id)
		var b := base.state.country(id)
		print(id, " Rendite %.1f / %.1f, Schnittzins %.1f / %.1f, Score %.0f / %.0f, cut %.2f" % [a.bond_yield, b.bond_yield, a.avg_debt_rate, b.avg_debt_rate, float(a.finance.get("score", 0)), float(b.finance.get("score", 0)), float(a.finance.get("cut", 0))])
		for k in a.spending:
			var dv := float(a.spending[k]) - float(b.spending.get(k, 0.0))
			if absf(dv) > 5.0:
				print("   Ausgabe %s %+.0f Mrd" % [k, dv])
		for k in a.revenue:
			var dv := float(a.revenue[k]) - float(b.revenue.get(k, 0.0))
			if absf(dv) > 5.0:
				print("   Einnahme %s %+.0f Mrd" % [k, dv])
	quit()
