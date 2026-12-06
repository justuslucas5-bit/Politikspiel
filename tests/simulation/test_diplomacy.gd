extends RefCounted
## Schritt 5: Außenhandel, Diplomatie und Krieg mit Folgen für die Wirtschaft.


func _pair(player: String = "DEU") -> Array:
	var defs := Definitions.load_all()
	var a := Simulation.new_game(defs, player)
	var b := Simulation.new_game(defs, player)
	for sim in [a, b]:
		sim.state.world["skip_votes"] = true
		sim.advance_days(31)
	return [a, b]


func _va(c: CountryState, sid: String) -> float:
	return float(c.sectors[sid]["va"])


## Start: EU und NATO aus den Daten, Beziehungen in EU und NATO besser als außerhalb
func test_start_relations() -> String:
	var sim := Simulation.new_game(Definitions.load_all(), "DEU")
	if not DiplomacySystem.in_org(sim.state, "EU", "FRA") or DiplomacySystem.in_org(sim.state, "EU", "GBR"):
		return "EU-Mitglieder falsch"
	var eu := DiplomacySystem.relation(sim.state, "DEU", "FRA")
	var out := DiplomacySystem.relation(sim.state, "DEU", "CHE")
	print("    Beziehung DEU-FRA %.0f, DEU-CHE %.0f, DEU-GBR %.0f" % [eu, out, DiplomacySystem.relation(sim.state, "DEU", "GBR")])
	if eu <= out:
		return "EU-Partner sollten sich näher stehen als Nicht-Mitglieder"
	return ""


## Ein Embargo kostet beide Seiten Exporte und Wachstum. Das Ziel antwortet mit Gegensanktionen.
func test_sanctions_cut_trade() -> String:
	var p := _pair("DEU")
	var a: Simulation = p[0]
	var b: Simulation = p[1]
	if not a.issue(SetSanctionCommand.new("DEU", "GBR", 3)):
		return "Embargo wurde abgelehnt"
	a.advance_days(92)
	b.advance_days(92)
	var ga := a.state.country("GBR")
	var gb := b.state.country("GBR")
	var da := a.state.country("DEU")
	var db := b.state.country("DEU")
	print("    Embargo DEU gegen GBR nach 3 Monaten: Exporte GBR %+.1f %%, DEU %+.1f %%, BIP GBR %+.2f %%, DEU %+.2f %%, Inflation GBR %.1f / %.1f" % [
		(ga.exports / gb.exports - 1) * 100, (da.exports / db.exports - 1) * 100, (ga.gdp_real / gb.gdp_real - 1) * 100,
		(da.gdp_real / db.gdp_real - 1) * 100, ga.inflation, gb.inflation])
	if ga.exports >= gb.exports * 0.98 or da.exports >= db.exports:
		return "Exporte sinken nicht"
	if ga.gdp_real >= gb.gdp_real or da.gdp_real >= db.gdp_real:
		return "Embargo kostet kein Wachstum"
	if DiplomacySystem.sanction(a.state, "GBR", "DEU") < 1:
		return "Keine Gegensanktion"
	if DiplomacySystem.relation(a.state, "DEU", "GBR") >= DiplomacySystem.relation(b.state, "DEU", "GBR"):
		return "Beziehung leidet nicht"
	# Innerhalb der EU nur gezielte Sanktionen
	if SetSanctionCommand.new("DEU", "FRA", 3).validate(a.state, a.defs) == "":
		return "Embargo gegen EU-Partner sollte nicht gehen"
	return ""


