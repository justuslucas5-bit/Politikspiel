class_name MilitaryPanel
extends SidePanel
## Militär: Übersicht und Mobilmachung, Divisionen und Vorlagen, Rüstungsproduktion, Armeen und Kriege.

signal pick_objective(army_id: String)

const TABS := [["over", "Übersicht"], ["divs", "Divisionen"], ["prod", "Produktion"], ["armies", "Armeen"], ["war", "Krieg"]]

var layer: MilitaryLayer          ## wird von der Spielszene gesetzt (Auswahl auf der Karte)
var _tab := "over"
var _tab_buttons := {}
var _body: VBoxContainer
var _design := {}                 ## Bataillon -> Anzahl (Vorlagen-Editor)
var _design_name := "Neue Division"
var _confirm_war := ""
var _war_query := ""


func _init() -> void:
	super("Militär")
	custom_minimum_size = Vector2(580, 0)
	var seg := HBoxContainer.new()
	seg.add_theme_constant_override("separation", 4)
	content.add_child(seg)
	for t in TABS:
		var b := GameTheme.button(t[1], _set_tab.bind(t[0]), "FlatButton")
		b.toggle_mode = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		seg.add_child(b)
		_tab_buttons[t[0]] = b
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 8)
	content.add_child(_body)


func category() -> String:
	return "Verteidigung"


func _set_tab(t: String) -> void:
	_tab = t
	refresh()


func refresh() -> void:
	var c := player()
	if c == null or c.military.is_empty():
		return
	set_title("Militär · " + c.name)
	for k in _tab_buttons:
		_tab_buttons[k].set_pressed_no_signal(k == _tab)
	for ch in _body.get_children():
		ch.queue_free()
	match _tab:
		"over": _build_overview(c)
		"divs": _build_divisions(c)
		"prod": _build_production(c)
		"armies": _build_armies(c)
		"war": _build_war(c)


func _mil() -> MilitarySystem:
	return Game.sim.military


# ---------------------------------------------------------------------------
# Übersicht
# ---------------------------------------------------------------------------

