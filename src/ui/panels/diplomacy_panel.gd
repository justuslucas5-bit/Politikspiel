class_name DiplomacyPanel
extends SidePanel
## Außenpolitik: Beziehungen, Bündnisse, Verträge, Sanktionen und Kriegsfolgen für die Wirtschaft.

const TABS := [["overview", "Lage"], ["countries", "Länder"]]

var _tab := "overview"
var _tab_buttons := {}
var _body: VBoxContainer
var _sel := ""
var _sanction_plan := -1
var _query := ""
var _preview: PreviewBox


func _init() -> void:
	super("Außenpolitik")
	custom_minimum_size = Vector2(560, 0)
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
	return "Welt"


func _set_tab(t: String) -> void:
	_tab = t
	refresh()


func select_country(id: String) -> void:
	_sel = id
	_sanction_plan = -1
	_tab = "countries"
	refresh()


func refresh() -> void:
	var c := player()
	if c == null or not Game.state.world.has("diplomacy"):
		return
	set_title("Außenpolitik · " + c.name)
	for k in _tab_buttons:
		_tab_buttons[k].set_pressed_no_signal(k == _tab)
	for ch in _body.get_children():
		ch.queue_free()
	_preview = null
	match _tab:
		"overview": _build_overview(c)
		"countries": _build_countries(c)


# ---------------------------------------------------------------------------
# Lage
# ---------------------------------------------------------------------------

