extends SceneTree
## Branchen-Test: Autokrise (Exporte -30 %) und Energiepreisschock im Vergleich zur Basis.
## Aufruf: godot --headless -s res://tools/econ/sector_probe.gd

func _init() -> void:
	var defs := Definitions.load_all()
	var base := Simulation.new_game(defs, "DEU")
	var auto := Simulation.new_game(defs, "DEU")
	var energy := Simulation.new_game(defs, "DEU")
	for sim in [base, auto, energy]:
		sim.advance_days(62)
	auto.state.country("DEU").shocks["automotive"] = -0.3
	energy.state.world["energy_shock"] = 1.0
	for sim in [base, auto, energy]:
		sim.advance_days(120)
	print("Nach 4 Monaten: Insolvenzen Basis %.0f, Autokrise %.0f, Energieschock %.0f" % [float(base.state.country("DEU").indicators["insolvencies"]),
		float(auto.state.country("DEU").indicators["insolvencies"]), float(energy.state.country("DEU").indicators["insolvencies"])])
	for sim in [base, auto, energy]:
		sim.advance_days(245)
	var cb := base.state.country("DEU")
	print("Basis nach 1 Jahr: BIP %.0f, Wachstum %.1f, Inflation %.1f (Kern %.1f), AL %.1f, Insolvenzen %.0f, Konsumklima %.0f, Investklima %.0f, Wettbewerb %.0f, Beschäftigte %.1f Mio, Erwerbsquote %.1f, Jugend-AL %.1f, Mangel %.0f, Prod %.0f €" % [
		cb.gdp, cb.growth, cb.inflation, float(cb.indicators["core_inflation"]), cb.unemployment, float(cb.indicators["insolvencies"]),
		float(cb.indicators["consumer_climate"]), float(cb.indicators["investment_climate"]), float(cb.indicators["competitiveness"]),
		float(cb.indicators["employed"]), float(cb.indicators["employment_rate"]), float(cb.indicators["youth_unemployment"]),
		float(cb.indicators["shortage"]), float(cb.indicators["productivity"])])
	for hh in cb.indicators["households"]:
		print("   %-16s %6.0f €/Monat  Sparquote %5.1f %%  Inflation %4.1f %%" % [hh["name"], hh["income_month"], hh["saving_rate"], hh["inflation"]])
	for pair in [["Autokrise", auto], ["Energieschock", energy]]:
		var c: CountryState = pair[1].state.country("DEU")
		print("%s: BIP %+.2f %%, Inflation %.1f (Energie %.0f %%), AL %.1f, Einnahmen %+.0f Mrd, Insolvenzen %.0f statt %.0f" % [
			pair[0], (c.gdp_real / cb.gdp_real - 1) * 100, c.inflation, float(c.prices["inflation"]["energy"]), c.unemployment,
			c.total_revenue - cb.total_revenue, float(c.indicators["insolvencies"]), float(cb.indicators["insolvencies"])])
		for sid in c.sectors:
			var a: Dictionary = c.sectors[sid]
			var b: Dictionary = cb.sectors[sid]
			var d := (float(a["va"]) / float(b["va"]) - 1) * 100
			if absf(d) > 1.0:
				print("   %-30s Wertschöpfung %+5.1f %%  Beschäftigte %+5.1f %%  Marge %.1f%% (vorher %.1f%%)" % [
					defs.sectors[sector_index(defs, sid)]["name"], d, (float(a["employment"]) / float(b["employment"]) - 1) * 100,
					float(a["margin"]) * 100, float(b["margin"]) * 100])
	print("Branchen DEU (Basis):")
	for sid in cb.sectors:
		var r: Dictionary = cb.sectors[sid]
		print("   %-30s %5.1f %% BIP  %5.2f Mio Besch.  Export %4.0f Mrd  Marge %4.1f %%  Insolv %.2f %%" % [
			defs.sectors[sector_index(defs, sid)]["name"], r["share"], r["employment"], r["exports"], float(r["margin"]) * 100, r["insolvency_rate"]])
	quit()


func sector_index(defs: Definitions, sid: String) -> int:
	for i in defs.sectors.size():
		if defs.sectors[i]["id"] == sid:
			return i
	return 0