func _build_overview(c: CountryState) -> void:
	var st := Game.state
	var m := c.military
	var mil := _mil()
	_body.add_child(GameTheme.heading("Mobilmachung"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	for i in MilitarySystem.MOBILIZATION.size():
		var lv: Dictionary = MilitarySystem.MOBILIZATION[i]
		var b := GameTheme.button(lv["name"], func(): Game.issue(MobilizationCommand.new(c.id, i)); refresh())
		b.toggle_mode = true
		b.set_pressed_no_signal(int(m["mobilization"]) == i)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.tooltip_text = "Personal ×%s, Rüstungsindustrie ×%s, Zustimmung %s (im Krieg weniger)" % [
			Fmt.number(lv["manpower"], 1), Fmt.number(lv["industry"], 1), Fmt.signed(lv["approval"], 0)]
		row.add_child(b)
	_body.add_child(row)

	var g := _grid()
	var pool := mil.manpower_pool(st, c)
	var used := mil.men_in_service(st, c.id)
	_kv(g, "Soldaten im Dienst", Fmt.number(used, 0))
	_kv(g, "Verfügbares Personal", "%s von %s" % [Fmt.number(maxi(0, pool - used), 0), Fmt.number(pool, 0)],
		"Hängt vom Wehrpflicht-Gesetz (Politik) und der Mobilmachung ab.")
	var n := 0
	var training := 0
	for u in st.units.values():
		if u["country"] == c.id:
			n += 1
			if int(u["training"]) > 0:
				training += 1
	_kv(g, "Divisionen", "%d%s" % [n, " (%d in Ausbildung)" % training if training > 0 else ""])
	_kv(g, "Gefallene und Verwundete", Fmt.number(int(m["losses"]), 0))
	var war := not st.enemies_of(c.id).is_empty()
	var use := mil.daily_supply_use(st, c.id, true)
	var days := float(m["stock"].get("supplies", 0.0)) / maxf(0.01, use)
	_kv(g, "Munition und Treibstoff", "reicht %d Kriegstage" % int(days), "Vorrat geteilt durch den Tagesverbrauch im Krieg. Leere Vorräte schwächen alle Truppen.",
		GameTheme.BAD if days < 30 else GameTheme.TEXT)
	_kv(g, "Kampfflugzeuge", "%d (%d Geschwader)" % [int(m["stock"].get("fighters", 0.0)), int(float(m["stock"].get("fighters", 0.0)) / 24.0)])
	_kv(g, "Kriegsschiffe", str(int(m["stock"].get("warships", 0.0))), "Ohne Schiffe keine Truppenverlegung über das Meer.")
	for e in st.enemies_of(c.id):
		var air := mil.air_superiority(st, c.id, e)
		_kv(g, "Luftlage gegen " + st.country(e).name, "%s (%s)" % [
			"überlegen" if air > 0.2 else ("unterlegen" if air < -0.2 else "ausgeglichen"), Fmt.signed(air * 15.0, 0) + " % Kampfkraft"],
			"", GameTheme.good_bad(air))

	_body.add_child(GameTheme.heading("Ausrüstung im Lager"))
	_body.add_child(_wrap("Neue Divisionen und Auffrischungen nehmen ihre Ausrüstung aus dem Lager. Bedarf = Ausrüstung, die eine neue Division der häufigsten Vorlage braucht.", 12, GameTheme.MUTED))
	var eg := GridContainer.new()
	eg.columns = 3
	eg.add_theme_constant_override("h_separation", 16)
	_body.add_child(eg)
	for t in ["Ausrüstung", "Lager", "Produktion/Monat"]:
		eg.add_child(GameTheme.label(t, 11, GameTheme.MUTED, "SemiBold"))
	var out: Dictionary = m.get("last_output", {})
	for e in Game.defs.equipment:
		var nl := GameTheme.label(e["name"], 13)
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		eg.add_child(nl)
		eg.add_child(GameTheme.label(Fmt.number(float(m["stock"].get(e["id"], 0.0)), 0), 13))
		eg.add_child(GameTheme.label(Fmt.number(float(out.get(e["id"], 0.0)), 1), 13, GameTheme.MUTED))
	if war:
		_body.add_child(_wrap("Hinweis: Im Krieg verbrauchen die Truppen ein Vielfaches an Munition und Treibstoff.", 12, GameTheme.WARN))


# ---------------------------------------------------------------------------
# Divisionen und Vorlagen
# ---------------------------------------------------------------------------

func _build_divisions(c: CountryState) -> void:
	var st := Game.state
	var mil := _mil()
	_body.add_child(GameTheme.heading("Vorlagen"))
	for tid in c.military["templates"]:
		var t: Dictionary = c.military["templates"][tid]
		var s := mil.division_stats(t)
		var card := PanelContainer.new()
		card.theme_type_variation = "CardPanel"
		var row := HBoxContainer.new()
		card.add_child(row)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 0)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(col)
		col.add_child(GameTheme.label(t["name"], 15, GameTheme.TEXT, "Medium"))
		col.add_child(GameTheme.label(_composition(t["battalions"]), 12, GameTheme.MUTED))
		col.add_child(GameTheme.label("%s Soldaten · Angriff %d · Abwehr %d · Durchbruch %d · %d km/Tag" % [
			Fmt.number(s["men"], 0), int(s["soft"] + s["hard"]), int(s["defense"]), int(s["breakthrough"]), int(s["speed"])], 12))
		var cost := 0.0
		var need := mil.equipment_need(t)
		for e in need:
			cost += float(need[e]) * float(Game.defs.equipment_index[e]["cost_m"])
		var problem := mil.recruit_problem(st, c, tid)
		var b := GameTheme.primary("Aufstellen", func(): Game.issue(RecruitDivisionCommand.new(c.id, tid)); refresh())
		b.disabled = problem != ""
		b.tooltip_text = problem if problem != "" else "Ausrüstung im Wert von %s aus dem Lager, %d Tage Ausbildung." % [
			Fmt.bn(cost / 1000.0), MilitarySystem.TRAINING_DAYS]
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(b)
		var e2 := GameTheme.button("Bearbeiten", func():
			_design = (t["battalions"] as Dictionary).duplicate()
			_design_name = t["name"]
			refresh(), "FlatButton")
		e2.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(e2)
		_body.add_child(card)

	_body.add_child(GameTheme.heading("Vorlagen-Editor"))
	var ed := PanelContainer.new()
	ed.theme_type_variation = "CardPanel"
	var ecol := VBoxContainer.new()
	ed.add_child(ecol)
	var name_edit := LineEdit.new()
	name_edit.text = _design_name
	name_edit.text_changed.connect(func(t: String): _design_name = t)
	ecol.add_child(name_edit)
	var dg := GridContainer.new()
	dg.columns = 4
	dg.add_theme_constant_override("h_separation", 10)
	ecol.add_child(dg)
	var total := 0
	for bid in Game.defs.battalion_order:
		var bd: Dictionary = Game.defs.battalions[bid]
		var l := GameTheme.label(bd["name"], 13)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.tooltip_text = "%d Soldaten · Feuerkraft %d/%d · Abwehr %d · Durchbruch %d · Panzerung %d %% · %d km/Tag" % [
			bd["men"], bd["soft"], bd["hard"], bd["defense"], bd["breakthrough"], int(float(bd["hardness"]) * 100), bd["speed"]]
		l.mouse_filter = Control.MOUSE_FILTER_PASS
		dg.add_child(l)
		var cnt := int(_design.get(bid, 0))
		total += cnt
		dg.add_child(GameTheme.button("−", func(): _design[bid] = maxi(0, int(_design.get(bid, 0)) - 1); refresh(), "FlatButton"))
		dg.add_child(GameTheme.label(str(cnt), 14, GameTheme.TEXT, "SemiBold"))
		dg.add_child(GameTheme.button("+", func(): _design[bid] = int(_design.get(bid, 0)) + 1; refresh(), "FlatButton"))
	var preview := mil.division_stats({"battalions": _design})
	ecol.add_child(GameTheme.label("%d von %d Bataillonen · %s Soldaten · Angriff %d · Abwehr %d · Durchbruch %d · %d km/Tag" % [
		total, TemplateCommand.MAX_BATTALIONS, Fmt.number(preview["men"], 0), int(preview["soft"] + preview["hard"]),
		int(preview["defense"]), int(preview["breakthrough"]), int(preview["speed"]) if total > 0 else 0], 12, GameTheme.MUTED))
	var save := GameTheme.primary("Als Vorlage speichern", func():
		var tid := _design_name.to_lower().replace(" ", "_")
		if Game.issue(TemplateCommand.new(c.id, tid, _design_name, _design)):
			_design = {}
			_design_name = "Neue Division"
		refresh())
	save.size_flags_horizontal = Control.SIZE_SHRINK_END
	ecol.add_child(save)
	_body.add_child(ed)

	_body.add_child(GameTheme.heading("Divisionen"))
	var list := []
	for u in st.units.values():
		if u["country"] == c.id:
			list.append(u)
	list.sort_custom(func(a, b): return int(a["id"]) < int(b["id"]))
	for u in list:
		var row := HBoxContainer.new()
		var nm := GameTheme.label(u["name"], 13)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.clip_text = true
		row.add_child(nm)
		var where: String = Game.defs.province_names[int(u["province"])]
		if int(u["training"]) > 0:
			where = "Ausbildung, noch %d Tage" % int(u["training"])
		var info := GameTheme.label("%s · %d %% · Org. %d %%" % [where, roundi(float(u["strength"]) * 100), roundi(float(u["org"]) * 100)], 12, GameTheme.MUTED)
		row.add_child(info)
		var id: int = u["id"]
		row.add_child(GameTheme.button("Auswählen", func(): if layer: layer.select_units([id]), "FlatButton"))
		_body.add_child(row)


func _composition(b: Dictionary) -> String:
	var parts := []
	for bid in Game.defs.battalion_order:
		if int(b.get(bid, 0)) > 0:
			parts.append("%d× %s" % [int(b[bid]), Game.defs.battalions[bid]["name"]])
	return ", ".join(parts)


# ---------------------------------------------------------------------------
# Produktion
# ---------------------------------------------------------------------------

func _build_production(c: CountryState) -> void:
	var m := c.military
	var mil := _mil()
	_body.add_child(_wrap("Die Rüstungsproduktion wird aus dem Verteidigungshaushalt bezahlt (Haushalt, F2). Mehr Geld für Verteidigung heißt mehr Produktion, verdrängt aber andere Ausgaben oder erhöht das Defizit.", 12, GameTheme.MUTED))
	var g := _grid()
	var budget := mil.procurement_budget(c)
	var cap := float(m.get("last_capacity", m["industry"]))
	_kv(g, "Beschaffungsbudget", "%s Mio. € pro Monat" % Fmt.number(budget, 0))
	_kv(g, "Eigene Rüstungsindustrie", "%s Mio. € pro Monat" % Fmt.number(cap, 0),
		"Was darüber hinausgeht, wird teuer im Ausland gekauft (halbe Menge fürs Geld). Die Industrie wächst langsam mit, wenn sie ausgelastet ist.",
		GameTheme.WARN if budget > cap else GameTheme.TEXT)
	_body.add_child(GameTheme.heading("Anteil Beschaffung am Verteidigungshaushalt"))
	var share_row := HBoxContainer.new()
	var share_l := GameTheme.label(Fmt.pct(float(m["procurement_share"]) * 100.0, 0), 14, GameTheme.TEXT, "SemiBold")
	share_l.custom_minimum_size = Vector2(60, 0)
	var sl := HSlider.new()
	sl.min_value = 0.1
	sl.max_value = 0.6
	sl.step = 0.01
	sl.value = float(m["procurement_share"])
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sl.value_changed.connect(func(v: float): share_l.text = Fmt.pct(v * 100.0, 0))
	sl.drag_ended.connect(func(_ch: bool): Game.issue(ProductionCommand.new(c.id, {}, sl.value)); refresh())
	share_row.add_child(sl)
	share_row.add_child(share_l)
	_body.add_child(share_row)
	_body.add_child(GameTheme.heading("Gewichtung der Produktion"))
	var lines: Dictionary = m["lines"]
	var wsum := 0.0
	for e in lines:
		wsum += float(lines[e])
	var out: Dictionary = m.get("last_output", {})
	for e in Game.defs.equipment:
		var eid: String = e["id"]
		var row := HBoxContainer.new()
		var nl := GameTheme.label(e["name"], 13)
		nl.custom_minimum_size = Vector2(200, 0)
		nl.clip_text = true
		nl.tooltip_text = "Stückpreis: %s Mio. €" % Fmt.number(float(e["cost_m"]), 2 if float(e["cost_m"]) < 1.0 else 0)
		nl.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_child(nl)
		var s := HSlider.new()
		s.min_value = 0
		s.max_value = 10
		s.step = 0.5
		s.value = float(lines.get(eid, 0.0))
		s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		s.drag_ended.connect(func(_ch: bool): Game.issue(ProductionCommand.new(c.id, {eid: s.value}, float(m["procurement_share"]))); refresh())
		row.add_child(s)
		var pct := float(lines.get(eid, 0.0)) / maxf(0.01, wsum) * 100.0
		var v := GameTheme.label("%s · %s/Monat" % [Fmt.pct(pct, 0), Fmt.number(float(out.get(eid, 0.0)), 1)], 12, GameTheme.MUTED)
		v.custom_minimum_size = Vector2(130, 0)
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(v)
		_body.add_child(row)


# ---------------------------------------------------------------------------
# Armeen
# ---------------------------------------------------------------------------

func _build_armies(c: CountryState) -> void:
	var st := Game.state
	var enemies := st.enemies_of(c.id)
	_body.add_child(_wrap("Armeen führen Befehle selbstständig aus: \"Front halten\" verteilt die Divisionen auf die Grenze zum Gegner, \"Angreifen\" greift dort an, wo es sich lohnt, in Richtung des Angriffsziels. Einzelne Divisionen steuerst du mit Linksklick (auswählen) und Rechtsklick auf eine Provinz.", 12, GameTheme.MUTED))
	var sel: Array = layer.selected if layer else []
	for aid in c.military["armies"]:
		var a: Dictionary = c.military["armies"][aid]
		var card := PanelContainer.new()
		card.theme_type_variation = "CardPanel"
		var col := VBoxContainer.new()
		card.add_child(col)
		var head := HBoxContainer.new()
		var t := GameTheme.label(a["name"], 16, GameTheme.TEXT, "SemiBold")
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(t)
		var alive := 0
		for id in a["divisions"]:
			if st.units.has(id):
				alive += 1
		head.add_child(GameTheme.label("%d Divisionen" % alive, 13, GameTheme.MUTED))
		col.add_child(head)
		var gen: Dictionary = a["general"]
		col.add_child(GameTheme.label("General %s · Angriff %d · Verteidigung %d · Logistik %d" % [
			gen["name"], gen["attack"], gen["defense"], gen["logistics"]], 12, GameTheme.MUTED))
		var order_rows := [
			[["none", "Kein Befehl", "Die Divisionen tun nur, was du ihnen einzeln befiehlst."],
			 ["hold", "Front halten", "Verteilt die Divisionen auf die Grenze zum Gegner und gräbt sich ein."],
			 ["fortify", "Befestigen", "Wie Front halten, baut aber mit der Zeit starke Stellungen (+20 % Eingraben). Gut gegen erwartete Angriffe."],
			 ["reserve", "Reserve", "Steht in zweiter Linie und greift verlorene eigene Provinzen sofort wieder an."]],
			[["prepare", "Offensive vorbereiten", "Hält die Front und plant: Aufklärung, Bereitstellung, Munition. Nach etwa 30 Tagen voller Planungsvorteil (+25 % Angriff)."],
			 ["attack", "Angreifen", "Greift dort an, wo es sich lohnt, in Richtung des Ziels. Eine Division bleibt jeweils zur Verteidigung zurück. Der Planungsvorteil verbraucht sich im Kampf."]],
		]
		for orow in order_rows:
			var orders := HBoxContainer.new()
			orders.add_theme_constant_override("separation", 4)
			for o in orow:
				var b := GameTheme.button(o[1], func():
					Game.issue(ArmyCommand.new(c.id, "order", aid, {"order": o[0], "enemy": a["enemy"]}))
					refresh())
				b.toggle_mode = true
				b.set_pressed_no_signal(a["order"] == o[0])
				b.disabled = o[0] != "none" and enemies.is_empty()
				b.tooltip_text = o[2] + ("\nNur im Krieg möglich." if b.disabled else "")
				b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				orders.add_child(b)
			col.add_child(orders)
		var prow := HBoxContainer.new()
		prow.add_child(GameTheme.label("Planung", 12, GameTheme.MUTED))
		var pb := ProgressBar.new()
		pb.max_value = 1.0
		pb.value = float(a.get("plan", 0.0))
		pb.show_percentage = false
		pb.custom_minimum_size = Vector2(160, 8)
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pb.tooltip_text = "Planungsvorteil im Angriff: +%d %%" % roundi(float(a.get("plan", 0.0)) * Operations.PLAN_BONUS * 100.0)
		prow.add_child(pb)
		var air_on := String(a.get("air", "none")) == "support"
		var air := GameTheme.button("Luftunterstützung: " + ("an" if air_on else "aus"), func():
			Game.issue(ArmyCommand.new(c.id, "order", aid, {"order": a["order"], "enemy": a["enemy"], "air": "none" if air_on else "support"}))
			refresh(), "FlatButton")
		air.tooltip_text = "Kampfflugzeuge unterstützen diese Armee: +10 % Angriff, +6 % Verteidigung. Dafür fehlen sie im Kampf um die Lufthoheit (−15 % Flugzeuge je Armee)."
		prow.add_child(air)
		col.add_child(prow)
		if not enemies.is_empty():
			var er := HBoxContainer.new()
			er.add_child(GameTheme.label("Gegner:", 13, GameTheme.MUTED))
			var opt := OptionButton.new()
			for i in enemies.size():
				opt.add_item(st.country(enemies[i]).name)
				if enemies[i] == a["enemy"]:
					opt.select(i)
			opt.item_selected.connect(func(i: int):
				Game.issue(ArmyCommand.new(c.id, "order", aid, {"order": a["order"], "enemy": enemies[i]}))
				refresh())
			er.add_child(opt)
			var obj := int(a["objective"])
			var ol := GameTheme.label("Ziel: " + (Game.defs.province_names[obj] if obj > 0 else "keins"), 13)
			ol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			er.add_child(ol)
			er.add_child(GameTheme.button("Ziel auf Karte wählen", func(): pick_objective.emit(aid), "FlatButton"))
			col.add_child(er)
		var btns := HBoxContainer.new()
		var assign := GameTheme.button("Ausgewählte zuweisen (%d)" % sel.size(), func():
			Game.issue(ArmyCommand.new(c.id, "assign", aid, {"units": sel}))
			refresh())
		assign.disabled = sel.is_empty()
		assign.tooltip_text = "Divisionen auf der Karte auswählen (Linksklick, mit Umschalt mehrere), dann hier zuweisen."
		btns.add_child(assign)
		btns.add_child(GameTheme.button("Auf Karte zeigen", func():
			var ids := []
			for id in a["divisions"]:
				if st.units.has(id):
					ids.append(id)
			if layer:
				layer.select_units(ids), "FlatButton"))
		var sp := Control.new()
		sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btns.add_child(sp)
		btns.add_child(GameTheme.button("Auflösen", func(): Game.issue(ArmyCommand.new(c.id, "delete", aid)); refresh(), "FlatButton"))
		col.add_child(btns)
		_body.add_child(card)
	_body.add_child(GameTheme.button("Neue Armee", func(): Game.issue(ArmyCommand.new(c.id, "create")); refresh()))


# ---------------------------------------------------------------------------
# Krieg und Frieden
# ---------------------------------------------------------------------------

func _build_war(c: CountryState) -> void:
	var st := Game.state
	var mil := _mil()
	var enemies := st.enemies_of(c.id)
	_body.add_child(GameTheme.heading("Laufende Kriege"))
	if enemies.is_empty():
		_body.add_child(GameTheme.label("Wir befinden uns im Frieden.", 14, GameTheme.MUTED))
	for e in enemies:
		var ec := st.country(e)
		var card := PanelContainer.new()
		card.theme_type_variation = "CardPanel"
		var col := VBoxContainer.new()
		card.add_child(col)
		col.add_child(GameTheme.label("Krieg gegen " + ec.name, 16, GameTheme.TEXT, "SemiBold"))
		var score := PeaceCommand.war_score(st, Game.defs, c.id, e)
		col.add_child(GameTheme.label("Kriegslage: %s · von uns besetzt: %s · vom Gegner besetzt: %s" % [
			Fmt.signed(score, 0), Fmt.pct(mil.occupied_share(st, e) * 100.0, 0), Fmt.pct(mil.occupied_share(st, c.id) * 100.0, 0)],
			13, GameTheme.good_bad(score)))
		col.add_child(GameTheme.label("Verluste: wir %s · Gegner %s" % [Fmt.number(int(c.military["losses"]), 0), Fmt.number(int(ec.military["losses"]), 0)], 12, GameTheme.MUTED))
		col.add_child(_wrap("Ein Land kapituliert, wenn seine Hauptstadt besetzt ist und mehr als die Hälfte seines Gebiets (nach Wirtschaftskraft). Dann gehen alle besetzten Provinzen an den Sieger.", 12, GameTheme.MUTED))
		var peace := GameTheme.button("Frieden ohne Gebietsänderung anbieten", func(): Game.issue(PeaceCommand.new(c.id, e)); refresh())
		col.add_child(peace)
		_body.add_child(card)
	_body.add_child(GameTheme.heading("Krieg erklären"))
	_body.add_child(_wrap("Ein Angriffskrieg kostet %d politisches Kapital, Zustimmung im eigenen Land und mit jedem Monat mehr Kriegsmüdigkeit. Die Wirtschaft leidet unter Unsicherheit und besetzten Gebieten." % int(DeclareWarCommand.CAPITAL_COST), 12, GameTheme.MUTED))
	var divs := {}
	for u in st.units.values():
		divs[u["country"]] = int(divs.get(u["country"], 0)) + 1
	var box := CountryFilter.search_box(_war_query, func(t: String):
		_war_query = t
		refresh())
	_body.add_child(box)
	if _war_query != "":
		box.grab_focus.call_deferred()
		box.set_caret_column.call_deferred(_war_query.length())
	for cid in CountryFilter.ids(st, Game.defs, c.id, _war_query):
		if st.at_war(c.id, cid):
			continue
		var row := HBoxContainer.new()
		var oc := st.country(cid)
		var dot := ColorRect.new()
		dot.color = oc.color
		dot.custom_minimum_size = Vector2(10, 10)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(dot)
		var n: int = divs.get(cid, 0)
		var l := GameTheme.label("%s · %d Divisionen · %d Kampfflugzeuge" % [oc.name, n, int(oc.military["stock"].get("fighters", 0.0))], 13)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		if _confirm_war == cid:
			row.add_child(GameTheme.button("Abbrechen", func(): _confirm_war = ""; refresh(), "FlatButton"))
			var yes := GameTheme.button("Wirklich Krieg erklären", func():
				_confirm_war = ""
				Game.issue(DeclareWarCommand.new(c.id, cid))
				refresh())
			yes.add_theme_color_override("font_color", GameTheme.BAD)
			row.add_child(yes)
		else:
			row.add_child(GameTheme.button("Krieg erklären", func(): _confirm_war = cid; refresh(), "FlatButton"))
		_body.add_child(row)


# ---------------------------------------------------------------------------
# Bausteine
# ---------------------------------------------------------------------------

func _grid() -> GridContainer:
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 16)
	g.add_theme_constant_override("v_separation", 4)
	_body.add_child(g)
	return g


func _kv(g: GridContainer, k: String, v: String, tip: String = "", col: Color = GameTheme.TEXT) -> void:
	var a := GameTheme.label(k, 13, GameTheme.MUTED)
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	a.tooltip_text = tip
	a.mouse_filter = Control.MOUSE_FILTER_PASS
	g.add_child(a)
	var b := GameTheme.label(v, 13, col, "Medium")
	b.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	b.tooltip_text = tip
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	g.add_child(b)


func _wrap(text: String, size: int, color: Color = GameTheme.TEXT) -> Label:
	var l := GameTheme.label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l