func _build_overview(c: CountryState) -> void:
	var st := Game.state
	var d := c.diplomacy
	var mods: Dictionary = d.get("mods", {})
	_body.add_child(GameTheme.heading("Folgen für die Wirtschaft"))
	var g := _grid()
	var trade := float(mods.get("trade", 0.0))
	_kpi(g, "Exporte durch Krieg, Sanktionen, Abkommen", Fmt.signed(trade) + " %", GameTheme.good_bad(trade),
		"Anteil der Exporte, der wegen Krieg oder Sanktionen wegfällt (negativ) oder durch Abkommen dazukommt. Mit der Zeit finden bis zu 40 % der Waren neue Abnehmer.")
	var against := 0
	for other in st.country_ids:
		if DiplomacySystem.sanction(st, other, c.id) > 0:
			against += 1
	_kpi(g, "Länder mit Sanktionen gegen uns", str(against), GameTheme.BAD if against > 0 else GameTheme.TEXT)
	_kpi(g, "Waffenkäufe befreundeter Länder", "+%d %% Rüstungsexporte" % roundi(150.0 * float(d.get("arms", 0.0))) if float(d.get("arms", 0.0)) > 0 else "keine",
		GameTheme.TEXT, "Befreundete Länder im Krieg kaufen bei unserer Rüstungsindustrie.")
	_kpi(g, "Kriegskosten pro Jahr", Fmt.bn(float(c.spending.get("war", 0.0))), GameTheme.TEXT,
		"Einsatz, Sold für Reservisten, Munition und Nachschub. Steigt mit der Mobilmachung.")
	_kpi(g, "Kriegsschäden (noch nicht ersetzt)", Fmt.bn(float(d.get("damage", 0.0))), GameTheme.BAD if float(d.get("damage", 0.0)) > 1 else GameTheme.TEXT,
		"Zerstörte Fabriken, Wohnungen, Straßen und Netze. Fehlt der Wirtschaft als Kapital.")
	_kpi(g, "Wiederaufbau pro Jahr (Staat)", Fmt.bn(float(c.spending.get("rebuild", 0.0))), GameTheme.TEXT,
		"40 % des Wiederaufbaus zahlt der Staat, den Rest Unternehmen und Haushalte. Bringt dem Bau viele Aufträge.")
	_kpi(g, "Flüchtlinge im Land", "%s Mio" % Fmt.number(DiplomacySystem.refugees_total(c), 2), GameTheme.TEXT,
		"Kosten für Unterkunft und Versorgung: %s pro Jahr. Mieten steigen, nach und nach finden die Menschen Arbeit." % Fmt.bn(float(c.spending.get("refugees", 0.0))))
	_kpi(g, "Aus dem Land geflohen", "%s Mio" % Fmt.number(float(d.get("fled", 0.0)), 2), GameTheme.BAD if float(d.get("fled", 0.0)) > 0.01 else GameTheme.TEXT)
	_kpi(g, "Energiepreis Weltmarkt", "%d %% von 2025" % roundi(float(st.world.get("energy_price", 1.0)) * 100.0),
		GameTheme.good_bad(-(float(st.world.get("energy_price", 1.0)) - 1.0)), "Kriege in Europa treiben die Energiepreise.")
	var drafted := float(c.military.get("drafted", 0.0))
	_kpi(g, "Eingezogene über Friedensstand", "%s Tsd" % Fmt.number(drafted / 1000.0), GameTheme.TEXT,
		"Fehlen am Arbeitsmarkt, vor allem im Bau, in der Logistik und in der Industrie.")

	# Kriege und Beistand
	_body.add_child(_space())
	_body.add_child(GameTheme.heading("Kriege"))
	if st.wars.is_empty():
		_body.add_child(GameTheme.label("Zurzeit herrscht Frieden.", 13, GameTheme.MUTED))
	for w in st.wars:
		var names := func(ids: Array) -> String:
			var out := PackedStringArray()
			for i in ids:
				out.append(st.country(i).name)
			return ", ".join(out)
		var card := _card()
		var col: VBoxContainer = card.get_child(0)
		col.add_child(GameTheme.label("%s  gegen  %s" % [names.call(w["attackers"]), names.call(w["defenders"])], 14, GameTheme.TEXT, "SemiBold"))
		col.add_child(GameTheme.label("seit " + str(w.get("start", "")), 12, GameTheme.MUTED))
		if not (c.id in w["attackers"] or c.id in w["defenders"]):
			for defender in w["defenders"]:
				for attacker in w["attackers"]:
					var cmd := JoinWarCommand.new(c.id, defender, attacker)
					if cmd.validate(st, Game.defs) == "":
						var b := GameTheme.button("%s beistehen (Krieg gegen %s, %d Kapital)" % [st.country(defender).name, st.country(attacker).name, int(JoinWarCommand.CAPITAL_COST)],
							func(): Game.issue(JoinWarCommand.new(c.id, defender, attacker)))
						col.add_child(b)
		_body.add_child(card)

	# Bündnisse
	_body.add_child(_space())
	_body.add_child(GameTheme.heading("Bündnisse"))
	var orgs: Dictionary = DiplomacySystem.data(st)["orgs"]
	for oid in orgs:
		var o: Dictionary = orgs[oid]
		var names := PackedStringArray()
		for m in o["members"]:
			names.append(st.country(m).name)
		var mine: bool = c.id in o["members"]
		var card := _card()
		var col: VBoxContainer = card.get_child(0)
		var head := HBoxContainer.new()
		col.add_child(head)
		var t := GameTheme.label(o["name"], 14, GameTheme.TEXT, "SemiBold")
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(t)
		head.add_child(GameTheme.label("Mitglied" if mine else "kein Mitglied", 12, GameTheme.GOOD if mine else GameTheme.MUTED))
		var l := GameTheme.label(", ".join(names), 12, GameTheme.MUTED)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(l)
		var hint := "Binnenmarkt: kein Zoll, gemeinsame Handelspolitik, nur gezielte Sanktionen untereinander." if o["kind"] == "trade" \
			else "Beistandspflicht gegen Angreifer von außerhalb des Bündnisses."
		var h := GameTheme.label(hint, 12, GameTheme.MUTED)
		h.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(h)
		_body.add_child(card)


# ---------------------------------------------------------------------------
# Länder
# ---------------------------------------------------------------------------