## Krieg: Einsatzkosten, Zerstörung, Flüchtlinge, teure Energie, Rüstungsaufträge bei Freunden
func test_war_economy() -> String:
	var p := _pair("NLD")
	var a: Simulation = p[0]
	var b: Simulation = p[1]
	a.military.declare_war(a.state, "DEU", "FRA")
	a.advance_days(183)
	b.advance_days(183)
	var fa := a.state.country("FRA")
	var fb := b.state.country("FRA")
	var na := a.state.country("NLD")
	var nb := b.state.country("NLD")
	var refugees := 0.0
	for id in a.state.country_ids:
		refugees += DiplomacySystem.refugees_total(a.state.country(id))
	print("    Krieg DEU-FRA, 6 Monate: Kriegskosten FRA %.0f Mrd, Schäden FRA %.0f / DEU %.0f Mrd, Flüchtlinge %.2f Mio, Energie %.2f, Rüstung NLD %+.0f %%, Exporte FRA %+.1f %%" % [
		float(fa.spending.get("war", 0.0)), float(fa.diplomacy["damage"]), float(a.state.country("DEU").diplomacy["damage"]),
		refugees, float(a.state.world["energy_price"]), (_va(na, "defense") / _va(nb, "defense") - 1) * 100, (fa.exports / fb.exports - 1) * 100])
	if not a.state.at_war("DEU", "FRA"):
		return "Krieg ist schon vorbei"
	if float(fa.spending.get("war", 0.0)) <= 0.0:
		return "Krieg kostet nichts"
	if float(fa.diplomacy["damage"]) + float(a.state.country("DEU").diplomacy["damage"]) <= 0.0:
		return "Keine Zerstörung"
	if float(a.state.world["energy_price"]) <= float(b.state.world["energy_price"]) + 0.03:
		return "Energie wird nicht teurer"
	if _va(na, "defense") <= _va(nb, "defense") * 1.05:
		return "Rüstungsbranche neutraler Länder profitiert nicht"
	if fa.exports >= fb.exports * 0.95:
		return "Handel zwischen Kriegsgegnern läuft weiter"
	if float(fa.spending.get("war", 0.0)) > 0.0 and _va(fa, "defense") / fa.gdp <= _va(fb, "defense") / fb.gdp:
		return "Rüstungsbranche im Krieg wächst nicht"
	return ""


## Flüchtlinge: kosten Geld, verteuern Mieten und finden nach und nach Arbeit
func test_refugees() -> String:
	var p := _pair("NLD")
	var a: Simulation = p[0]
	var b: Simulation = p[1]
	var c := a.state.country("NLD")
	c.diplomacy["refugees"]["XXX"] = [0.5, 0.0]
	a.advance_days(62)
	b.advance_days(62)
	var cost := float(c.spending.get("refugees", 0.0))
	var labor0 := c.mod("labor")
	a.advance_days(730)
	b.advance_days(730)
	var e: Array = c.diplomacy["refugees"]["XXX"]
	print("    0,5 Mio Flüchtlinge in NLD: Kosten %.1f Mrd/Jahr, nach 2 Jahren in Arbeit %.0f %%, Mieten %.1f / %.1f" % [
		cost, float(e[1]) / (float(e[0]) + float(e[1])) * 100, float(c.prices["housing"]) * 100, float(b.state.country("NLD").prices["housing"]) * 100])
	if cost < 3.0 or cost > 15.0:
		return "Kosten unplausibel: %.1f Mrd" % cost
	if float(e[1]) < float(e[0]):
		return "Integration zu langsam"
	if c.mod("labor") <= labor0:
		return "Flüchtlinge kommen nicht auf den Arbeitsmarkt"
	if float(c.prices["housing"]) <= float(b.state.country("NLD").prices["housing"]):
		return "Mieten steigen nicht"
	return ""


## Mobilmachung zieht Arbeitskräfte aus Bau, Logistik und Industrie ab
func test_mobilization_pulls_workers() -> String:
	var p := _pair("DEU")
	var a: Simulation = p[0]
	var b: Simulation = p[1]
	a.issue(MobilizationCommand.new("DEU", 2))
	a.advance_days(92)
	b.advance_days(92)
	var ca := a.state.country("DEU")
	var cb := b.state.country("DEU")
	var emp := func(c: CountryState) -> float:
		var t := 0.0
		for s in c.sectors.values():
			t += float(s["employment"])
		return t
	var constr := (float(ca.sectors["construction"]["employment"]) / float(cb.sectors["construction"]["employment"]) - 1) * 100
	var it := (float(ca.sectors["it"]["employment"]) / float(cb.sectors["it"]["employment"]) - 1) * 100
	print("    Generalmobilmachung: eingezogen %.0f Tsd, Beschäftigte %+.1f %%, Bau %+.1f %%, IT %+.1f %%" % [
		float(ca.military["drafted"]) / 1000.0, (emp.call(ca) / emp.call(cb) - 1) * 100, constr, it])
	if emp.call(ca) >= emp.call(cb):
		return "Mobilmachung kostet keine Arbeitskräfte"
	if constr >= it:
		return "Bau sollte stärker leiden als IT"
	return ""


