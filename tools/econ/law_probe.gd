extends SceneTree
## Wechselspiel von Arbeitsgesetzen: Mindestlohn hoch, starke Gewerkschaften, 32-Stunden-Woche, Mietendeckel.
## Aufruf: godot --headless -s res://tools/econ/law_probe.gd

func _init() -> void:
	var defs := Definitions.load_all()
	for pair in [["min_wage", 5], ["min_wage", 0], ["unions", 2], ["work_hours", 5], ["housing", 3]]:
		var a := Simulation.new_game(defs, "DEU")
		var b := Simulation.new_game(defs, "DEU")
		for s in [a, b]:
			s.state.world["skip_votes"] = true
			s.advance_days(31)
		ChangeLawCommand.new("DEU", pair[0], pair[1]).execute(a.state, defs)
		var ca := a.state.country("DEU")
		var cb := b.state.country("DEU")
		for days in [365, 730]:
			a.advance_days(days)
			b.advance_days(days)
			var ha: Array = ca.indicators["households"]
			var hb: Array = cb.indicators["households"]
			var ins := func(c: CountryState, s: String) -> float: return float(c.sectors[s]["insolvency_rate"])
			print("%s=%d nach %d J.: BIP %+.2f %% | Einkommen ärmste %+.1f %%, Mitte %+.1f %%, reichste %+.1f %% | Konsum %+.2f %% Invest %+.2f %% Gewinne %+.1f %% | AL %+.2f Infl %+.2f Mieten %+.1f %% | Insolv. Gastgewerbe %+.0f %% Handel %+.0f %% | Defizit %+.2f %%" % [
				pair[0], pair[1], 1 if days == 365 else 3, (ca.gdp_real / cb.gdp_real - 1) * 100,
				(float(ha[0]["income_month"]) / float(hb[0]["income_month"]) - 1) * 100, (float(ha[2]["income_month"]) / float(hb[2]["income_month"]) - 1) * 100,
				(float(ha[4]["income_month"]) / float(hb[4]["income_month"]) - 1) * 100,
				(ca.consumption / cb.consumption - 1) * 100, (ca.investment / cb.investment - 1) * 100, (ca.profits / cb.profits - 1) * 100,
				ca.unemployment - cb.unemployment, ca.inflation - cb.inflation, (float(ca.prices["housing"]) / float(cb.prices["housing"]) - 1) * 100,
				(ins.call(ca, "tourism") / ins.call(cb, "tourism") - 1) * 100, (ins.call(ca, "trade_services") / ins.call(cb, "trade_services") - 1) * 100,
				(ca.deficit / ca.gdp - cb.deficit / cb.gdp) * 100])
	quit()
