extends SceneTree
## Neue Gesetze und harte Folgen im Vergleich zu einem Lauf ohne Änderung (Deutschland, 1 und 3 Jahre).
## Aufruf: godot --headless -s res://tools/econ/law_probe2.gd

func _init() -> void:
	var defs := Definitions.load_all()
	var cases := [["early_retirement", 0], ["sick_pay", 0], ["holidays", 0], ["farm_subsidies", 0], ["industry_power", 1],
		["competition", 0], ["skilled_migration", 2], ["paid_leave", 2], ["tax:income+0.12", 0], ["tax:corporate+0.12", 0]]
	for pair in cases:
		var a := Simulation.new_game(defs, "DEU")
		var b := Simulation.new_game(defs, "DEU")
		for s in [a, b]:
			s.state.world["skip_votes"] = true
			s.advance_days(31)
		var ca := a.state.country("DEU")
		var cb := b.state.country("DEU")
		var key: String = pair[0]
		if key.begins_with("tax:"):
			var t := key.substr(4).split("+")
			SetTaxCommand.new("DEU", t[0], float(ca.taxes[t[0]]) + float(t[1])).execute(a.state, defs)
		else:
			ChangeLawCommand.new("DEU", key, pair[1], true).execute(a.state, defs)
		for days in [365, 730]:
			a.advance_days(days)
			b.advance_days(days)
			print("%s=%d nach %d J.: BIP %+.2f %% | Konsum %+.2f Invest %+.2f Export %+.2f %% | AL %+.2f Infl %+.2f | Bevölk. %+.2f %% | Defizit %+.2f %% BIP | Unruhe %+.1f | Abwanderung %.2f Kapitalflucht %.2f" % [
				key, pair[1], 1 if days == 365 else 3, (ca.gdp_real / cb.gdp_real - 1) * 100,
				(ca.consumption / cb.consumption - 1) * 100, (ca.investment / cb.investment - 1) * 100, (ca.exports / cb.exports - 1) * 100,
				ca.unemployment - cb.unemployment, ca.inflation - cb.inflation, (ca.population / cb.population - 1) * 100,
				(ca.deficit / ca.gdp - cb.deficit / cb.gdp) * 100, float(ca.politics["unrest"]) - float(cb.politics["unrest"]),
				float(ca.politics.get("emigration", 0.0)), float(ca.politics.get("capital_flight", 0.0))])
	quit()
