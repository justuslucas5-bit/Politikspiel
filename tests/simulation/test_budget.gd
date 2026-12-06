extends RefCounted
## Schritt 2 Haushalt: Steuern mit eigener Bemessungsgrundlage, Freibeträge, Verkehr und Pflege,
## Primärsaldo und Refinanzierung.


func _pair() -> Array:
	var defs := Definitions.load_all()
	var a := Simulation.new_game(defs, "DEU")
	var b := Simulation.new_game(defs, "DEU")
	a.advance_days(31)
	b.advance_days(31)
	return [a, b]


## Startwerte: echte Einnahmen 2023, echtes Defizit, Haushaltssumme unverändert
func test_start_revenues_match_data() -> String:
	var sim := Simulation.new_game(Definitions.load_all(), "DEU")
	for id in sim.state.country_ids:
		var c := sim.state.country(id)
		var data: Dictionary = sim.defs.tax_bases["countries"][id]["revenue_pct"]
		for t in TaxBases.IDS:
			var pct := float(c.revenue[t]) / c.gdp * 100.0
			if absf(pct - float(data[t])) > 0.02:
				return "%s %s: %.2f statt %.2f %% des BIP" % [id, t, pct, float(data[t])]
		var src: Dictionary = sim.defs.countries[id]
		if absf(c.deficit_pct() - float(src["deficit_pct_gdp"])) > 0.15:
			return "%s: Defizit %.2f statt %.2f %%" % [id, c.deficit_pct(), float(src["deficit_pct_gdp"])]
		var total := 0.0
		for item in c.budget:
			total += float(c.budget[item])
		var total0 := 0.0
		for item in src["budget_pct_gdp"]:
			total0 += float(src["budget_pct_gdp"][item])
		for item in ["environment", "economy_support"]:
			if not src["budget_pct_gdp"].has(item):
				total0 += float(c.budget[item])
		if absf(total - total0) > 0.01:
			return "%s: Haushaltssumme %.2f statt %.2f" % [id, total, total0]
		if float(c.budget["transport"]) <= 0.0 or float(c.budget["care"]) <= 0.0:
			return "%s: Verkehr oder Pflege fehlen" % id
	var de := sim.state.country("DEU")
	print("    DEU: Gewerbesteuer %s, Erbschaftsteuer %s, Grundsteuer %s; Verkehr %.2f %%, Pflege %.2f %% des BIP" % [
		Fmt.bn(de.revenue["trade"]), Fmt.bn(de.revenue["inheritance"]), Fmt.bn(de.revenue["property"]), de.budget["transport"], de.budget["care"]])
	return ""


## Vermögensteuer 1 % ab 2 Mio. €: bringt Geld, trifft fast nur die Reichsten, kostet etwas Investitionen.
## Niedrigerer Freibetrag bringt mehr.
func test_wealth_tax() -> String:
	var p := _pair()
	var a: Simulation = p[0]
	var b: Simulation = p[1]
	var c := b.state.country("DEU")
	c.politics["capital"] = 100.0
	var err := SetTaxCommand.new("DEU", "wealth", 0.0025).validate(b.state, b.defs)
	if err != "" and not err.contains("blockiert"):
		return "Erster Schritt abgelehnt: " + err
	c.taxes["wealth"] = 0.01
	c.allowances["wealth"] = 2000000.0
	a.advance_days(730)
	b.advance_days(730)
	var ca := a.state.country("DEU")
	var rev := float(c.revenue["wealth"])
	if rev < 10.0 or rev > 40.0:
		return "Einnahmen Vermögensteuer unplausibel: %s" % Fmt.bn(rev)
	var top := float(c.indicators["households"][4]["income_month"]) / float(ca.indicators["households"][4]["income_month"]) - 1.0
	var low := float(c.indicators["households"][0]["income_month"]) / float(ca.indicators["households"][0]["income_month"]) - 1.0
	if top > -0.01 or absf(low) > absf(top) * 0.3:
		return "Verteilung falsch: oben %+.1f %%, unten %+.1f %%" % [top * 100, low * 100]
	var inv := c.investment / ca.investment - 1.0
	if inv >= 0.0 or inv < -0.06:
		return "Investitionen %+.1f %% unplausibel" % [inv * 100]
	var r1 := float(TaxBases.revenues(c, c.gdp)["wealth"])
	c.allowances["wealth"] = 1000000.0
	var r2 := float(TaxBases.revenues(c, c.gdp)["wealth"])
	if r2 <= r1 * 1.2:
		return "Niedrigerer Freibetrag bringt kaum mehr (%s statt %s)" % [Fmt.bn(r2), Fmt.bn(r1)]
	print("    Vermögensteuer 1 %% ab 2 Mio.: %s/Jahr, Reichste %+.1f %%, Geringverdiener %+.1f %%, Investitionen %+.1f %%; ab 1 Mio.: %s" % [
		Fmt.bn(rev), top * 100, low * 100, inv * 100, Fmt.bn(r2)])
	return ""


