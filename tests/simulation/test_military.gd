extends RefCounted
## Tests für Streitkräfte, Produktion, Bewegung, Kampf, Nachschub, Kessel und Kapitulation.


func _sim(player: String = "") -> Simulation:
	return Simulation.new_game(Definitions.load_all(), player, 777)


func _divs(sim: Simulation, cid: String) -> Array:
	var out := []
	for u in sim.state.units.values():
		if u["country"] == cid:
			out.append(u)
	return out


func _pid(sim: Simulation, name: String) -> int:
	for id in sim.defs.province_names:
		if sim.defs.province_names[id] == name:
			return id
	return -1


func test_start_forces() -> String:
	var sim := _sim()
	for cid in sim.state.country_ids:
		var f: Dictionary = sim.defs.forces[cid]
		var want := 0
		for t in f["divisions"]:
			want += int(f["divisions"][t])
		if _divs(sim, cid).size() != want:
			return "%s: %d statt %d Divisionen" % [cid, _divs(sim, cid).size(), want]
		var c := sim.state.country(cid)
		if c.military["armies"].size() != 1:
			return "%s: keine Startarmee" % cid
		for u in _divs(sim, cid):
			if sim.state.province_owner[int(u["province"])] != cid:
				return "%s: Division steht im Ausland" % cid
	# Start darf die Wirtschaft nicht verschieben
	var c := sim.state.country("DEU")
	if absf(c.mod("labor")) > 0.0001 or absf(c.mod("territory")) > 0.0001:
		return "Militär verschiebt die Wirtschaft schon zum Start"
	return ""


func test_production_fills_stock() -> String:
	var sim := _sim("POL")
	var c := sim.state.country("POL")
	var before := float(c.military["stock"]["tanks"])
	sim.advance_days(365)
	var after := float(c.military["stock"]["tanks"])
	if after <= before:
		return "Keine Panzer produziert (%.1f -> %.1f)" % [before, after]
	# Mehr Verteidigungsausgaben -> mehr Produktion
	var a := _sim("POL")
	var b := _sim("POL")
	var start := float(a.state.country("POL").military["stock"]["tanks"])
	a.state.world["skip_votes"] = true
	SetBudgetCommand.new("POL", "defense", float(a.state.country("POL").budget["defense"]) * 2.0).execute(a.state, a.defs)
	a.advance_days(365)
	b.advance_days(365)
	var ta := float(a.state.country("POL").military["stock"]["tanks"]) - start
	var tb := float(b.state.country("POL").military["stock"]["tanks"]) - start
	if ta <= tb * 1.3:
		return "Doppeltes Verteidigungsbudget bringt kaum mehr Panzer (%.0f / %.0f)" % [ta, tb]
	return ""


func test_recruit_needs_equipment_and_trains() -> String:
	var sim := _sim("DNK")
	var c := sim.state.country("DNK")
	for e in c.military["stock"]:
		c.military["stock"][e] = 0.0
	if sim.issue(RecruitDivisionCommand.new("DNK", "armor_div")):
		return "Division ohne Ausrüstung aufgestellt"
	for e in c.military["stock"]:
		c.military["stock"][e] = 100000.0
	c.military["mobilization"] = 2
	var n := _divs(sim, "DNK").size()
	if not sim.issue(RecruitDivisionCommand.new("DNK", "armor_div")):
		return "Aufstellung trotz Ausrüstung abgelehnt"
	if _divs(sim, "DNK").size() != n + 1:
		return "Keine neue Division"
	var newest: Dictionary = sim.state.units[sim.state.next_unit_id - 1]
	if int(newest["training"]) <= 0:
		return "Keine Ausbildungszeit"
	sim.advance_days(MilitarySystem.TRAINING_DAYS + 1)
	if int(newest["training"]) != 0:
		return "Ausbildung endet nicht"
	return ""


func test_template_designer() -> String:
	var sim := _sim("FRA")
	if sim.issue(TemplateCommand.new("FRA", "x", "Zu groß", {"armor": 20})):
		return "Vorlage mit 20 Bataillonen angenommen"
	if not sim.issue(TemplateCommand.new("FRA", "light", "Leichte Division", {"infantry": 4, "special_forces": 2})):
		return "Gültige Vorlage abgelehnt"
	var t: Dictionary = sim.state.country("FRA").military["templates"]["light"]
	if int(t["battalions"]["infantry"]) != 4:
		return "Vorlage falsch gespeichert"
	return ""


