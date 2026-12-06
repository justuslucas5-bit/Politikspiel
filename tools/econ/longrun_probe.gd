extends SceneTree
## Langzeitlauf: druckt je Jahr die Lage aller Länder (Wachstum, Defizit, Schulden, Bonität).
## Aufruf: godot --headless -s res://tools/econ/longrun_probe.gd -- [Land] [Jahre]

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var only := args[0] if args.size() > 0 else ""
	var years := int(args[1]) if args.size() > 1 else 50
	var sim := Simulation.new_game(Definitions.load_all(), "")
	for y in years:
		sim.advance_days(365)
		for id in sim.state.country_ids:
			if only != "" and id != only:
				continue
			var c := sim.state.country(id)
			var law: Dictionary = c.social["law"]
			print("%d %s Wa %5.1f Inf %5.1f AL %4.1f Def %5.1f Sch %4.0f %-4s %s Kürz %2.0f Rente %.1f/%.0f%% Rentner %.1f Steuer %.2f" % [
				sim.state.date.year, id, c.growth, c.inflation, c.unemployment, c.deficit_pct(), c.debt_ratio() * 100,
				FinanceSystem.rating(c), "o" if FinanceSystem.access_open(c) else "ZU", float(c.finance["cut"]) * 100,
				float(law["retirement_age"]), float(law["pension_level"]), float(c.social["stats"]["pensioners"]), float(c.taxes["income"])])
	quit()
