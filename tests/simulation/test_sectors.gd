extends RefCounted
## Fundament: 16 Branchen mit Lieferverflechtung, Einkommensgruppen, Preise, Kennzahlen.


func _pair() -> Array:
	var defs := Definitions.load_all()
	var a := Simulation.new_game(defs, "DEU")
	var b := Simulation.new_game(defs, "DEU")
	a.advance_days(62)
	b.advance_days(62)
	return [a, b]


func test_sectors_add_up_to_gdp() -> String:
	var sim := Simulation.new_game(Definitions.load_all(), "DEU")
	sim.advance_days(400)
	for id in sim.state.country_ids:
		var c := sim.state.country(id)
		var va := 0.0
		var emp := 0.0
		var exp := 0.0
		for sid in c.sectors:
			va += float(c.sectors[sid]["va"])
			emp += float(c.sectors[sid]["employment"])
			exp += float(c.sectors[sid]["exports"])
		if c.sectors.size() != 16:
			return "%s hat %d Branchen" % [id, c.sectors.size()]
		if absf(va / c.gdp - 1.0) > 0.001:
			return "%s: Wertschöpfung %.0f ≠ BIP %.0f" % [id, va, c.gdp]
		if absf(exp / c.exports - 1.0) > 0.001:
			return "%s: Branchenexporte %.0f ≠ Exporte %.0f" % [id, exp, c.exports]
		# Europa exakt; übrige Welt mit kleiner Toleranz (Länder mit hoher Inflation verschieben die
		# Arbeitslosigkeit zwischen Branchenrechnung und Monatskennzahlen um Bruchteile eines Prozents)
		var tol := 0.001 if id in ["DEU", "FRA", "ITA", "ESP", "POL", "NLD", "BEL", "AUT", "CHE", "CZE", "DNK", "GBR"] else 0.005
		if absf(emp / float(c.indicators["employed"]) - 1.0) > tol:
			return "%s: Beschäftigte der Branchen passen nicht" % id
	return ""


## Autoexporte -30 %: Zulieferer, Arbeitsmarkt und Steuern leiden mit.
func test_auto_crisis_spreads_to_suppliers() -> String:
	var p := _pair()
	var a: Simulation = p[0]
	var b: Simulation = p[1]
	a.state.country("DEU").shocks["automotive"] = -0.3
	a.advance_days(240)
	b.advance_days(240)
	var ca := a.state.country("DEU")
	var cb := b.state.country("DEU")
	var steel := float(ca.sectors["steel"]["va"]) / float(cb.sectors["steel"]["va"]) - 1.0
	var elec := float(ca.sectors["electronics"]["va"]) / float(cb.sectors["electronics"]["va"]) - 1.0
	var pharma := float(ca.sectors["pharma"]["va"]) / float(cb.sectors["pharma"]["va"]) - 1.0
	print("    Autokrise nach 8 Monaten: Stahl %+.1f %%, Elektronik %+.1f %%, Pharma %+.1f %%, Arbeitslosigkeit %.1f statt %.1f %%, Einnahmen %+.0f Mrd, Insolvenzen %.0f statt %.0f" % [
		steel * 100, elec * 100, pharma * 100, ca.unemployment, cb.unemployment, ca.total_revenue - cb.total_revenue,
		float(ca.indicators["insolvencies"]), float(cb.indicators["insolvencies"])])
	if steel > -0.03 or elec > -0.03:
		return "Zulieferer kaum betroffen"
	if steel > pharma or elec > pharma:
		return "Zulieferer nicht stärker betroffen als unbeteiligte Branchen"
	if ca.unemployment <= cb.unemployment + 0.3:
		return "Arbeitslosigkeit steigt kaum"
	if ca.total_revenue >= cb.total_revenue:
		return "Steuereinnahmen sinken nicht"
	if float(ca.indicators["insolvencies"]) <= float(cb.indicators["insolvencies"]):
		return "Keine zusätzlichen Insolvenzen"
	return ""


## Energiepreisschock: Inflation steigt, Geringverdiener trifft es stärker, energieintensive Branchen leiden.
func test_energy_shock() -> String:
	var p := _pair()
	var a: Simulation = p[0]
	var b: Simulation = p[1]
	a.state.world["energy_shock"] = 1.0
	a.advance_days(300)
	b.advance_days(300)
	var ca := a.state.country("DEU")
	var cb := b.state.country("DEU")
	var hh: Array = ca.indicators["households"]
	var low := float(hh[0]["inflation"])
	var high := float(hh[4]["inflation"])
	print("    Energieschock: Inflation %.1f statt %.1f %%, Geringverdiener %.1f %%, Vermögende %.1f %%, Marge Stahl %.1f statt %.1f %%" % [
		ca.inflation, cb.inflation, low, high, float(ca.sectors["steel"]["margin"]) * 100, float(cb.sectors["steel"]["margin"]) * 100])
	if ca.inflation < cb.inflation + 2.0:
		return "Energieschock treibt die Inflation kaum"
	if low <= high:
		return "Geringverdiener nicht stärker betroffen"
	if float(ca.sectors["steel"]["margin"]) >= float(cb.sectors["steel"]["margin"]):
		return "Energieintensive Industrie verliert keine Marge"
	if ca.gdp_real >= cb.gdp_real:
		return "Energieschock kostet keine Wirtschaftsleistung"
	return ""


## Rezession: Steuereinnahmen sinken, Sozialausgaben steigen automatisch.
func test_recession_automatic_stabilizers() -> String:
	var p := _pair()
	var a: Simulation = p[0]
	var b: Simulation = p[1]
	for sid in ["automotive", "machinery", "chemicals", "electronics"]:
		a.state.country("DEU").shocks[sid] = -0.35
	a.advance_days(365)
	b.advance_days(365)
	var ca := a.state.country("DEU")
	var cb := b.state.country("DEU")
	print("    Exporteinbruch: Wachstum %.1f %%, Einnahmen %+.0f Mrd, Sozialausgaben %+.0f Mrd, Defizit %.1f statt %.1f %%" % [
		ca.growth, ca.total_revenue - cb.total_revenue, float(ca.spending["social"]) - float(cb.spending["social"]),
		ca.deficit_pct(), cb.deficit_pct()])
	if ca.total_revenue >= cb.total_revenue:
		return "Einnahmen sinken nicht"
	if float(ca.spending["social"]) <= float(cb.spending["social"]):
		return "Sozialausgaben steigen nicht"
	if ca.deficit_pct() <= cb.deficit_pct():
		return "Defizit steigt nicht"
	return ""
