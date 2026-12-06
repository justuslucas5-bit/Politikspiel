extends RefCounted
## Schritt 3: Vorschau auf Maßnahmen (kurz, mittel, lang) mit Unsicherheit.


## Die Vorschau entspricht dem, was tatsächlich passiert, wenn man die Maßnahme beschließt und sonst nichts tut
func test_preview_matches_reality() -> String:
	var defs := Definitions.load_all()
	var a := Simulation.new_game(defs, "DEU")
	var b := Simulation.new_game(defs, "DEU")
	a.advance_days(40)
	b.advance_days(40)
	var c := b.state.country("DEU")
	var cmd := SetTaxCommand.new("DEU", "vat", float(c.taxes["vat"]) + 0.03)
	var res := PolicyPreview.new(defs, b.state, "DEU", [cmd], "tax").compute()
	cmd.execute(b.state, defs)
	for sim in [a, b]:
		var m: int = sim.state.date.month_index() + 24
		while sim.state.date.month_index() < m:
			sim.advance_day()
	var real_gdp := (b.state.country("DEU").gdp_real / a.state.country("DEU").gdp_real - 1.0) * 100.0
	var prev_gdp := float(res[1]["gdp"][0])
	# Die Vorschau rechnet nur einen Ausschnitt der Welt (eigenes Land, Partner, große Mächte):
	# kleine Abweichung erlaubt
	if absf(real_gdp - prev_gdp) > maxf(0.02, 0.12 * absf(real_gdp)):
		return "Vorschau %+.2f %% BIP, tatsächlich %+.2f %%" % [prev_gdp, real_gdp]
	# Plausibilität: Mehrwertsteuer rauf senkt kurzfristig das BIP, erhöht die Inflation und senkt das Defizit
	if float(res[0]["gdp"][0]) >= 0.0 or float(res[0]["inflation"][0]) <= 0.3 or float(res[0]["deficit"][0]) >= 0.0:
		return "Mehrwertsteuer-Vorschau unplausibel: %s" % str(res[0])
	# Unsicherheit wächst mit dem Horizont
	var u := [float(res[0]["debt"][1]) / maxf(0.001, absf(float(res[0]["debt"][0]))),
		float(res[2]["debt"][1]) / maxf(0.001, absf(float(res[2]["debt"][0])))]
	if u[1] <= u[0]:
		return "Unsicherheit wächst nicht mit dem Horizont"
	print("    MwSt +3 Pp.: BIP kurz %+.2f, mittel %+.2f, lang %+.2f %%; Inflation kurz %+.1f Pp.; Vorschau trifft Realität (%+.2f %%)" % [
		float(res[0]["gdp"][0]), prev_gdp, float(res[2]["gdp"][0]), float(res[0]["inflation"][0]), real_gdp])
	return ""


## Die Vorschau verändert das laufende Spiel nicht
func test_preview_leaves_game_untouched() -> String:
	var defs := Definitions.load_all()
	var sim := Simulation.new_game(defs, "DEU")
	sim.advance_days(40)
	var before := JSON.stringify(sim.state.to_dict())
	PolicyPreview.new(defs, sim.state, "DEU", [{"law": "transaction_tax", "level": 1}], "law").compute()
	if JSON.stringify(sim.state.to_dict()) != before:
		return "Spielstand nach der Vorschau verändert"
	return ""
