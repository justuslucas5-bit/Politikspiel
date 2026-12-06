extends RefCounted
## Tests für Datum, Daten, Befehle und Speichern.
## Jede test_-Funktion gibt "" zurück, wenn alles stimmt, sonst eine Fehlerbeschreibung.


func test_date_advance() -> String:
	var d := GameDate.new(2025, 12, 31)
	var flags := d.advance()
	if d.year != 2026 or d.month != 1 or d.day != 1:
		return "Jahreswechsel falsch: %s" % d.format_long()
	if not (flags & GameDate.NEW_MONTH and flags & GameDate.NEW_YEAR):
		return "Flags falsch"
	var leap := GameDate.new(2028, 2, 28)
	leap.advance()
	if leap.day != 29:
		return "Schaltjahr nicht erkannt"
	return ""


func test_definitions_load() -> String:
	var defs := Definitions.load_all()
	if defs.countries.size() < 180:
		return "Erwartet die ganze Welt (mind. 180 Länder), gefunden %d" % defs.countries.size()
	for id in ["DEU", "USA", "CHN", "BRA", "IND", "JPN", "NGA", "AUS"]:
		if not defs.countries.has(id) or not defs.politics.has(id) or not defs.forces.has(id):
			return "Land %s fehlt oder ist unvollständig" % id
	if defs.province_count() < 100:
		return "Zu wenige Provinzen: %d" % defs.province_count()
	for p in defs.map["provinces"]:
		if not defs.countries.has(p["country"]):
			return "Provinz %s gehört zu unbekanntem Land %s" % [p["name"], p["country"]]
	return ""


func test_new_game_matches_start_values() -> String:
	var defs := Definitions.load_all()
	var sim := Simulation.new_game(defs, "DEU")
	for id in sim.state.country_ids:
		var c := sim.state.country(id)
		var src: Dictionary = defs.countries[id]
		if absf(c.deficit_pct() - float(src["deficit_pct_gdp"])) > 0.05:
			return "%s: Defizit %.2f statt %.2f" % [id, c.deficit_pct(), src["deficit_pct_gdp"]]
		if absf(c.approval - float(src["start_approval"])) > 0.5:
			return "%s: Zustimmung %.1f statt %.1f" % [id, c.approval, src["start_approval"]]
	return ""


func test_first_month_is_stable() -> String:
	var defs := Definitions.load_all()
	var sim := Simulation.new_game(defs, "DEU")
	var before := sim.state.country("DEU").gdp
	sim.advance_days(31)
	var after := sim.state.country("DEU").gdp
	var change := (after / before - 1.0) * 100.0
	if absf(change) > 1.0:
		return "BIP springt im ersten Monat um %.2f %%" % change
	return ""


func test_command_validation() -> String:
	var defs := Definitions.load_all()
	var sim := Simulation.new_game(defs, "DEU")
	if sim.issue(SetTaxCommand.new("DEU", "vat", 0.9)):
		return "Mehrwertsteuer 90 % wurde angenommen"
	if not sim.issue(SetTaxCommand.new("DEU", "vat", 0.21)):
		return "Gültiger Befehl abgelehnt"
	if absf(sim.state.country("DEU").taxes["vat"] - 0.21) > 0.0001:
		return "Steuersatz nicht übernommen"
	if sim.issue(SetBudgetCommand.new("DEU", "defense", 50.0)):
		return "Verteidigung 50 % angenommen"
	return ""


func test_save_and_load_continue_identically() -> String:
	var defs := Definitions.load_all()
	var a := Simulation.new_game(defs, "FRA")
	a.issue(SetTaxCommand.new("FRA", "corporate", 0.30))
	a.advance_days(200)
	if SaveSystem.save(a.state, "test_roundtrip") != OK:
		return "Speichern fehlgeschlagen"
	var loaded := SaveSystem.load_state("test_roundtrip")
	SaveSystem.delete("test_roundtrip")
	if loaded == null:
		return "Laden fehlgeschlagen"
	var b := Simulation.new(defs, loaded)
	a.advance_days(400)
	b.advance_days(400)
	for id in a.state.country_ids:
		var ca := a.state.country(id)
		var cb := b.state.country(id)
		if absf(ca.gdp - cb.gdp) > 0.0001 or absf(ca.approval - cb.approval) > 0.0001:
			return "%s weicht nach dem Laden ab: BIP %.4f / %.4f" % [id, ca.gdp, cb.gdp]
	if a.state.date.format_long() != b.state.date.format_long():
		return "Datum weicht ab"
	return ""
