extends SceneTree
## Wirtschafts-Extremtests: druckt Verläufe für verschiedene Eingriffe.
## Aufruf: godot --headless -s res://tools/econ/probe.gd

func _init() -> void:
	var defs := Definitions.load_all()
	for sc in ["basis", "steuern_0", "steuern_max", "ausgaben_max", "ausgaben_0"]:
		var sim := Simulation.new_game(defs, "DEU", 1)
		var c := sim.state.country("DEU")
		match sc:
			"steuern_0":
				for t in c.taxes: c.taxes[t] = 0.0
			"steuern_max":
				for t in defs.taxes: c.taxes[t["id"]] = float(t["max"])
			"ausgaben_max":
				for b in defs.budget_items: c.budget[b["id"]] = float(b["max_pct"])
			"ausgaben_0":
				for b in defs.budget_items: c.budget[b["id"]] = 0.0
		var line: String = sc + ":"
		for m in 60:
			sim.advance_days(31 if m == 0 else 30)
			if m in [0, 2, 5, 11, 23, 35, 59]:
				line += "\n  M%2d Wachstum %6.1f  Infl %5.1f  AL %5.1f  Defizit %6.1f  Schuld %5.0f  Zust %4.0f" % [
					m + 1, c.growth, c.inflation, c.unemployment, c.deficit_pct(), c.debt_ratio() * 100, c.approval]
		print(line)
	quit()
