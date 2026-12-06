extends RefCounted
## Sozialgesetze mit konkreten Stellschrauben und Finanzierung über die Finanzmärkte.


func _sim(player: String = "DEU") -> Simulation:
	return Simulation.new_game(Definitions.load_all(), player)


## Rente mit 70 statt 66: mehr Arbeitskräfte, weniger Rentner, kleineres Defizit, aber unbeliebt.
func test_retirement_age() -> String:
	var defs := Definitions.load_all()
	var a := Simulation.new_game(defs, "DEU")
	var b := Simulation.new_game(defs, "DEU")
	var ca := a.state.country("DEU")
	var cb := b.state.country("DEU")
	var delta := a.economy.social.cost_delta(ca, "retirement_age", 68.2)
	a.state.world["skip_votes"] = true   # Modelltest: ohne Abstimmung im Parlament
	SetSocialCommand.new("DEU", "retirement_age", 68.2).execute(a.state, defs)
	a.advance_days(365 * 5)
	b.advance_days(365 * 5)
	print("    Rentenalter +2 Jahre: Einsparung %s/Jahr, nach 5 Jahren Potenzial %+.2f %%, Rentner %.1f statt %.1f Mio., Defizit %.2f statt %.2f %%" % [
		Fmt.bn(-delta), (ca.potential_real / cb.potential_real - 1.0) * 100.0, float(ca.social["stats"]["pensioners"]),
		float(cb.social["stats"]["pensioners"]), ca.deficit_pct(), cb.deficit_pct()])
	if delta >= 0.0:
		return "Späteres Rentenalter spart nichts"
	if ca.potential_real <= cb.potential_real:
		return "Späteres Rentenalter erhöht das Potenzial nicht"
	if float(ca.social["stats"]["pensioners"]) >= float(cb.social["stats"]["pensioners"]):
		return "Nicht weniger Rentner"
	if ca.deficit_pct() >= cb.deficit_pct():
		return "Defizit nicht kleiner"
	if ca.groups["workers"]["satisfaction"] >= cb.groups["workers"]["satisfaction"]:
		return "Arbeitnehmer nicht unzufriedener"
	return ""


## Regelsatz +100 €: kostet einen realistischen Betrag, mehr Empfänger, längere Jobsuche.
func test_basic_rate() -> String:
	var defs := Definitions.load_all()
	var a := Simulation.new_game(defs, "DEU")
	var b := Simulation.new_game(defs, "DEU")
	var ca := a.state.country("DEU")
	var cb := b.state.country("DEU")
	var rate := float(ca.social["law"]["basic_rate"])
	var delta := a.economy.social.cost_delta(ca, "basic_rate", rate + 100.0)
	SetSocialCommand.new("DEU", "basic_rate", rate + 100.0).execute(a.state, defs)
	a.advance_days(365 * 2)
	b.advance_days(365 * 2)
	print("    Regelsatz +100 €: Mehrkosten %s/Jahr, Empfänger %.1f statt %.1f Mio., strukturelle Arbeitslosigkeit %.2f statt %.2f %%" % [
		Fmt.bn(delta), float(ca.social["stats"]["basic_people"]), float(cb.social["stats"]["basic_people"]),
		ca.natural_unemployment, cb.natural_unemployment])
	if delta < 4.0 or delta > 25.0:
		return "Unrealistische Kosten: %s" % Fmt.bn(delta)
	if float(ca.social["stats"]["basic_people"]) <= float(cb.social["stats"]["basic_people"]):
		return "Nicht mehr Empfänger"
	if ca.natural_unemployment <= cb.natural_unemployment:
		return "Kein Effekt auf die Arbeitssuche"
	if ca.groups["unemployed"]["satisfaction"] <= cb.groups["unemployed"]["satisfaction"]:
		return "Arbeitslose nicht zufriedener"
	return ""


## Sozial- und Rentenausgaben sind nicht mehr direkt einstellbar.
func test_social_budget_locked() -> String:
	var sim := _sim()
	var c := sim.state.country("DEU")
	c.politics["capital"] = 500.0
	if sim.issue(SetBudgetCommand.new("DEU", "pensions", float(c.budget["pensions"]) - 0.2)):
		return "Renten pauschal gekürzt, obwohl sie aus Gesetzen folgen"
	if sim.issue(SetSocialCommand.new("DEU", "retirement_age", 90.0)):
		return "Rentenalter 90 erlaubt"
	return ""


