extends RefCounted
## Gesetze mit vollem Wechselspiel und Regierungsprogramm zum Start.


func _pair() -> Array:
	var defs := Definitions.load_all()
	var a := Simulation.new_game(defs, "DEU")
	var b := Simulation.new_game(defs, "DEU")
	for s in [a, b]:
		s.state.world["skip_votes"] = true
		s.advance_days(31)
	return [a, b]


## Mindestlohn hoch: Geringverdiener gewinnen Kaufkraft, Unternehmen tragen Kosten
func test_min_wage_tradeoff() -> String:
	var p := _pair()
	var a: Simulation = p[0]
	var b: Simulation = p[1]
	ChangeLawCommand.new("DEU", "min_wage", 3, true).execute(a.state, a.defs)
	a.advance_days(730)
	b.advance_days(730)
	var ca := a.state.country("DEU")
	var cb := b.state.country("DEU")
	var poor := float(ca.indicators["households"][0]["income_month"]) / float(cb.indicators["households"][0]["income_month"]) - 1.0
	print("    Mindestlohn hoch nach 2 Jahren: Geringverdiener %+.1f %%, Konsum %+.2f %%, Gewinne %+.1f %%, Investitionen %+.1f %%, Arbeitslosigkeit %+.2f" % [
		poor * 100, (ca.consumption / cb.consumption - 1) * 100, (ca.profits / cb.profits - 1) * 100,
		(ca.investment / cb.investment - 1) * 100, ca.unemployment - cb.unemployment])
	if poor < 0.02:
		return "Geringverdiener haben kaum mehr Geld"
	if ca.consumption <= cb.consumption:
		return "Mehr Kaufkraft erhöht den Konsum nicht"
	if ca.profits >= cb.profits:
		return "Unternehmen tragen keine Kosten"
	if ca.investment >= cb.investment:
		return "Investitionen reagieren nicht auf geringere Gewinne"
	if ca.unemployment <= cb.unemployment:
		return "Keine Wirkung auf Einstiegsjobs"
	return ""


## Mietendeckel senkt die Mieten, aber auch den Wohnungsbau
func test_rent_cap() -> String:
	var p := _pair()
	var a: Simulation = p[0]
	var b: Simulation = p[1]
	ChangeLawCommand.new("DEU", "housing", 2, true).execute(a.state, a.defs)
	a.advance_days(730)
	b.advance_days(730)
	var ca := a.state.country("DEU")
	var cb := b.state.country("DEU")
	if float(ca.prices["housing"]) >= float(cb.prices["housing"]):
		return "Mieten sinken nicht"
	if float(ca.sectors["construction"]["va"]) >= float(cb.sectors["construction"]["va"]):
		return "Bau leidet nicht"
	return ""


## Regierungsprogramm: wirtschaftsliberal senkt Steuern, Mindestlohn und Sozialleistungen, sozial umgekehrt
func test_start_programs() -> String:
	var defs := Definitions.load_all()
	var lib := Simulation.new_game(defs, "DEU")
	var soc := Simulation.new_game(defs, "DEU")
	var keep := Simulation.new_game(defs, "DEU")
	var cl := lib.state.country("DEU")
	var cs := soc.state.country("DEU")
	var ck := keep.state.country("DEU")
	var tax0 := float(cl.taxes["corporate"])
	if not lib.issue(StartProgramCommand.new("DEU", "liberal")) or not soc.issue(StartProgramCommand.new("DEU", "social")):
		return "Programm abgelehnt"
	if float(cl.taxes["corporate"]) >= tax0 or float(cs.taxes["corporate"]) <= tax0:
		return "Unternehmensteuer folgt der Ausrichtung nicht"
	if int(cl.politics["laws"]["min_wage"]) >= int(cs.politics["laws"]["min_wage"]):
		return "Mindestlohn folgt der Ausrichtung nicht"
	if float(cs.taxes["wealth"]) <= 0.0:
		return "Soziales Programm ohne Vermögensteuer"
	# Linke Partner sind mit einem wirtschaftsliberalen Programm unzufrieden
	var gov: Array = (ck.politics["government"] as Array).duplicate()
	lib.issue(FormGovernmentCommand.new("DEU", gov))
	keep.issue(FormGovernmentCommand.new("DEU", gov))
	var worst := 100.0
	var worst_k := 100.0
	for pid in gov:
		worst = minf(worst, float(cl.politics["mood"][pid]))
		worst_k = minf(worst_k, float(ck.politics["mood"][pid]))
	for s in [lib, soc, keep]:
		s.state.world["skip_votes"] = true
		s.advance_days(1095)
	var poor_l := float(cl.indicators["households"][0]["income_month"])
	var poor_s := float(cs.indicators["households"][0]["income_month"])
	print("    Nach 3 Jahren: Investitionen liberal %+.1f %% / sozial %+.1f %%, Geringverdiener %.0f / %.0f €, Gini %.1f / %.1f, Defizit %.1f / %.1f / %.1f %%, Klima %.0f statt %.0f" % [
		(cl.investment / ck.investment - 1) * 100, (cs.investment / ck.investment - 1) * 100, poor_l, poor_s, cl.gini, cs.gini,
		cl.deficit_pct(), cs.deficit_pct(), ck.deficit_pct(), worst, worst_k])
	if cl.investment <= cs.investment:
		return "Wirtschaftsliberales Programm bringt nicht mehr Investitionen"
	if poor_l >= poor_s:
		return "Soziales Programm hilft Geringverdienern nicht"
	if worst >= worst_k:
		return "Programm wirkt nicht aufs Koalitionsklima"
	return ""
