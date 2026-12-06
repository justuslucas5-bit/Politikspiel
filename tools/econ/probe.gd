extends SceneTree
## Wirtschafts-Extremtests: druckt Verläufe für verschiedene Eingriffe.
## Aufruf: godot --headless -s res://tools/econ/probe.gd [-- szenario land]

func _init() -> void:
	var defs := Definitions.load_all()
	var args := OS.get_cmdline_user_args()
	var scenarios := ["basis", "steuern_0", "steuern_max", "ausgaben_max", "rente_70", "buergergeld_x2", "pol_reform"]
	if args.size() > 0:
		scenarios = [args[0]]
	if scenarios[0] == "alle":
		_all(defs)
		quit()
		return
	for sc in scenarios:
		var land := "POL" if sc == "pol_reform" else "DEU"
		if sc == "steuern_0_gbr":
			land = "GBR"
		var sim := Simulation.new_game(defs, land, 1)
		var c := sim.state.country(land)
		match sc:
			"steuern_0", "steuern_0_gbr":
				for t in c.taxes: c.taxes[t] = 0.0
			"steuern_max":
				for t in defs.taxes: c.taxes[t["id"]] = float(t["max"])
			"ausgaben_max":
				for b in defs.budget_items:
					if not b["id"] in ["social", "pensions"]: c.budget[b["id"]] = float(b["max_pct"])
			"steuern_0_zurueck":
				for t in c.taxes: c.taxes[t] = 0.0
			"rente_70":
				c.social["law"]["retirement_age"] = 70.0
			"buergergeld_x2":
				c.social["law"]["basic_rate"] = 1126.0
			"pol_reform":
				for b in ["education", "research", "infrastructure", "administration", "police"]:
					c.budget[b] = float(c.budget[b]) * 1.3
				c.taxes["income"] = float(c.taxes["income"]) + 0.03
				c.taxes["vat"] = float(c.taxes["vat"]) + 0.03
		var line: String = sc + " (" + land + "):"
		for m in 120:
			sim.advance_days(31 if m == 0 else 30)
			if sc == "steuern_0_zurueck" and m == 3:
				c.taxes = (c.calib["base_taxes"] as Dictionary).duplicate()
			if m in [0, 2, 5, 11, 23, 35, 59, 119]:
				var st: Dictionary = c.social["stats"]
				line += "\n  M%3d Wachst %6.1f Pot %5.1f Infl %6.1f AL %5.1f Def %6.1f Schuld %5.0f Zins %5.1f %-4s %s Kürz %3.0f%% Zust %3.0f Rentner %4.1f GS %4.1f" % [
					m + 1, c.growth, sim.economy._potential_growth(c), c.inflation, c.unemployment, float(c.finance["struct_deficit"]), c.debt_ratio() * 100, c.bond_yield,
					FinanceSystem.rating(c), "offen" if FinanceSystem.access_open(c) else "ZU   ", float(c.finance["cut"]) * 100.0, c.approval,
					float(st["pensioners"]), float(st["basic_people"])]
		print(line)
	quit()


func _all(defs: Definitions) -> void:
	for land in defs.countries:
		var sim := Simulation.new_game(defs, land, 1)
		var c := sim.state.country(land)
		var line: String = land + ":"
		for m in 120:
			sim.advance_days(31 if m == 0 else 30)
			if m in [0, 11, 59, 119]:
				line += "  J%d Wa %4.1f Def %4.1f Sch %3.0f %s Zins %4.1f |" % [m / 12 + 1, c.growth, c.deficit_pct(), c.debt_ratio() * 100, FinanceSystem.rating(c), c.bond_yield]
		print(line)
