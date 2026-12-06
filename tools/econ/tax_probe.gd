extends SceneTree
## Steuern mit eigener Bemessungsgrundlage: Starteinnahmen aller Länder und Wirkung einzelner Änderungen.
## Aufruf: godot --headless -s res://tools/econ/tax_probe.gd

const CASES := [
	["Vermögensteuer 1 % ab 2 Mio. €", {"wealth": 0.01}, {"wealth": 2000000.0}],
	["Vermögensteuer 2 % ab 1 Mio. €", {"wealth": 0.02}, {"wealth": 1000000.0}],
	["Grundfreibetrag +1.000 €", {}, {"income": 13096.0}],
	["Grundsteuer +0,1 Pp.", {"property": 0.0028}, {}],
	["Gewerbesteuer +4 Pp.", {"trade": 0.18}, {}],
	["Erbschaftsteuer Freibetrag 100.000 €", {}, {"inheritance": 100000.0}],
]


func _init() -> void:
	var defs := Definitions.load_all()
	var s0 := Simulation.new_game(defs, "DEU")
	for id in s0.state.countries:
		var c: CountryState = s0.state.countries[id]
		print("%s: Gewerbe %.2f, Vermögen %.2f, Erbschaft %.2f, Grund %.2f %% BIP; sonstige %.2f %%, Defizit %.2f %%, Faktoren %s" % [id,
			c.revenue["trade"] / c.gdp * 100, c.revenue["wealth"] / c.gdp * 100, c.revenue["inheritance"] / c.gdp * 100,
			c.revenue["property"] / c.gdp * 100, c.revenue["other"] / c.gdp * 100, c.deficit_pct(), str(c.calib["tax_factor"])])
	var base := Simulation.new_game(defs, "DEU")
	base.advance_days(31)
	var sims := []
	for case in CASES:
		var s := Simulation.new_game(defs, "DEU")
		s.advance_days(31)
		var c := s.state.country("DEU")
		for t in case[1]:
			c.taxes[t] = case[1][t]
		for a in case[2]:
			c.allowances[a] = case[2][a]
		sims.append(s)
	base.advance_days(1095)
	for s in sims:
		s.advance_days(1095)
	var cb := base.state.country("DEU")
	for i in CASES.size():
		var c: CountryState = sims[i].state.country("DEU")
		var hb: Array = cb.indicators["households"]
		var hc: Array = c.indicators["households"]
		print("%s nach 3 Jahren: Einnahmen %+.1f Mrd (Steuer selbst %+.1f), BIP %+.2f %%, Investitionen %+.2f %%, Miete %+.2f %%, Einkommen unten %+.1f %% oben %+.1f %%" % [
			CASES[i][0], c.total_revenue - cb.total_revenue,
			_own(c) - _own(cb), (c.gdp_real / cb.gdp_real - 1) * 100, (c.investment / cb.investment - 1) * 100,
			(float(c.prices["rent"]) / float(cb.prices["rent"]) - 1) * 100,
			(float(hc[0]["income_month"]) / float(hb[0]["income_month"]) - 1) * 100,
			(float(hc[4]["income_month"]) / float(hb[4]["income_month"]) - 1) * 100])
	quit()


func _own(c: CountryState) -> float:
	return c.revenue["trade"] + c.revenue["wealth"] + c.revenue["inheritance"] + c.revenue["property"] + c.revenue["income"]
