extends SceneTree
## Multiplikatoren: +1 % des BIP Investitionen, Mehrwertsteuer +2 Punkte, Einkommensteuer -2 Punkte,
## Leitzins +1 Punkt. Das Land wird vom Spieler geführt (keine KI-Gegenreaktion), verglichen mit der Basis.
## Aufruf: godot --headless -s res://tools/econ/multiplier_probe.gd

func _init() -> void:
	var defs := Definitions.load_all()
	for id in ["DEU", "POL"]:
		for scen in ["spend", "vat", "income", "rate"]:
			var a := Simulation.new_game(defs, id)
			var b := Simulation.new_game(defs, id)
			for s in [a, b]:
				s.state.world["skip_votes"] = true
				s.advance_days(31)
			var c := a.state.country(id)
			var c0 := b.state.country(id)
			var cmd: Command = null
			match scen:
				"spend": cmd = SetBudgetCommand.new(id, "infrastructure", float(c.budget["infrastructure"]) + 1.0)
				"vat": cmd = SetTaxCommand.new(id, "vat", float(c.taxes["vat"]) + 0.02)
				"income": cmd = SetTaxCommand.new(id, "income", float(c.taxes["income"]) - 0.02)
			if cmd != null:
				cmd.execute(a.state, defs)
			else:
				var bank: Dictionary = a.state.world["central_banks"][c.currency]
				bank["rate"] = float(bank["rate"]) + 1.0
			var size := (c.total_revenue - c0.total_revenue) if scen != "spend" else 0.0
			var line := "%s %-6s" % [id, scen]
			for days in [365, 365, 365, 730]:
				a.advance_days(days)
				b.advance_days(days)
				line += " | BIP %+.2f %% AL %+.2f Infl %+.2f Def %+.2f" % [(c.gdp_real / c0.gdp_real - 1) * 100, c.unemployment - c0.unemployment,
					c.inflation - c0.inflation, (c.deficit / c.gdp - c0.deficit / c0.gdp) * 100]
			print(line)
	quit()