func _build_countries(c: CountryState) -> void:
	var st := Game.state
	if _sel == "" or _sel == c.id or st.country(_sel) == null:
		for id in st.country_ids:
			if id != c.id:
				_sel = id
				break
	_build_detail(c, st.country(_sel))
	_body.add_child(_space())
	_body.add_child(GameTheme.heading("Länder" if _query != "" else "Wichtige Länder (Nachbarn, Partner, Bündnisse, große Mächte)"))
	var box := CountryFilter.search_box(_query, func(t: String):
		_query = t
		refresh())
	_body.add_child(box)
	if _query != "":
		box.grab_focus.call_deferred()
		box.set_caret_column.call_deferred(_query.length())
	var ids := CountryFilter.ids(st, Game.defs, c.id, _query)
	if ids.is_empty():
		_body.add_child(GameTheme.label("Kein Land gefunden.", 13, GameTheme.MUTED))
	ids.sort_custom(func(a, b): return DiplomacySystem.relation(st, c.id, a) > DiplomacySystem.relation(st, c.id, b))
	for id in ids:
		_body.add_child(_country_row(c, st.country(id)))


func _country_row(c: CountryState, o: CountryState) -> Control:
	var st := Game.state
	var b := Button.new()
	b.theme_type_variation = "FlatButton"
	b.custom_minimum_size = Vector2(0, 34)
	b.toggle_mode = true
	b.button_pressed = o.id == _sel
	b.pressed.connect(func():
		_sel = o.id
		_sanction_plan = -1
		refresh())
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 10
	row.offset_right = -10
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 10)
	b.add_child(row)
	var dot := ColorRect.new()
	dot.color = o.color
	dot.custom_minimum_size = Vector2(10, 10)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(dot)
	var n := GameTheme.label(o.name, 13)
	n.custom_minimum_size = Vector2(150, 0)
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(n)
	var rel := DiplomacySystem.relation(st, c.id, o.id)
	var bar := _RelBar.new()
	bar.value = rel
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(bar)
	var v := GameTheme.label("%+d" % roundi(rel), 13, _rel_color(rel), "Medium")
	v.custom_minimum_size = Vector2(40, 0)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(v)
	var tags := GameTheme.label(_tags(c, o), 11, GameTheme.MUTED)
	tags.custom_minimum_size = Vector2(130, 0)
	tags.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(tags)
	return b


func _tags(c: CountryState, o: CountryState) -> String:
	var st := Game.state
	if st.at_war(c.id, o.id):
		return "KRIEG"
	var t := PackedStringArray()
	if st.co_belligerent(c.id, o.id):
		t.append("Waffenbruder")
	var s := maxi(DiplomacySystem.sanction(st, c.id, o.id), DiplomacySystem.sanction(st, o.id, c.id))
	if s > 0:
		t.append("Sanktionen")
	for type in ["alliance", "coop", "trade"]:
		if DiplomacySystem.has_treaty(st, c.id, o.id, type):
			t.append({"alliance": "Pakt", "coop": "Kooperation", "trade": "Abkommen"}[type])
	return " · ".join(t)


