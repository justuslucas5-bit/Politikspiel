extends RefCounted
## Bauprojekte: Kosten über die Bauzeit, Wirkung nach Fertigstellung


func _sim() -> Simulation:
	var defs := Definitions.load_all()
	return Simulation.new_game(defs, "DEU")


## Viel Wind mit Netzen senkt die Energiepreise; Wohnungsbau senkt die Mieten; beides kostet Geld
func test_wind_and_homes() -> String:
	var a := _sim()
	var b := _sim()
	var cb := b.state.country("DEU")
	var ps := ProjectSystem.new(b.defs)
	for i in 40:
		ps.start(b.state, cb, "wind_onshore")
	for i in 15:
		ps.start(b.state, cb, "solar_park")
	for i in 3:
		ps.start(b.state, cb, "grid")
	for i in 2:
		ps.start(b.state, cb, "gas_plant")
	for i in 4:
		ps.start(b.state, cb, "homes")
	var ca := a.state.country("DEU")
	a.advance_days(365)
	b.advance_days(365)
	var def_gap := (cb.deficit - ca.deficit) / cb.gdp * 100.0
	if def_gap < 0.2:
		return "Baukosten erscheinen nicht im Haushalt (%.2f %% BIP)" % def_gap
	a.advance_days(365 * 4)
	b.advance_days(365 * 4)
	var e := ps.energy(cb)
	var ea := IndicatorSystem.energy_rel(a.state, ca)
	var eb := IndicatorSystem.energy_rel(b.state, cb)
	var ra := float(ca.prices["rent"]) / ca.price_level
	var rb := float(cb.prices["rent"]) / cb.price_level
	print("    40 Windparks, 15 Solarparks, Netze: Strom %.0f TWh (%.0f abgeregelt), Anteil %.0f %%, Energiekosten %+.1f %%, Mieten %+.2f %%, Defizit im 1. Jahr %+.2f %% BIP" % [
		float(e["used_variable"]) + float(e["firm"]), float(e["curtailed"]), float(e["share"]) * 100.0,
		(eb / ea - 1.0) * 100.0, (rb / ra - 1.0) * 100.0, def_gap])
	if eb >= ea * 0.98:
		return "Energiepreise kaum gesunken"
	if rb >= ra:
		return "Mieten nicht gesunken"
	if int(cb.projects["built"].get("wind_onshore", 0)) != 40:
		return "Windparks nicht fertig"
	return ""


## Atomkraftwerk dauert zehn Jahre; Abbrechen beendet die Kosten; Küstenprojekte nur mit Küste
func test_rules() -> String:
	var s := _sim()
	var c := s.state.country("DEU")
	var ps := ProjectSystem.new(s.defs)
	if not s.issue(BuildProjectCommand.new("DEU", "nuclear")):
		return "AKW abgelehnt"
	s.advance_days(365 * 3)
	if int(c.projects["built"].get("nuclear", 0)) > 0:
		return "AKW zu schnell fertig"
	var uid := int(c.projects["active"][0]["uid"])
	if not s.issue(CancelProjectCommand.new("DEU", uid)):
		return "Abbruch abgelehnt"
	if float(ps.annual_spending(c)["build"]) > 0.0:
		return "Kosten laufen nach Abbruch weiter"
	if ps.can_build(s.state, s.state.country("AUT"), "wind_offshore") == "":
		return "Offshore-Windpark in Österreich erlaubt"
	if ps.can_build(s.state, c, "chip_fab") != "":
		return "Chipfabrik nicht erlaubt"
	return ""


## Chipfabrik stärkt die Elektronikbranche
func test_factory() -> String:
	var a := _sim()
	var b := _sim()
	var cb := b.state.country("DEU")
	ProjectSystem.new(b.defs).start(b.state, cb, "chip_fab")
	a.advance_days(365 * 5)
	b.advance_days(365 * 5)
	var xa := float(a.state.country("DEU").sectors["electronics"]["exports"])
	var xb := float(cb.sectors["electronics"]["exports"])
	print("    Chipfabrik: Elektronik-Exporte %+.1f %%" % ((xb / xa - 1.0) * 100.0))
	if xb <= xa:
		return "Elektronik nicht gestärkt"
	return ""
