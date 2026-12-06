extends SceneTree
## Neue Gesetze aus Lucas' Gesetzgebungs-Vorgabe gegen einen Lauf ohne Änderung (Deutschland, 1 und 3 Jahre).
## Aufruf: godot --headless -s res://tools/econ/law_probe3.gd

func _init() -> void:
	var defs := Definitions.load_all()
	var cases := [["overtime", 1], ["min_pension", 2], ["retirement_link", 1], ["progression", 0], ["progression", 2],
		["investment_allowance", 1], ["job_placement", 2], ["work_credit", 1], ["chip_support", 1], ["investment_fund", 1], ["crisis_aid", 0]]
	for pair in cases:
		var a := Simulation.new_game(defs, "DEU")
		var b := Simulation.new_game(defs, "DEU")
		for s in [a, b]:
			s.state.world["skip_votes"] = true
			s.advance_days(31)
		var ca := a.state.country("DEU")
		var cb := b.state.country("DEU")
		PoliticsSystem.new(defs).apply_law(a.state, ca, pair[0], pair[1])
		for days in [365, 730]:
			a.advance_days(days)
			b.advance_days(days)
			print("%s=%d nach %d J.: BIP %+.2f %% | Konsum %+.2f Invest %+.2f Export %+.2f %% | AL %+.2f Infl %+.2f | Defizit %+.2f %% BIP | Zustimmung %+.1f" % [
				pair[0], pair[1], 1 if days == 365 else 3, (ca.gdp_real / cb.gdp_real - 1) * 100,
				(ca.consumption / cb.consumption - 1) * 100, (ca.investment / cb.investment - 1) * 100, (ca.exports / cb.exports - 1) * 100,
				ca.unemployment - cb.unemployment, ca.inflation - cb.inflation,
				(ca.deficit / ca.gdp - cb.deficit / cb.gdp) * 100, ca.approval - cb.approval])
	quit()