## Eine rein linke Regierung blockiert die Rente mit 68 nicht mehr, aber sie kostet Koalitionsklima.
func test_social_cuts_cost_coalition_mood() -> String:
	var sim := _sim()
	var c := sim.state.country("DEU")
	var p := c.politics
	var left := ""
	for pid in p["parties"]:
		if float(p["parties"][pid]["econ"]) < -0.4 and int(p["parties"][pid]["seats"]) > 0:
			left = pid
	if left == "":
		return "Keine linke Partei gefunden"
	p["government"] = [left]
	p["head"] = left
	p["support"] = []
	var age := float(c.social["law"]["retirement_age"])
	var conf := Coalition.social_conflicts(c, sim.economy.social, "retirement_age", age + 2.0)
	if conf.is_empty():
		return "Rente mit 68 kostet bei linker Regierung kein Koalitionsklima"
	print("    " + Coalition.conflict_text(c, conf))
	return ""


## 0 % Steuern: Die Märkte geben kein Geld mehr, es folgen Zwangskürzungen statt Boom.
func test_zero_taxes_financing_crisis() -> String:
	var sim := _sim()
	var c := sim.state.country("DEU")
	var start_approval := c.approval
	for t in c.taxes:
		c.taxes[t] = 0.0
	var max_growth := -100.0
	var closed_at := -1
	for m in 12:
		sim.advance_days(30)
		max_growth = maxf(max_growth, c.growth)
		if closed_at < 0 and not FinanceSystem.access_open(c):
			closed_at = m + 1
	print("    Alle Steuern 0 %%: Marktzugang verloren nach %d Monaten, Bonität %s, Kürzungen %.0f %%, Wachstum nach 1 Jahr %.1f %%, Zustimmung %.0f -> %.0f" % [
		closed_at, FinanceSystem.rating(c), float(c.finance["cut"]) * 100.0, c.growth, start_approval, c.approval])
	if closed_at < 0 or closed_at > 6:
		return "Kein Verlust des Marktzugangs"
	if float(c.finance["cut"]) < 0.3:
		return "Keine Zwangskürzungen"
	if c.growth > 0.0:
		return "Wirtschaft wächst trotz Finanzkrise"
	if max_growth > 8.0:
		return "Boom von %.1f %%" % max_growth
	if c.approval > start_approval - 10.0:
		return "Krise kostet kaum Zustimmung"
	return ""


## Länder mit eigener Währung drucken Geld, wenn niemand mehr leiht: Inflation.
func test_own_currency_prints_money() -> String:
	var sim := _sim("POL")
	var c := sim.state.country("POL")
	for t in c.taxes:
		c.taxes[t] = 0.0
	var max_infl := 0.0
	for m in 24:
		sim.advance_days(30)
		max_infl = maxf(max_infl, c.inflation)
	print("    Polen ohne Steuern: Gelddrucken %.1f %% des BIP, höchste Inflation %.0f %%" % [float(c.finance["monetized"]), max_infl])
	if max_infl < 15.0:
		return "Gelddrucken treibt die Inflation nicht"
	return ""


## Ohne Eingriffe bleiben alle Länder 5 Jahre an den Märkten finanzierbar.
func test_baseline_stays_financed() -> String:
	var sim := _sim()
	sim.advance_days(365 * 5)
	var out := []
	var closed := []
	for id in sim.state.country_ids:
		var c := sim.state.country(id)
		if not FinanceSystem.access_open(c):
			closed.append(id)
		if not id in ["DEU", "FRA", "ITA", "ESP", "POL", "NLD", "BEL", "AUT", "CHE", "CZE", "DNK", "GBR", "USA", "CHN", "JPN", "IND", "BRA", "CAN", "AUS", "KOR"]:
			continue
		out.append("%s %s" % [id, FinanceSystem.rating(c)])
		if not FinanceSystem.access_open(c):
			return "%s verliert ohne Eingriff den Marktzugang" % id
	# Übrige Welt: einzelne fragile Länder (Bürgerkrieg, Sanktionen) dürfen in die Krise rutschen
	print("    Ohne Marktzugang nach 5 Jahren: %s" % ", ".join(closed))
	if closed.size() > sim.state.country_ids.size() / 10:
		return "%d Länder verlieren den Marktzugang" % closed.size()
	print("    Bonität nach 5 Jahren: " + ", ".join(out))
	return ""