## Grundfreibetrag +1.000 €: kostet etwa 8 Mrd., entlastet unten relativ stärker als oben
func test_income_allowance() -> String:
	var p := _pair()
	var a: Simulation = p[0]
	var b: Simulation = p[1]
	var c := b.state.country("DEU")
	c.politics["capital"] = 100.0
	var cmd := SetAllowanceCommand.new("DEU", "income", float(c.allowances["income"]) + 1000.0)
	var err := cmd.validate(b.state, b.defs)
	if err != "":
		return "Abgelehnt: " + err
	b.issue(cmd)
	a.advance_days(365)
	b.advance_days(365)
	var ca := a.state.country("DEU")
	var relief := TaxBases.income_relief(c)
	if relief < 5.0 or relief > 12.0:
		return "Entlastung %s unplausibel" % Fmt.bn(relief)
	var low := float(c.indicators["households"][0]["income_month"]) / float(ca.indicators["households"][0]["income_month"]) - 1.0
	var top := float(c.indicators["households"][4]["income_month"]) / float(ca.indicators["households"][4]["income_month"]) - 1.0
	if low <= top:
		return "Geringverdiener nicht stärker entlastet (%+.2f %% gegenüber %+.2f %%)" % [low * 100, top * 100]
	print("    Grundfreibetrag +1.000 €: %s weniger Einkommensteuer, Geringverdiener %+.2f %%, Reichste %+.2f %%" % [Fmt.bn(relief), low * 100, top * 100])
	return ""


## Grundsteuer rauf: mehr Einnahmen, Mieten steigen
func test_property_tax_raises_rents() -> String:
	var p := _pair()
	var a: Simulation = p[0]
	var b: Simulation = p[1]
	var c := b.state.country("DEU")
	c.taxes["property"] = float(c.taxes["property"]) + 0.002
	a.advance_days(730)
	b.advance_days(730)
	var ca := a.state.country("DEU")
	var rent := float(c.prices["rent"]) / float(ca.prices["rent"]) - 1.0
	var rev := float(c.revenue["property"]) - float(ca.revenue["property"])
	if rent < 0.01 or rev < 10.0:
		return "Grundsteuer +0,2 Pp.: Mieten %+.1f %%, Einnahmen %+.1f Mrd" % [rent * 100, rev]
	print("    Grundsteuer +0,2 Pp.: Einnahmen %+.0f Mrd, Mieten %+.1f %%" % [rev, rent * 100])
	return ""


## Primärsaldo, Neuverschuldung und Zins: Höhere Zinsen wirken über die Laufzeit nur langsam
func test_refinancing_rate_moves_slowly() -> String:
	var p := _pair()
	var a: Simulation = p[0]
	var b: Simulation = p[1]
	var c := b.state.country("DEU")
	var primary := c.total_revenue - (c.total_spending - float(c.spending["interest"]))
	if absf((c.deficit - float(c.spending["interest"])) + primary) > 0.01:
		return "Primärsaldo passt nicht zu Defizit und Zinsen"
	c.debt += 0.6 * c.gdp   # Bankenrettung: Schulden +60 % des BIP, Bonität sinkt, neue Anleihen werden teurer
	a.advance_days(365)
	b.advance_days(365)
	var ca := a.state.country("DEU")
	var new_gap := c.bond_yield - ca.bond_yield
	var avg_gap := c.avg_debt_rate - ca.avg_debt_rate
	if new_gap < 0.1:
		return "Schuldenschock erhöht Zins für neue Anleihen kaum (%+.2f Pp.)" % new_gap
	if avg_gap <= 0.0 or avg_gap > new_gap * 0.4:
		return "Durchschnittszins reagiert unplausibel: %+.2f Pp. bei %+.2f Pp. Marktzins" % [avg_gap, new_gap]
	print("    Nach 1 Jahr: neue Anleihen %+.2f Pp., Durchschnittszins %+.2f Pp. (Laufzeit %.1f Jahre), Zinsausgaben %+.1f Mrd" % [
		new_gap, avg_gap, float(c.calib["maturity"]), float(c.spending["interest"]) - float(ca.spending["interest"])])
	return ""


## Pflege und Verkehr wirken: mehr Pflege macht Rentner zufriedener
func test_care_and_transport_budget() -> String:
	var p := _pair()
	var a: Simulation = p[0]
	var b: Simulation = p[1]
	var c := b.state.country("DEU")
	c.budget["care"] = float(c.budget["care"]) * 1.5
	c.budget["transport"] = float(c.budget["transport"]) * 1.5
	a.advance_days(1095)
	b.advance_days(1095)
	var ca := a.state.country("DEU")
	var pens: float = float(c.groups["pensioners"]["satisfaction"]) - float(ca.groups["pensioners"]["satisfaction"])
	if pens <= 0.5:
		return "Rentner nicht zufriedener (%+.1f)" % pens
	if float(c.stocks["transport"]) <= 1.1:
		return "Verkehrsbestand wächst nicht"
	print("    Pflege und Verkehr +50 %%: Rentner %+.1f Punkte, Verkehrsbestand %.2f, Ausgaben %+.0f Mrd" % [
		pens, float(c.stocks["transport"]), c.total_spending - ca.total_spending])
	return ""