func test_movement_and_path() -> String:
	var sim := _sim("DEU")
	var u: Dictionary = _divs(sim, "DEU")[0]
	var goal := _pid(sim, "Bayern")
	if not sim.issue(MoveCommand.new("DEU", [u["id"]], goal)):
		return "Bewegungsbefehl abgelehnt"
	if (u["path"] as Array).is_empty() and int(u["province"]) != goal:
		return "Kein Weg nach Bayern"
	sim.advance_days(60)
	if int(u["province"]) != goal:
		return "Division ist nach 60 Tagen nicht in Bayern (steht in %s)" % sim.defs.province_names[int(u["province"])]
	# Ins Ausland ohne Krieg: verboten
	if sim.issue(MoveCommand.new("DEU", [u["id"]], _pid(sim, "Tirol"))):
		return "Einmarsch ohne Krieg erlaubt"
	return ""


func test_war_combat_and_occupation() -> String:
	# Polen (stark) greift Tschechien (schwach) an
	var sim := _sim("POL")
	var pol := sim.state.country("POL")
	pol.politics["capital"] = 100.0
	if not sim.issue(DeclareWarCommand.new("POL", "CZE")):
		return "Kriegserklärung abgelehnt"
	if not sim.state.at_war("POL", "CZE"):
		return "Kein Krieg"
	var aid: String = pol.military["armies"].keys()[0]
	if not sim.issue(ArmyCommand.new("POL", "order", aid, {"order": "attack", "enemy": "CZE",
			"objective": _pid(sim, "Prag")})):
		return "Angriffsbefehl abgelehnt"
	var cze_start := _divs(sim, "CZE").size()
	sim.advance_days(240)
	var occ := MilitarySystem.new(sim.defs).occupied_share(sim.state, "CZE")
	var ended := not sim.state.at_war("POL", "CZE")
	print("    Nach 240 Tagen: Tschechien besetzt %.0f %%, Krieg beendet: %s, Divisionen CZE %d -> %d, Verluste POL %d / CZE %d" % [
		occ * 100.0, ended, cze_start, _divs(sim, "CZE").size(), pol.military["losses"], sim.state.country("CZE").military["losses"]])
	if not ended and occ < 0.2:
		return "Übermächtiger Angreifer kommt kaum voran (%.0f %% besetzt)" % (occ * 100.0)
	if int(pol.military["losses"]) <= 0:
		return "Kampf ohne Verluste"
	if ended:
		# Kapitulation: Gebiete gehören jetzt Polen
		var prag := _pid(sim, "Prag")
		if sim.state.province_owner[prag] != "POL":
			return "Kapitulation ohne Gebietsübergang"
		if sim.state.country("POL").mod("territory") <= 0.0:
			return "Eroberung erhöht das Wirtschaftsgebiet nicht"
	else:
		var cze := sim.state.country("CZE")
		if cze.mod("occupied") <= 0.0:
			return "Besetzung wirkt nicht auf die Wirtschaft"
	return ""


func test_supply_and_encirclement() -> String:
	var sim := _sim("AUT")
	var ops := sim.military.ops
	sim.state.wars.append({"attackers": ["DEU"], "defenders": ["AUT"], "start": "", "start_month": 0})
	# Österreichische Division in Tirol, ganz Tirol umgeben von deutsch kontrollierten Provinzen
	var tirol := _pid(sim, "Tirol")
	for e in sim.defs.graph[tirol]:
		sim.state.province_controller[e[0]] = "DEU"
	var u: Dictionary = _divs(sim, "AUT")[0]
	u["province"] = tirol
	ops.daily(sim.state)
	if float(u["supply"]) > 0.1:
		return "Eingekesselte Division hat Nachschub %.2f" % u["supply"]
	# Starker Angriff: ohne Rückzugsweg wird sie vernichtet
	var attackers := []
	for d in _divs(sim, "DEU"):
		d["province"] = sim.defs.graph[tirol][0][0]
		d["target"] = tirol
		attackers.append(d)
	var id: int = u["id"]
	for i in 60:
		ops.daily(sim.state)
		if not sim.state.units.has(id):
			break
		for d in attackers:
			if sim.state.units.has(d["id"]) and int(d["target"]) == -1 and int(d["province"]) != tirol:
				d["target"] = tirol
	if sim.state.units.has(id):
		return "Eingekesselte Division überlebt 60 Tage Angriff"
	if sim.state.province_controller[tirol] != "DEU":
		return "Tirol nach dem Sieg nicht besetzt"
	return ""


func test_peace_restores_control() -> String:
	var sim := _sim("ITA")
	sim.state.country("ITA").politics["capital"] = 100.0
	sim.issue(DeclareWarCommand.new("ITA", "CHE"))
	var p := _pid(sim, "Tessin")
	sim.state.province_controller[p] = "ITA"
	if not sim.issue(PeaceCommand.new("ITA", "CHE")):
		return "Frieden abgelehnt"
	if sim.state.at_war("ITA", "CHE"):
		return "Krieg läuft weiter"
	if sim.state.province_controller[p] != "CHE":
		return "Besetzte Provinz nicht zurückgegeben"
	return ""


