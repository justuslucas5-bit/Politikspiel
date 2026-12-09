extends RefCounted
## Überarbeitung 09.12.2026: Lohnbildung, Produktivitätsgrenze, Einkommensteuer, kalte Progression,
## Rentenanpassung, BIP-Anteile.


## Konsum + Staat + Investitionen + Exporte − Importe ergeben (bis auf Lager und Statistik) das BIP,
## und die Investitionsquote bleibt in einem realistischen Rahmen.
func test_gdp_shares_add_up() -> String:
	# Der Rest (Lager, Abgleich zwischen Haushaltsstatistik und Volkswirtschaftlicher Gesamtrechnung) ist
	# beim Start geeicht und darf sich nicht aufbauen.
	var sim := Simulation.new_game(Definitions.load_all(), "DEU")
	var c := sim.state.country("DEU")
	var rest := func() -> float: return (c.gdp - c.consumption - c.government - c.investment - c.exports + c.imports) / c.gdp
	var r0: float = rest.call()
	sim.advance_days(365 * 3)
	var r1: float = rest.call()
	print("    Rest (Lager und Abgleich) Start %.1f %%, nach 3 Jahren %.1f %% des BIP, Investitionsquote %.1f %%" % [r0 * 100.0, r1 * 100.0, c.investment / c.gdp * 100.0])
	if absf(r1 - r0) > 0.02:
		return "BIP-Anteile driften um %.1f Punkte" % ((r1 - r0) * 100.0)
	if c.investment / c.gdp > 0.27 or c.investment / c.gdp < 0.15:
		return "Investitionsquote unrealistisch: %.1f %%" % (c.investment / c.gdp * 100.0)
	return ""


## Produktivitätsgewinne durch Politik haben abnehmende Erträge und überschreiten nie die Grenze.
func test_tfp_policy_limit() -> String:
	var sim := Simulation.new_game(Definitions.load_all(), "DEU")
	var c := sim.state.country("DEU")
	c.mods["tfp"] = 5.0   # absurd viel: 5 Punkte Produktivitätswachstum pro Jahr
	var e := sim.economy
	for i in 12 * 30:
		e._policy_tfp(c)
	var boost := float(c.calib["tfp_boost"])
	print("    nach 30 Jahren mit +5 Pp./Jahr: Vorsprung %.1f %%" % (boost * 100.0))
	if boost > EconomySystem.TFP_POLICY_LIMIT + 0.001:
		return "Produktivitätsvorsprung über der Grenze: %.3f" % boost
	if boost < 0.15:
		return "Grenze wird nicht annähernd erreicht"
	return ""


## Einkommensteuer: Ausweichen mit Elastizität 0,25. Einnahmen steigen bei 70 % Satz kaum noch, bei 85 % sinken sie.
func test_income_tax_laffer() -> String:
	var sim := Simulation.new_game(Definitions.load_all(), "DEU")
	var c := sim.state.country("DEU")
	var e := sim.economy
	var parts := e._spending_parts(c, c.gdp)
	var rev := {}
	for t in [0.3, 0.5, 0.6, 0.7, 0.85]:   # Durchschnittssatz; dazu kommen die Sozialbeiträge
		c.taxes["income"] = t
		rev[t] = float(e._income_flows(c, c.gdp, parts)["income_tax"])
	print("    Einkommensteuer bei 30/50/60/70/85 %%: %.0f / %.0f / %.0f / %.0f / %.0f Mrd." % [rev[0.3], rev[0.5], rev[0.6], rev[0.7], rev[0.85]])
	if rev[0.5] <= rev[0.3]:
		return "Höherer Satz bringt im normalen Bereich nicht mehr ein"
	if rev[0.85] >= rev[0.7]:
		return "Kein Ertragsmaximum: 85 % bringt mehr als 70 %"
	return ""


## Knapper Arbeitsmarkt lässt die Lohnquote steigen; dann steigen Lohnstückkosten und Arbeitslosigkeit.
func test_wage_phillips() -> String:
	var sim := Simulation.new_game(Definitions.load_all(), "DEU")
	var c := sim.state.country("DEU")
	c.unemployment = c.natural_unemployment - 2.0
	for i in 12:
		sim.economy._update_wages(c)
	var gap := float(c.calib["ws_gap"])
	print("    Arbeitslosigkeit 2 Pp. unter dem Gleichgewicht: Lohnquote nach 1 Jahr %+.2f Pp." % (gap * 100.0))
	if gap <= 0.002:
		return "Lohnquote steigt bei knappem Arbeitsmarkt nicht"
	return ""


## Ohne Inflationsausgleich steigt die Steuerlast (kalte Progression); Rente nach Preisen senkt das Rentenniveau.
func test_new_laws_indexation() -> String:
	var defs := Definitions.load_all()
	var sim := Simulation.new_game(defs, "DEU")
	sim.state.world["skip_votes"] = true
	var c := sim.state.country("DEU")
	sim.politics.apply_law(sim.state, c, "tax_indexation", 0)
	sim.politics.apply_law(sim.state, c, "pension_indexation", 2)
	sim.advance_days(365 * 2)
	var creep := float(c.calib.get("creep", 1.0))
	var pen := float(c.social.get("pen_index", 1.0))
	print("    nach 2 Jahren: Steuerlast ×%.3f, Rentenniveau ×%.3f" % [creep, pen])
	if creep <= 1.01:
		return "Keine kalte Progression ohne Inflationsausgleich"
	if pen >= 1.0:
		return "Rente nach Preisen senkt das Rentenniveau nicht"
	return ""