func _build_detail(c: CountryState, o: CountryState) -> void:
	var st := Game.state
	var defs := Game.defs
	var dip := DiplomacySystem.new(defs)
	var card := _card()
	var col: VBoxContainer = card.get_child(0)
	_body.add_child(card)
	var head := HBoxContainer.new()
	col.add_child(head)
	var t := GameTheme.title(o.name, 20)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var rel := DiplomacySystem.relation(st, c.id, o.id)
	head.add_child(GameTheme.label("Beziehung %+d" % roundi(rel), 15, _rel_color(rel), "SemiBold"))
	var orgs := PackedStringArray()
	for oid in ["EU", "NATO"]:
		if DiplomacySystem.in_org(st, oid, o.id):
			orgs.append(oid)
	var pers := dip.personality(o.id)
	var info := GameTheme.label("%s · Wirtschaft %s · Außenpolitik: %s" % [
		", ".join(orgs) if not orgs.is_empty() else "bündnisfrei", Fmt.bn(o.gdp), _style(pers)], 12, GameTheme.MUTED)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(info)
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 16)
	col.add_child(g)
	_kpi(g, "Unsere Exporte dorthin", "%s %% (%s)" % [Fmt.number(dip.trade_share(c.id, o.id), 1), Fmt.bn(c.exports * dip.trade_share(c.id, o.id) / 100.0)], GameTheme.TEXT,
		"Anteil an unseren Warenexporten, Schätzung nach Eurostat 2023")
	_kpi(g, "Deren Exporte zu uns", "%s %% ihrer Exporte" % Fmt.number(dip.trade_share(o.id, c.id), 1), GameTheme.TEXT)

	if st.at_war(c.id, o.id):
		col.add_child(GameTheme.label("Wir sind im Krieg. Der Handel ist unterbrochen. Frieden schließt man im Militärfenster (F5).", 13, GameTheme.BAD))
		return

	# Staatsbesuch
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	col.add_child(row)
	var visit := StateVisitCommand.new(c.id, o.id)
	var vb := GameTheme.button("Staatsbesuch (%d Kapital)" % int(StateVisitCommand.CAPITAL_COST), func(): Game.issue(StateVisitCommand.new(c.id, o.id)))
	var verr := visit.validate(st, defs)
	vb.disabled = verr != ""
	vb.tooltip_text = verr if verr != "" else "Verbessert die Beziehung für einige Zeit um etwa %d Punkte." % int(StateVisitCommand.BONUS)
	row.add_child(vb)

	# Verträge
	col.add_child(_space())
	col.add_child(GameTheme.heading("Verträge"))
	for type in ["trade", "coop", "alliance"]:
		var tt: Dictionary = defs.diplomacy["treaty_types"][type]
		var has := DiplomacySystem.has_treaty(st, c.id, o.id, type)
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 8)
		col.add_child(r)
		var nl := GameTheme.label(tt["name"], 13, GameTheme.TEXT if has else GameTheme.MUTED, "Medium")
		nl.custom_minimum_size = Vector2(150, 0)
		nl.tooltip_text = tt["desc"]
		nl.mouse_filter = Control.MOUSE_FILTER_PASS
		r.add_child(nl)
		var cmd := TreatyCommand.new(c.id, o.id, type, has)
		var err := cmd.validate(st, defs)
		var msg := GameTheme.label("besteht" if has else (err if err != "" else "%s würde zustimmen" % o.name), 12,
			GameTheme.GOOD if has or err == "" else GameTheme.MUTED)
		msg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		r.add_child(msg)
		var btn := GameTheme.button("Kündigen" if has else "Vorschlagen", func(): Game.issue(TreatyCommand.new(c.id, o.id, type, has)), "FlatButton")
		btn.disabled = err != ""
		btn.tooltip_text = tt["desc"]
		r.add_child(btn)

	# Sanktionen
	col.add_child(_space())
	col.add_child(GameTheme.heading("Sanktionen"))
	var cur := DiplomacySystem.sanction(st, c.id, o.id)
	var theirs := DiplomacySystem.sanction(st, o.id, c.id)
	if theirs > 0:
		col.add_child(GameTheme.label("%s hat gegen uns verhängt: %s" % [o.name, defs.diplomacy["sanction_levels"][theirs]["name"]], 13, GameTheme.BAD))
	if _sanction_plan < 0:
		_sanction_plan = cur
	var seg := HBoxContainer.new()
	seg.add_theme_constant_override("separation", 4)
	col.add_child(seg)
	var levels: Array = defs.diplomacy["sanction_levels"]
	for i in levels.size():
		var b := GameTheme.button(levels[i]["name"], _plan_sanction.bind(i), "FlatButton")
		b.toggle_mode = true
		b.button_pressed = i == _sanction_plan
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.tooltip_text = levels[i].get("desc", "")
		seg.add_child(b)
	var plan := _sanction_plan
	var block := float(levels[maxi(plan, theirs)]["block"])
	var lost := dip.trade_share(c.id, o.id) / 100.0 * block
	var desc := GameTheme.label("%s Unsere Exporte sinken anfangs um etwa %s %% (%s pro Jahr), %s verliert etwa %s %% seiner Exporte." % [
		levels[plan].get("desc", "Normaler Handel."), Fmt.number(lost * 100.0, 1), Fmt.bn(c.exports * lost), o.name,
		Fmt.number(dip.trade_share(o.id, c.id) * block, 1)], 12, GameTheme.MUTED)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(desc)
	if plan != cur:
		var scmd := SetSanctionCommand.new(c.id, o.id, plan)
		var serr := scmd.validate(st, defs)
		var act := HBoxContainer.new()
		act.add_theme_constant_override("separation", 8)
		col.add_child(act)
		var go := GameTheme.primary("Beschließen" if serr == "" else "Nicht möglich", func():
			Game.issue(SetSanctionCommand.new(c.id, o.id, plan))
			_sanction_plan = -1
			refresh())
		go.disabled = serr != ""
		act.add_child(go)
		if serr != "":
			var el := GameTheme.label(serr, 12, GameTheme.WARN)
			el.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			el.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			act.add_child(el)
		else:
			_preview = PreviewBox.new(func(): return [SetSanctionCommand.new(c.id, o.id, plan)], "sanction")
			col.add_child(_preview)
			_preview.invalidate(true)


