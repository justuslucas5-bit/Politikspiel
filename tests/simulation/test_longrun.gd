extends RefCounted
## Langzeittests der Wirtschaft. Prüfen, dass die Welt über Jahrzehnte plausibel bleibt
## und dass Entscheidungen die erwarteten Wirkungen haben.


func _years(sim: Simulation, years: int) -> void:
	for y in years:
		sim.advance_days(365)


func test_fifty_years_stay_plausible() -> String:
	var defs := Definitions.load_all()
	var sim := Simulation.new_game(defs, "")   # alle Länder von der KI regiert
	var start := Time.get_ticks_msec()
	for y in 50:
		sim.advance_days(365)
		for id in sim.state.country_ids:
			var c := sim.state.country(id)
			if is_nan(c.gdp) or c.gdp <= 0.0:
				return "%s: BIP ungültig im Jahr %d" % [id, sim.state.date.year]
			if c.inflation < -3.0 or c.inflation > 12.0:
				return "%s: Inflation %.1f %% im Jahr %d" % [id, c.inflation, sim.state.date.year]
			if c.unemployment < 1.0 or c.unemployment > 25.0:
				return "%s: Arbeitslosigkeit %.1f %% im Jahr %d" % [id, c.unemployment, sim.state.date.year]
			if c.growth < -6.0 or c.growth > 8.0:
				return "%s: Wachstum %.1f %% im Jahr %d" % [id, c.growth, sim.state.date.year]
	var seconds := (Time.get_ticks_msec() - start) / 1000.0
	if seconds > 300.0:
		return "50 Jahre dauern %.0f s (Ziel: unter 300 s)" % seconds
	print("    50 Jahre in %.1f s" % seconds)
	for id in sim.state.country_ids:
		var c := sim.state.country(id)
		print("    %s  BIP %6.0f Mrd  Wachstum %5.1f  Inflation %4.1f  Arbeitslos %4.1f  Schulden %5.0f %%  Zustimmung %4.1f" % [
			id, c.gdp, c.growth, c.inflation, c.unemployment, c.debt_ratio() * 100.0, c.approval])
	return ""


func test_corporate_tax_hike_effects() -> String:
	var defs := Definitions.load_all()
	var base := Simulation.new_game(defs, "DEU")
	var hike := Simulation.new_game(defs, "DEU")
	hike.state.world["skip_votes"] = true
	SetTaxCommand.new("DEU", "corporate", 0.50).execute(hike.state, defs)   # Modelltest: ohne Spielregeln
	base.advance_days(90)
	hike.advance_days(90)
	var rev_base: float = base.state.country("DEU").revenue["corporate"]
	var rev_hike: float = hike.state.country("DEU").revenue["corporate"]
	if rev_hike <= rev_base:
		return "Einnahmen aus Körperschaftsteuer steigen nicht (%.0f -> %.0f)" % [rev_base, rev_hike]
	_years(base, 3)
	_years(hike, 3)
	var cb := base.state.country("DEU")
	var ch := hike.state.country("DEU")
	if ch.investment >= cb.investment * 0.95:
		return "Investitionen sinken kaum: %.0f vs %.0f" % [ch.investment, cb.investment]
	if ch.potential_real >= cb.potential_real:
		return "Produktionspotenzial sinkt nicht"
	print("    Nach 3 Jahren: Investitionen %.0f statt %.0f Mrd, reales BIP %.0f statt %.0f Mrd" % [
		ch.investment, cb.investment, ch.gdp_real, cb.gdp_real])
	return ""


func test_deficit_raises_debt_and_interest() -> String:
	var defs := Definitions.load_all()
	var sim := Simulation.new_game(defs, "ITA")
	var c := sim.state.country("ITA")
	var debt0 := c.debt_ratio()
	var interest0: float = c.spending["interest"] / c.gdp
	sim.state.world["skip_votes"] = true
	SetBudgetCommand.new("ITA", "pensions", c.budget["pensions"] + 3.0).execute(sim.state, defs)
	_years(sim, 8)
	if c.debt_ratio() <= debt0 + 0.05:
		return "Schuldenquote steigt nicht: %.0f -> %.0f %%" % [debt0 * 100, c.debt_ratio() * 100]
	var interest1: float = c.spending["interest"] / c.gdp
	if interest1 <= interest0:
		return "Zinslast steigt nicht"
	return ""


func test_inflation_hurts_approval() -> String:
	var defs := Definitions.load_all()
	var a := Simulation.new_game(defs, "ESP")
	var b := Simulation.new_game(defs, "ESP")
	b.state.world["skip_votes"] = true
	SetTaxCommand.new("ESP", "vat", 0.30).execute(b.state, defs)
	_years(a, 1)
	_years(b, 1)
	if b.state.country("ESP").approval >= a.state.country("ESP").approval:
		return "Mehrwertsteuererhöhung kostet keine Zustimmung"
	return ""