## Nach dem Krieg: Wiederaufbau kostet den Staat Geld und bringt dem Bau Aufträge
func test_reconstruction() -> String:
	var p := _pair("DEU")
	var a: Simulation = p[0]
	var b: Simulation = p[1]
	var c := a.state.country("DEU")
	c.diplomacy["damage"] = c.capital * 0.05
	c.capital *= 0.95
	a.advance_days(365)
	b.advance_days(365)
	var cb := b.state.country("DEU")
	var share_a := _va(c, "construction") / c.gdp
	var share_b := _va(cb, "construction") / cb.gdp
	print("    Wiederaufbau nach 5 %% Zerstörung: Staat zahlt %.0f Mrd/Jahr, Bauanteil am BIP %.2f %% statt %.2f %%, Schäden übrig %.0f %%" % [
		float(c.spending.get("rebuild", 0.0)), share_a * 100, share_b * 100, float(c.diplomacy["damage"]) / (c.capital / 0.95 * 0.05) * 100])
	if float(c.spending.get("rebuild", 0.0)) <= 0.0:
		return "Kein Wiederaufbau im Haushalt"
	if share_a <= share_b * 1.02:
		return "Bau profitiert nicht vom Wiederaufbau"
	return ""


## Verträge: Handelsabkommen mit gutem Partner klappt, Beistandspakt braucht sehr gute Beziehungen
func test_treaties() -> String:
	var sim := Simulation.new_game(Definitions.load_all(), "DEU")
	if not sim.issue(TreatyCommand.new("DEU", "CHE", "trade")):
		return "Handelsabkommen mit der Schweiz abgelehnt"
	if TreatyCommand.new("DEU", "FRA", "trade").validate(sim.state, sim.defs) == "":
		return "Handelsabkommen innerhalb der EU sollte unnötig sein"
	var err := TreatyCommand.new("DEU", "CHE", "alliance").validate(sim.state, sim.defs)
	if err == "":
		return "Die neutrale Schweiz schließt keinen Beistandspakt"
	print("    Beistandspakt mit der Schweiz: " + err)
	var before := DiplomacySystem.relation(sim.state, "DEU", "POL")
	sim.issue(StateVisitCommand.new("DEU", "POL"))
	sim.advance_days(62)
	if DiplomacySystem.relation(sim.state, "DEU", "POL") <= before:
		return "Staatsbesuch hilft nicht"
	if sim.issue(StateVisitCommand.new("DEU", "POL")):
		return "Zweiter Besuch kurz danach sollte nicht gehen"
	return ""


## Beistandspakt: Wird ein Partner angegriffen, tritt der Verbündete in den Krieg ein
func test_alliance_call() -> String:
	var sim := Simulation.new_game(Definitions.load_all(), "NLD")
	DiplomacySystem.data(sim.state)["treaties"].append({"type": "alliance", "a": "DEU", "b": "POL", "since": 0})
	sim.military.declare_war(sim.state, "FRA", "DEU")
	sim.advance_days(35)
	if not sim.state.at_war("POL", "FRA"):
		return "Polen hilft seinem Verbündeten nicht"
	if sim.state.at_war("CHE", "FRA"):
		return "Die neutrale Schweiz sollte nicht eingreifen"
	return ""


## Speichern und Laden behält Sanktionen, Verträge und Flüchtlinge
func test_save_roundtrip() -> String:
	var defs := Definitions.load_all()
	var sim := Simulation.new_game(defs, "DEU")
	sim.issue(SetSanctionCommand.new("DEU", "GBR", 2))
	sim.state.country("NLD").diplomacy["refugees"]["DEU"] = [0.1, 0.0]
	var st := GameState.from_dict(sim.state.to_dict())
	if DiplomacySystem.sanction(st, "DEU", "GBR") != 2:
		return "Sanktion verloren"
	if DiplomacySystem.refugees_total(st.country("NLD")) < 0.09:
		return "Flüchtlinge verloren"
	return ""