func _plan_sanction(i: int) -> void:
	_sanction_plan = i
	refresh()


func _style(p: Dictionary) -> String:
	var parts := PackedStringArray()
	if float(p.get("aggression", 0.0)) >= 0.15:
		parts.append("selbstbewusst")
	if float(p.get("intervention", 0.0)) >= 0.5:
		parts.append("greift ein")
	elif float(p.get("intervention", 0.0)) < 0.15:
		parts.append("neutral")
	if float(p.get("trade", 0.0)) >= 0.8:
		parts.append("handelsorientiert")
	return ", ".join(parts) if not parts.is_empty() else "zurückhaltend"


# ---------------------------------------------------------------------------
# Hilfen
# ---------------------------------------------------------------------------

func _grid() -> GridContainer:
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 16)
	g.add_theme_constant_override("v_separation", 4)
	_body.add_child(g)
	return g


func _kpi(g: GridContainer, name: String, value: String, color: Color = GameTheme.TEXT, hint: String = "") -> void:
	var n := GameTheme.label(name, 13, GameTheme.MUTED)
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	n.tooltip_text = hint
	n.mouse_filter = Control.MOUSE_FILTER_PASS
	g.add_child(n)
	var v := GameTheme.label(value, 14, color, "Medium")
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.tooltip_text = hint
	v.mouse_filter = Control.MOUSE_FILTER_PASS
	g.add_child(v)


func _card() -> PanelContainer:
	var card := PanelContainer.new()
	card.theme_type_variation = "CardPanel"
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 5)
	card.add_child(col)
	return card


func _space() -> Control:
	var s := Control.new()
	s.custom_minimum_size = Vector2(0, 4)
	return s


static func _rel_color(v: float) -> Color:
	if v >= 40.0:
		return GameTheme.GOOD
	if v >= 0.0:
		return GameTheme.TEXT
	if v >= -40.0:
		return GameTheme.WARN
	return GameTheme.BAD


## Balken von -100 bis +100 mit Mittellinie
class _RelBar:
	extends Control
	var value := 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(80, 8)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.07))
		var mid := size.x / 2.0
		var w := size.x / 2.0 * clampf(absf(value) / 100.0, 0.0, 1.0)
		var col := DiplomacyPanel._rel_color(value)
		if value >= 0.0:
			draw_rect(Rect2(Vector2(mid, 0), Vector2(w, size.y)), col)
		else:
			draw_rect(Rect2(Vector2(mid - w, 0), Vector2(w, size.y)), col)
		draw_line(Vector2(mid, -2), Vector2(mid, size.y + 2), GameTheme.MUTED, 1.0)