func test_war_costs_approval() -> String:
	var a := _sim("ESP")
	var b := _sim("ESP")
	a.state.country("ESP").politics["capital"] = 100.0
	a.issue(DeclareWarCommand.new("ESP", "FRA"))
	a.advance_days(120)
	b.advance_days(120)
	if a.state.country("ESP").approval >= b.state.country("ESP").approval:
		return "Angriffskrieg kostet keine Zustimmung"
	return ""


func test_save_load_with_war() -> String:
	var defs := Definitions.load_all()
	var a := Simulation.new_game(defs, "POL", 5)
	a.state.country("POL").politics["capital"] = 100.0
	a.issue(DeclareWarCommand.new("POL", "CZE"))
	var aid: String = a.state.country("POL").military["armies"].keys()[0]
	a.issue(ArmyCommand.new("POL", "order", aid, {"order": "attack", "enemy": "CZE"}))
	a.advance_days(45)
	if SaveSystem.save(a.state, "test_war") != OK:
		return "Speichern fehlgeschlagen"
	var loaded := SaveSystem.load_state("test_war")
	SaveSystem.delete("test_war")
	var b := Simulation.new(defs, loaded)
	a.advance_days(60)
	b.advance_days(60)
	if a.state.province_controller != b.state.province_controller:
		return "Frontverlauf weicht nach dem Laden ab"
	if a.state.units.size() != b.state.units.size():
		return "Divisionen weichen ab"
	return ""


func test_balanced_war_runs() -> String:
	# Deutschland gegen Frankreich, beide von der KI geführt: Front entsteht, beide verlieren Truppen
	var sim := _sim("NLD")
	var mil := sim.military
	mil.declare_war(sim.state, "DEU", "FRA")
	sim.advance_days(365)
	var deu := sim.state.country("DEU")
	var fra := sim.state.country("FRA")
	var owned := {"DEU": 0, "FRA": 0}
	for o in sim.state.province_owner:
		if owned.has(o):
			owned[o] += 1
	print("    Krieg läuft: %s, Provinzen DEU %d / FRA %d" % [sim.state.at_war("DEU", "FRA"), owned["DEU"], owned["FRA"]])
	print("    DEU gegen FRA nach 1 Jahr: besetzt DEU %.0f %% / FRA %.0f %%, Verluste %d / %d, Divisionen %d / %d, Zustimmung %.0f / %.0f" % [
		mil.occupied_share(sim.state, "DEU") * 100.0, mil.occupied_share(sim.state, "FRA") * 100.0,
		deu.military["losses"], fra.military["losses"], _divs(sim, "DEU").size(), _divs(sim, "FRA").size(),
		deu.approval, fra.approval])
	if int(deu.military["losses"]) + int(fra.military["losses"]) == 0:
		return "Kein einziges Gefecht in einem Jahr Krieg"
	if deu.growth > fra.growth + 10.0 or fra.growth > deu.growth + 10.0:
		pass
	if sim.state.at_war("DEU", "FRA") and (deu.military["mobilization"] == 0 or fra.military["mobilization"] == 0):
		return "KI mobilisiert im Krieg nicht"
	return ""


func test_planned_offensive_and_fortify() -> String:
	var sim := _sim("NLD")
	var mil := sim.military
	var c := sim.state.country("DEU")
	mil.declare_war(sim.state, "DEU", "FRA")
	var ids := []
	for u in sim.state.units.values():
		if u["country"] == "DEU":
			ids.append(u["id"])
	var aid := mil.create_army(c, "Testarmee", [])
	sim.issue(ArmyCommand.new("DEU", "assign", aid, {"units": ids}))
	if not sim.issue(ArmyCommand.new("DEU", "order", aid, {"order": "prepare", "enemy": "FRA"})):
		return "Befehl Offensive vorbereiten abgelehnt"
	sim.advance_days(20)
	var plan := float(c.military["armies"][aid]["plan"])
	if plan < 0.4:
		return "Planung wächst nicht (%.2f nach 20 Tagen)" % plan
	var u: Dictionary = sim.state.units[ids[0]]
	var f0 := sim.military.ops._factor(sim.state, u, true)
	c.military["armies"][aid]["plan"] = 0.0
	var f1 := sim.military.ops._factor(sim.state, u, true)
	if f0 <= f1:
		return "Planung erhöht die Angriffskraft nicht"
	if not sim.issue(ArmyCommand.new("DEU", "order", aid, {"order": "fortify", "enemy": "FRA", "air": "support"})):
		return "Befehl Befestigen abgelehnt"
	if not sim.issue(ArmyCommand.new("DEU", "order", aid, {"order": "reserve", "enemy": "FRA"})):
		return "Befehl Reserve abgelehnt"
	sim.advance_days(30)
	return ""
