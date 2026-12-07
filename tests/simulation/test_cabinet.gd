extends RefCounted
## Minister melden sich (CabinetTalk): passende Inhalte, nicht zu oft, und Sturz bei zu großen Widersprüchen.


func _sim() -> Simulation:
	var defs := Definitions.load_all()
	var sim := Simulation.new_game(defs, "DEU")
	sim.state.world["player_name"] = "Max Muster"
	sim.state.world["player_gender"] = "m"
	return sim


## Rechnet Monate weiter und sammelt alle Ministermeldungen
func _run(sim: Simulation, months: int, out: Array) -> void:
	for i in months:
		sim.advance_days(30)
		var q: Array = sim.state.world.get("cabinet_queue", [])
		out.append_array(q)
		q.clear()
		if sim.state.world.has("toppled"):
			return


func _topics(items: Array) -> Array:
	var t := []
	for it in items:
		t.append(String(it["topic"]))
	return t


## Ohne Eingriff: wenige Meldungen, keine Krise, kein Sturz
func test_quiet_without_decisions() -> String:
	var sim := _sim()
	var items := []
	_run(sim, 36, items)
	var st: Dictionary = sim.state.world["cabinet_talk"]
	print("    3 Jahre ohne Eingriff: %d Meldungen %s, Krise %.0f, Lebensqualität %.0f -> %.0f" % [
		items.size(), _topics(items), float(st["crisis"]), float(st["start"]["life"]), float(st["hist"][-1]["life"])])
	if sim.state.world.has("toppled"):
		return "Regierung ohne Grund gestürzt"
	if items.size() > 10:
		return "zu viele Meldungen (%d in 3 Jahren)" % items.size()
	return ""


## Riesiges Wohnungsbauprogramm auf Pump: Bauministerin lobt, Finanzminister warnt mit Zahlen
func test_homes_praise_and_deficit_warning() -> String:
	var sim := _sim()
	var c := sim.state.country("DEU")
	var items := []
	_run(sim, 4, items)
	var ps := ProjectSystem.new(sim.defs)
	for i in 12:
		ps.start(sim.state, c, "homes")
	# dazu deutlich mehr Ausgaben und weniger Steuern
	SetTaxCommand.new("DEU", "income", float(c.taxes["income"]) - 0.04).execute(sim.state, sim.defs)
	_run(sim, 24, items)
	var topics := _topics(items)
	for it in items:
		print("    [%s] %s (%s, %s, Stimme %s, Bild %s): %s" % [it["tone"], it["headline"], it["name"], it["office"], it["voice"], it["portrait"], it["text"]])
	if not topics.has("homes_start"):
		return "kein Lob für den Wohnungsbau"
	if not (topics.has("fin_deficit") or topics.has("fin_debt")):
		return "keine Warnung des Finanzministers (Defizit %.1f %%)" % c.deficit_pct()
	for it in items:
		if String(it["topic"]) == "homes_start" and not String(it["text"]).contains("Herr Bundeskanzler"):
			return "Anrede fehlt"
		if String(it["topic"]) == "fin_deficit" and not String(it["text"]).contains("%"):
			return "Finanzminister nennt keine Zahlen"
	return ""


## Staat ohne Einnahmen: erst Warnungen, dann Misstrauensvotum und Sturz
func test_toppled_when_contradictions_too_big() -> String:
	var sim := _sim()
	var c := sim.state.country("DEU")
	var items := []
	_run(sim, 3, items)
	for t in ["income", "corporate", "vat"]:
		SetTaxCommand.new("DEU", t, 0.0).execute(sim.state, sim.defs)
	_run(sim, 72, items)
	var topics := _topics(items)
	print("    Steuern auf 0: Meldungen %s" % [topics])
	if not sim.state.world.has("toppled"):
		var st: Dictionary = sim.state.world["cabinet_talk"]
		return "nicht gestürzt (Krise %.0f, Schulden %.0f %%)" % [float(st["crisis"]), c.debt_ratio() * 100.0]
	var t: Dictionary = sim.state.world["toppled"]
	print("    gestürzt am %s nach %d Monaten: %s" % [t["date"], int(t["months"]), t["why"]])
	if not topics.has("crisis1") or not topics.has("crisis2"):
		return "Sturz ohne vorherige Warnungen"
	# Danach läuft nichts mehr weiter
	var d := sim.state.date.format_long()
	var q: Array = sim.state.world.get("cabinet_queue", [])
	q.clear()
	sim.advance_days(60)
	if not (sim.state.world.get("cabinet_queue", []) as Array).is_empty():
		return "nach dem Sturz kommen weitere Meldungen"
	var _d := d
	return ""


func test_number_words() -> String:
	var cases := {"4,8 Prozent": "vier Komma acht Prozent", "71": "einundsiebzig", "1.250": "eintausendzweihundertfünfzig",
		"2025": "zweitausendfünfundzwanzig", "−3,5": "minus drei Komma fünf", "101": "einhunderteins", "1.000.000": "eine Million"}
	for k in cases:
		var got := NumberWords.spell_out(k)
		if got != cases[k]:
			return "%s -> %s (erwartet %s)" % [k, got, cases[k]]
	return ""
