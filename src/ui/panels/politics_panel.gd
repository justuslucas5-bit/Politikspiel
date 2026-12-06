class_name PoliticsPanel
extends SidePanel
## Politik: Regierung und Kabinett, Parlament, Gesetze, Wahlen und Stimmung.

const TABS := [["gov", "Regierung"], ["parl", "Parlament"], ["laws", "Ministerien"], ["vote", "Wahlen"]]
const EFFECT_TEXT := {
	"nat_unemp": ["Strukturelle Arbeitslosigkeit", " Pp.", false],
	"tfp": ["Produktivitätswachstum", " Pp. pro Jahr", true],
	"invest": ["Investitionen", " %", true],
	"consume": ["Konsum", " %", true],
	"labor": ["Arbeitskräfte", " %", true],
	"trade": ["Exporte", " %", true],
	"inflation": ["Inflation", " Pp.", false],
	"price_level": ["Preise (einmalig)", " %", false],
	"spend": ["Staatsausgaben", " % des BIP", false],
	"revenue": ["Staatseinnahmen", " % des BIP", true],
	"risk": ["Zinsaufschlag für Staatsanleihen", " Pp.", false],
	"confidence": ["Wirtschaftsvertrauen", "", true],
	"okun": ["Entlassungen im Abschwung", " (Anteil)", false],
	"pop_growth": ["Bevölkerungswachstum", " Pp. pro Jahr", true],
	"approval": ["Zustimmung (alle Gruppen)", " Punkte", true],
	"capital": ["Politisches Kapital pro Monat", " (Anteil)", true],
	"scandal": ["Skandalrisiko", " (Anteil)", false],
	"unrest": ["Unruhe", " Punkte", false],
	"strike": ["Streikneigung", " (Anteil)", false],
	"low_wage": ["Löhne der Geringverdiener (Kaufkraft, Kosten für Betriebe)", " % der Lohnsumme", true],
	"labor_cost": ["Lohnkosten der Unternehmen", " % der Lohnsumme", false],
	"rent": ["Mieten", " %", false],
	"mil_readiness": ["Einsatzbereitschaft der Armee", " (Anteil)", true],
}

var _tab := "gov"
var _tab_buttons := {}
var _body: VBoxContainer
var _law_cat := "Alle"          ## Unterthema innerhalb des Ressorts ("Alle" = alles)
var _ministry := "labor"        ## ausgewähltes Ressort im Gesetzesfenster
var _pkg_open := false
var _pkg_note := ""
var _sel_law := ""
var _sel_level := -1
var _open_ministry := ""


func _init() -> void:
	super("Politik")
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
	return "Staat"


func _set_tab(t: String) -> void:
	_tab = t
	refresh()


func refresh() -> void:
	var c := player()
	if c == null or c.politics.is_empty():
		return
	set_title("Politik · " + c.name)
	for k in _tab_buttons:
		_tab_buttons[k].set_pressed_no_signal(k == _tab)
	for ch in _body.get_children():
		ch.queue_free()
	match _tab:
		"gov": _build_gov(c)
		"parl": _build_parl(c)
		"laws": _build_laws(c)
		"vote": _build_vote(c)


# ---------------------------------------------------------------------------
# Regierung
# ---------------------------------------------------------------------------

func _build_gov(c: CountryState) -> void:
	var p := c.politics
	var gt: Dictionary = Game.defs.government_types[p["gov_type"]]
	_body.add_child(GameTheme.heading("Regierungsform"))
	_body.add_child(GameTheme.label(gt["name"], 16, GameTheme.TEXT, "SemiBold"))
	_body.add_child(_wrap(gt["desc"], 13, GameTheme.MUTED))

	_body.add_child(_gap(4))
	_body.add_child(GameTheme.heading("Regierung"))
	var gov_seats := PoliticsSystem.government_seats(c)
	var total := int(p["seats_total"])
	for pid in p["government"]:
		var pa: Dictionary = p["parties"][pid]
		var row := _party_row(pa, "%d Sitze%s" % [pa["seats"], "  · führt die Regierung" if pid == p["head"] else ""])
		_body.add_child(row)
	for pid in p["support"]:
		_body.add_child(_party_row(p["parties"][pid], "toleriert die Regierung", 0.6))
	var maj := gov_seats * 2 > total
	_body.add_child(_meter("Sitze der Regierung", float(gov_seats) / total, "%d von %d (%s)" % [gov_seats, total,
		"Mehrheit" if maj else "Minderheitsregierung"], GameTheme.GOOD if maj else GameTheme.WARN, 0.5))

	# Koalitionsklima und Stabilität
	_body.add_child(_gap(4))
	_body.add_child(GameTheme.heading("Koalitionsklima und Stabilität"))
	var mood: Dictionary = p.get("mood", {})
	var fair := PoliticsSystem.portfolio_fairness(c)
	var exits: Dictionary = p.get("exit_months", {})
	for pid in (p["government"] as Array) + (p["support"] as Array):
		var mv := float(mood.get(pid, 65.0))
		var col := GameTheme.GOOD if mv >= 60.0 else (GameTheme.WARN if mv >= Coalition.MOOD_EXIT_HINT else GameTheme.BAD)
		var info := "%d / 100" % roundi(mv)
		if fair.has(pid):
			info += " · Ressorts %s" % ("gerecht" if absf(float(fair[pid]) - 1.0) < 0.25 else ("zu wenige" if float(fair[pid]) < 1.0 else "viele"))
		if int(exits.get(pid, 0)) > 0:
			info += " · droht mit Ausstieg"
		var mm := _meter(PoliticsSystem.party_name(c, pid), mv / 100.0, info, col)
		mm.tooltip_text = "Sinkt bei Entscheidungen gegen das Programm der Partei und bei zu wenigen Ressorts; erholt sich langsam.\nBleibt es %d Monate unter %d, verlässt die Partei die Koalition. Eine einzelne Entscheidung kostet höchstens %d Punkte." % [
			PoliticsSystem.MOOD_EXIT_MONTHS, int(PoliticsSystem.MOOD_EXIT), int(Coalition.MAX_HIT)]
		_body.add_child(mm)
	var stab := Coalition.stability(c)
	var sm := _meter("Stabilität der Regierung", stab / 100.0, "%d / 100" % roundi(stab), GameTheme.GOOD if stab >= 60.0 else (GameTheme.WARN if stab >= 35.0 else GameTheme.BAD))
	sm.tooltip_text = "Koalitionsklima (nach Sitzen gewichtet), eigene Mehrheit und Zustimmung. Instabile Regierungen bringen große Reformen schwerer durchs Parlament."
	_body.add_child(sm)
	_body.add_child(_wrap("Wahlbeteiligung bei der letzten Wahl: %s" % Fmt.pct(float(p.get("turnout", 70.0))), 12, GameTheme.MUTED))

	_body.add_child(_gap(4))
	_body.add_child(GameTheme.heading("Politisches Kapital"))
	var cap := float(p["capital"])
	var m := _meter("Verfügbar", cap / PoliticsSystem.CAPITAL_MAX, "%d / %d" % [floori(cap), int(PoliticsSystem.CAPITAL_MAX)], GameTheme.GOLD)
	m.tooltip_text = "Wächst jeden Monat, schneller bei hoher Zustimmung und mit eigener Mehrheit.\nWird für Gesetze, Ministerwechsel und Neuwahlen gebraucht. Skandale und Proteste kosten Kapital."
	_body.add_child(m)

	var row2 := HBoxContainer.new()
	var ne: Array = p["next_election"]
	var months := int(ne[0]) * 12 + int(ne[1]) - (Game.state.date.year * 12 + Game.state.date.month)
	var el := GameTheme.label("Nächste Wahl: %s %d (in %d Monaten)%s" % [_month_name(int(ne[1])), int(ne[0]), maxi(0, months),
		"  · vorgezogen" if p["early"] else ""], 14)
	el.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row2.add_child(el)
	if gt["early_election"] and not p["early"]:
		var b := GameTheme.button("Neuwahl ansetzen", func(): Game.issue(CallElectionCommand.new(c.id)))
		b.tooltip_text = "Kostet %d Kapital. Gewählt wird in zwei Monaten." % int(CallElectionCommand.COST)
		row2.add_child(b)
	_body.add_child(row2)

	_body.add_child(_gap(4))
	_body.add_child(GameTheme.heading("Kabinett"))
	_body.add_child(_wrap("Du verteilst die Ressorts auf die Koalitionsparteien und ernennst die Minister. Kompetente Minister verbessern ihr Ressort (z. B. Finanzen senken die Zinsen). Wenig loyale Minister streiten öffentlich, manche neigen zu Skandalen. Wer ein Ressort verliert oder insgesamt zu wenige hat, wird unzufrieden.", 12, GameTheme.MUTED))
	for mid in PoliticsSystem.MINISTRIES:
		_body.add_child(_minister_row(c, mid))
		if _open_ministry == mid:
			_body.add_child(_candidates(c, mid))


func _minister_row(c: CountryState, mid: String) -> Control:
	var mi: Dictionary = c.politics["cabinet"][mid]
	var card := PanelContainer.new()
	card.theme_type_variation = "CardPanel"
	var row := HBoxContainer.new()
	card.add_child(row)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	col.add_child(GameTheme.label(PoliticsSystem.MINISTRIES[mid], 11, GameTheme.MUTED, "SemiBold"))
	var nm := HBoxContainer.new()
	nm.add_child(_dot(Color.html(String(c.politics["parties"][mi["party"]]["color"]))))
	nm.add_child(GameTheme.label(mi["name"], 15, GameTheme.TEXT, "Medium"))
	col.add_child(nm)
	row.add_child(_stars("Kompetenz", int(mi["competence"])))
	row.add_child(_stars("Loyalität", int(mi["loyalty"])))
	var risk := float(mi["scandal"])
	var rl := GameTheme.label("Skandal\n" + ("hoch" if risk > 0.7 else ("mittel" if risk > 0.4 else "gering")), 11,
		GameTheme.BAD if risk > 0.7 else GameTheme.MUTED)
	rl.custom_minimum_size = Vector2(52, 0)
	row.add_child(rl)
	var b := GameTheme.button("Schließen" if _open_ministry == mid else "Ersetzen", func():
		_open_ministry = "" if _open_ministry == mid else mid
		refresh(), "FlatButton")
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(b)
	return card


func _candidates(c: CountryState, mid: String) -> Control:
	var box := VBoxContainer.new()
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 18)
	m.add_child(box)
	box.add_child(GameTheme.label("Kandidaten (Wechsel kostet %d Kapital):" % int(AppointMinisterCommand.COST), 12, GameTheme.MUTED))
	for cand in Game.sim.politics.candidates(Game.state, c, mid):
		var row := HBoxContainer.new()
		row.add_child(_dot(Color.html(String(c.politics["parties"][cand["party"]]["color"]))))
		var n := GameTheme.label("%s (%s)" % [cand["name"], PoliticsSystem.party_name(c, cand["party"])], 13)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		n.clip_text = true
		row.add_child(n)
		row.add_child(_stars("", int(cand["competence"])))
		row.add_child(_stars("", int(cand["loyalty"])))
		var cd: Dictionary = cand
		row.add_child(GameTheme.button("Ernennen", func():
			if Game.issue(AppointMinisterCommand.new(c.id, mid, cd)):
				_open_ministry = ""
			refresh()))
		box.add_child(row)
	return m


# ---------------------------------------------------------------------------
# Parlament
# ---------------------------------------------------------------------------

func _build_parl(c: CountryState) -> void:
	var p := c.politics
	var h := Hemicycle.new()
	h.set_parliament(c)
	_body.add_child(h)
	var sys := "Mehrheitswahlrecht" if p["system"] == "majoritarian" else "Verhältniswahlrecht"
	if p["system"] != "majoritarian" and float(p["threshold"]) > 0.0:
		sys += " mit %s-Hürde" % Fmt.pct(float(p["threshold"]), 1 if fmod(float(p["threshold"]), 1.0) > 0.0 else 0)
	_body.add_child(GameTheme.label(sys, 12, GameTheme.MUTED))
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 4)
	_body.add_child(grid)
	for t in ["Partei", "Sitze", "Umfrage", "Rolle"]:
		grid.add_child(GameTheme.label(t, 11, GameTheme.MUTED, "SemiBold"))
	var order: Array = p["parties"].keys()
	order.sort_custom(func(a, b): return int(p["parties"][a]["seats"]) * 1000 + float(p["parties"][a]["poll"]) \
		> int(p["parties"][b]["seats"]) * 1000 + float(p["parties"][b]["poll"]))
	for pid in order:
		var pa: Dictionary = p["parties"][pid]
		var nm := HBoxContainer.new()
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.add_child(_dot(Color.html(String(pa["color"]))))
		var l := GameTheme.label(pa["name"], 14)
		l.tooltip_text = "Wirtschaft: %s · Gesellschaft: %s" % [_pos_text(float(pa["econ"]), true), _pos_text(float(pa["social"]), false)]
		l.mouse_filter = Control.MOUSE_FILTER_PASS
		nm.add_child(l)
		grid.add_child(nm)
		grid.add_child(GameTheme.label(str(pa["seats"]), 14))
		grid.add_child(GameTheme.label(Fmt.pct(float(pa["poll"])), 14))
		var role := "Regierung" if pid in p["government"] else ("Tolerierung" if pid in p["support"] else "Opposition")
		if pid in p["isolated"]:
			role += " · isoliert"
		grid.add_child(GameTheme.label(role, 13, GameTheme.ACCENT if pid in p["government"] else GameTheme.MUTED))
	_bills_section(c)
	_templates_section(c)


# ---------------------------------------------------------------------------
# Gesetze
# ---------------------------------------------------------------------------

func _build_laws(c: CountryState) -> void:
	var p := c.politics
	if not PoliticsSystem.MINISTRIES.has(_ministry):
		_ministry = "labor"
	var top := HBoxContainer.new()
	top.add_child(GameTheme.label("Wähle ein Ministerium. Jedes Ressort hat eigene Gesetze.", 12, GameTheme.MUTED))
	var cap := GameTheme.label("Kapital: %d" % floori(float(p["capital"])), 14, GameTheme.GOLD, "SemiBold")
	cap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top.add_child(cap)
	_body.add_child(top)
	# Ressortwahl als Kacheln: Name, Zahl der Gesetze, davon geändert
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	for mid in PoliticsSystem.MINISTRIES:
		var n := 0
		var changed := 0
		for law in Game.defs.laws:
			if law.get("ministry", "") == mid:
				n += 1
				if int(p["laws"][law["id"]]) != int(p["law_start"][law["id"]]):
					changed += 1
		var txt := "%s  ·  %d" % [PoliticsSystem.MINISTRIES[mid], n]
		if changed > 0:
			txt += "  (%d geändert)" % changed
		var b := GameTheme.button(txt, func():
			_ministry = mid
			_law_cat = "Alle"
			_sel_law = ""
			refresh(), "FlatButton")
		b.toggle_mode = true
		b.set_pressed_no_signal(_ministry == mid)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(b)
	_body.add_child(grid)
	if not Legislation.draft.is_empty():
		_body.add_child(_package_card(c))

	# Abschnitt des gewählten Ressorts: Minister, Unterthemen, Gesetze
	_body.add_child(_gap(4))
	_body.add_child(GameTheme.heading("Ministerium für " + String(PoliticsSystem.MINISTRIES[_ministry])))
	if p["cabinet"].has(_ministry):
		_body.add_child(_minister_row(c, _ministry))
		if _open_ministry == _ministry:
			_body.add_child(_candidates(c, _ministry))
	var cats := ["Alle"]
	for law in Game.defs.laws:
		if law.get("ministry", "") == _ministry and not (law["category"] in cats):
			cats.append(law["category"])
	if not (_law_cat in cats):
		_law_cat = "Alle"
	if cats.size() > 2:
		var seg := HBoxContainer.new()
		seg.add_theme_constant_override("separation", 4)
		for cat in cats:
			var cb := GameTheme.button(cat, func():
				_law_cat = cat
				refresh(), "FlatButton")
			cb.toggle_mode = true
			cb.set_pressed_no_signal(_law_cat == cat)
			seg.add_child(cb)
		_body.add_child(seg)
	# nach Unterthema gruppiert, in der Reihenfolge des ersten Auftretens
	for cat in cats.slice(1):
		if _law_cat != "Alle" and cat != _law_cat:
			continue
		if cats.size() > 2:
			_body.add_child(_gap(2))
			_body.add_child(GameTheme.label(String(cat).to_upper(), 11, GameTheme.MUTED, "SemiBold"))
		for law in Game.defs.laws:
			if law.get("ministry", "") != _ministry or law["category"] != cat:
				continue
			_body.add_child(_law_row(c, law))
			if _sel_law == law["id"]:
				_body.add_child(_law_detail(c, law))


func _law_row(c: CountryState, law: Dictionary) -> Control:
	var p := c.politics
	var cur := int(p["laws"][law["id"]])
	var b := Button.new()
	b.theme_type_variation = "FlatButton"
	b.custom_minimum_size = Vector2(0, 34)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.toggle_mode = true
	b.set_pressed_no_signal(_sel_law == law["id"])
	b.tooltip_text = law["desc"]
	var id: String = law["id"]
	b.pressed.connect(func():
		_sel_law = "" if _sel_law == id else id
		_sel_level = -1
		refresh())
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 10
	row.offset_right = -10
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	var n := GameTheme.label(law["name"], 14)
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(n)
	var changed := cur != int(p["law_start"][law["id"]])
	var v := GameTheme.label(level_name(c, law, cur), 14, GameTheme.ACCENT if changed else GameTheme.MUTED, "Medium")
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(v)
	return b


func _law_detail(c: CountryState, law: Dictionary) -> Control:
	var p := c.politics
	var id: String = law["id"]
	var cur := int(p["laws"][id])
	var card := PanelContainer.new()
	card.theme_type_variation = "CardPanel"
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	card.add_child(col)
	col.add_child(_wrap(law["desc"], 13, GameTheme.MUTED))
	# Stufen als Leiste; nur Nachbarstufen sind wählbar
	var lv := HBoxContainer.new()
	lv.add_theme_constant_override("separation", 4)
	col.add_child(lv)
	var levels: Array = law["levels"]
	for i in levels.size():
		var b := GameTheme.button(String(levels[i]["name"]).replace(" vom Medianlohn", ""), func(): _sel_level = i; refresh())
		b.toggle_mode = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_text = true
		b.tooltip_text = level_name(c, law, i)
		b.add_theme_font_size_override("font_size", 12)
		b.set_pressed_no_signal(i == cur or i == _sel_level)
		b.disabled = absi(i - cur) != 1 and i != cur
		if i == cur:
			b.tooltip_text += " (aktuell)"
		lv.add_child(b)
	if _sel_level < 0 or _sel_level == cur:
		col.add_child(GameTheme.label("Wähle eine benachbarte Stufe, um die Wirkung und die erwartete Abstimmung zu sehen.", 12, GameTheme.MUTED))
		return card
	_bill_sheet(c, col, [{"law": id, "level": _sel_level}])
	# Handeln
	var lg := Legislation.new(Game.defs)
	var items := [{"law": id, "level": _sel_level}]
	var cost := lg.cost(c, items)
	var since := Game.state.date.month_index() - int(p["law_changed"].get(id, -999))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	col.add_child(row)
	var info := GameTheme.label("Kosten: %d Kapital" % ceili(cost), 13, GameTheme.GOLD)
	info.tooltip_text = "Ein Drittel beim Einbringen, der Rest bei Annahme. Scheitert die Vorlage oder ziehst du sie zurück, ist das erste Drittel verloren."
	info.mouse_filter = Control.MOUSE_FILTER_PASS
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(info)
	var lvl := _sel_level
	var err := lg.validate_items(c, items, Game.state)
	if since < PoliticsSystem.LAW_COOLDOWN_MONTHS:
		info.text = "Gerade geändert. Wieder möglich in %d Monaten." % (PoliticsSystem.LAW_COOLDOWN_MONTHS - since)
		info.add_theme_color_override("font_color", GameTheme.MUTED)
		return card
	if err != "":
		info.text = err
		info.add_theme_color_override("font_color", GameTheme.MUTED)
		return card
	var in_pkg := false
	for it in Legislation.draft:
		if it.get("law", "") == id:
			in_pkg = true
	var pk := GameTheme.button("Aus dem Paket" if in_pkg else "Zum Reformpaket", func():
		for i in range(Legislation.draft.size() - 1, -1, -1):
			if Legislation.draft[i].get("law", "") == id:
				Legislation.draft.remove_at(i)
		if not in_pkg:
			Legislation.draft.append({"law": id, "level": lvl})
		refresh())
	pk.tooltip_text = "Mehrere Gesetze gemeinsam einbringen: eine Abstimmung, 15 % weniger Kapital, aber jede Partei wägt das ganze Paket ab."
	row.add_child(pk)
	if Game.defs.government_types[p["gov_type"]]["decree"]:
		var dcost := PoliticsSystem.new(Game.defs).law_cost(c, id) * 1.5
		var d := GameTheme.button("Per Dekret", func(): _submit(c, id, lvl, true))
		d.tooltip_text = "Sofort und ohne Abstimmung durchsetzen. Kostet %d Kapital, Zustimmung und erzeugt Unruhe." % ceili(dcost)
		d.disabled = float(p["capital"]) < dcost
		row.add_child(d)
	var go := GameTheme.primary("Vorlage einbringen", func(): _submit(c, id, lvl, false))
	go.disabled = float(p["capital"]) < cost
	go.tooltip_text = "Das Parlament berät einen Monat und stimmt dann ab. Bis dahin kannst du verhandeln oder die Vorlage zurückziehen (Reiter Parlament)."
	row.add_child(go)
	return card


## Gesetzesvorlage mit allen Angaben: alter und neuer Stand, betroffene Gruppen, Wirkungskette,
## Folgen kurz-, mittel- und langfristig (Haushalt, BIP, Beliebtheit), Verbände, erwartete Zustimmung
func _bill_sheet(c: CountryState, col: VBoxContainer, items: Array) -> void:
	var lg := Legislation.new(Game.defs)
	var delta := lg.effect_delta(c, items)
	# Gilt heute und neu
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 12)
	col.add_child(g)
	for t in ["Gesetz", "Gilt heute", "Neu"]:
		g.add_child(GameTheme.label(t, 11, GameTheme.MUTED, "SemiBold"))
	for it in items:
		var cols := lg.item_columns(c, it)
		if Legislation.item_type(it) == "law":
			var law: Dictionary = Game.defs.law_index[it["law"]]
			cols = [law["name"], level_name(c, law, int(c.politics["laws"][it["law"]])), level_name(c, law, int(it["level"]))]
		var n := GameTheme.label(cols[0], 13)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g.add_child(n)
		g.add_child(GameTheme.label(cols[1], 13, GameTheme.MUTED))
		g.add_child(GameTheme.label(cols[2], 13, GameTheme.ACCENT, "Medium"))
	# Betroffene Bevölkerungsgruppen
	var grp := []
	for gid in delta["groups"]:
		var d := float(delta["groups"][gid])
		if absf(d) >= 0.5:
			grp.append([d, gid])
	grp.sort_custom(func(a, b): return absf(a[0]) > absf(b[0]))
	if not grp.is_empty():
		col.add_child(GameTheme.heading("Betroffene Bevölkerungsgruppen"))
		var gg := GridContainer.new()
		gg.columns = 2
		gg.add_theme_constant_override("h_separation", 16)
		col.add_child(gg)
		for e in grp:
			var n := GameTheme.label(String(Game.defs.group_index[e[1]]["name"]), 13)
			n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			gg.add_child(n)
			gg.add_child(GameTheme.label(Fmt.signed(float(e[0]), 0) + " Punkte Zufriedenheit", 13, GameTheme.good_bad(float(e[0])), "Medium"))
	# Wirkungskette (was das Gesetz im Modell verändert)
	var rest := delta.duplicate(true)
	rest.erase("groups")
	var mech := _effect_lines({}, rest)
	if not mech.is_empty():
		col.add_child(GameTheme.heading("Wirkungskette im Modell"))
		var eg := GridContainer.new()
		eg.columns = 2
		eg.add_theme_constant_override("h_separation", 16)
		col.add_child(eg)
		for e in mech:
			var n := GameTheme.label(e[0], 13)
			n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			eg.add_child(n)
			eg.add_child(GameTheme.label(e[1], 13, e[2], "Medium"))
		col.add_child(_wrap("Volle Wirkung, sie baut sich über Monate auf. Was daraus für Löhne, Preise, Jobs und Steuern folgt, rechnet die Simulation; das zeigt die Prognose.", 11, GameTheme.MUTED))
	# Folgen kurz-, mittel- und langfristig
	col.add_child(GameTheme.heading("Erwartete Folgen: Haushalt, BIP, Beliebtheit"))
	var its := items.duplicate(true)
	var fc := PreviewBox.new(func() -> Array: return its, "law")
	col.add_child(fc)
	fc.invalidate(true)
	fc.auto_start("%s|%d|%s" % [c.id, Game.state.date.month_index(), JSON.stringify(its)])
	# Verbände
	var reac := lg.reactions(delta)
	col.add_child(GameTheme.heading("Verbände und Interessengruppen"))
	if reac.is_empty():
		col.add_child(GameTheme.label("Kein Verband bezieht deutlich Stellung.", 13, GameTheme.MUTED))
	for r in reac.slice(0, 7):
		var sc := float(r["score"])
		var word := _reaction_word(sc)
		if sc < -0.45:
			word += " (Proteste" + (", Streik)" if bool(r["strike"]) else ")")
		col.add_child(_bar(String(r["name"]), absf(sc), word, GameTheme.GOOD if sc > 0 else GameTheme.BAD))
	# Erwartete Zustimmung
	var t := lg.tally(c, items)
	col.add_child(GameTheme.heading("Erwartete Abstimmung"))
	var total := int(c.politics["seats_total"])
	col.add_child(_meter("Ja-Stimmen", float(t["yes"]) / total, "%d Ja · %d Nein" % [t["yes"], t["no"]],
		GameTheme.GOOD if t["passed"] else GameTheme.BAD, 0.5))
	var parts := []
	for pid in t["by_party"]:
		parts.append("%s %s" % [PoliticsSystem.party_name(c, pid), "✓" if t["by_party"][pid] else "✗"])
	col.add_child(_wrap(" · ".join(parts) + ". Verbände beeinflussen Parteien, die ihnen nahestehen. Im Parlament kannst du mit Zugeständnissen Stimmen gewinnen.", 12, GameTheme.MUTED))


## Name einer Stufe; beim Mindestlohn mit Betrag in Euro je Stunde (aus der Lohnsumme der Simulation
## geschätzt: mittlerer Bruttostundenlohn etwa 56 % der Arbeitnehmerentgelte je Arbeitsstunde, 1.350 Stunden im Jahr)
static func level_name(c: CountryState, law: Dictionary, idx: int) -> String:
	var lv: Dictionary = law["levels"][idx]
	var n := String(lv["name"])
	if lv.has("median_share") and float(lv["median_share"]) > 0.0:
		var emp := SectorSystem.employed_total(c)
		if emp > 0.0:
			var median := 0.56 * c.wages * 1e9 / (emp * 1e6 * 1350.0)
			n += " (≈ %s €/Std.)" % Fmt.number(median * float(lv["median_share"]), 2)
	return n


static func _reaction_word(sc: float) -> String:
	if sc > 0.6:
		return "unterstützt stark"
	if sc > 0.2:
		return "unterstützt"
	if sc > 0.0:
		return "eher dafür"
	if sc > -0.2:
		return "eher dagegen"
	if sc > -0.6:
		return "lehnt ab"
	return "massiver Widerstand"


func _submit(c: CountryState, law_id: String, level: int, decree: bool) -> void:
	var ok := false
	if decree:
		ok = Game.issue(ChangeLawCommand.new(c.id, law_id, level, true))
	else:
		ok = Game.issue(IntroduceBillCommand.new(c.id, [{"law": law_id, "level": level}]))
	if ok:
		_sel_level = -1
		for i in range(Legislation.draft.size() - 1, -1, -1):
			if Legislation.draft[i].get("law", "") == law_id:
				Legislation.draft.remove_at(i)
	refresh()


## Reformpaket in Arbeit: mehrere Gesetze, eine Abstimmung
func _package_card(c: CountryState) -> Control:
	var lg := Legislation.new(Game.defs)
	# Gesetze, die inzwischen anders stehen, fallen aus dem Paket
	for i in range(Legislation.draft.size() - 1, -1, -1):
		var it: Dictionary = Legislation.draft[i]
		if Legislation.item_type(it) == "law" and absi(int(it["level"]) - int(c.politics["laws"][it["law"]])) != 1:
			Legislation.draft.remove_at(i)
	var card := PanelContainer.new()
	card.theme_type_variation = "CardPanel"
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	card.add_child(col)
	var n := Legislation.draft.size()
	col.add_child(GameTheme.heading("%s (%d %s)" % [_package_title(), n, "Änderung" if n == 1 else "Änderungen"], GameTheme.GOLD))
	if Legislation.draft.is_empty():
		return card
	for it in Legislation.draft.duplicate():
		var row := HBoxContainer.new()
		var l := GameTheme.label(lg.item_text(c, it), 13)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.clip_text = true
		row.add_child(l)
		row.add_child(GameTheme.button("✕", func():
			Legislation.draft.erase(it)
			refresh(), "FlatButton"))
		col.add_child(row)
	var open := GameTheme.button("Ganze Vorlage ansehen" if not _pkg_open else "Vorlage zuklappen", func():
		_pkg_open = not _pkg_open
		refresh(), "FlatButton")
	col.add_child(open)
	if _pkg_open:
		_bill_sheet(c, col, Legislation.draft)
	var t := lg.tally(c, Legislation.draft)
	var cost := lg.cost(c, Legislation.draft)
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 6)
	col.add_child(row2)
	var info := GameTheme.label("%d Kapital · erwartet %d Ja, %d Nein" % [ceili(cost), t["yes"], t["no"]], 13,
		GameTheme.GOOD if t["passed"] else GameTheme.BAD)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row2.add_child(info)
	row2.add_child(GameTheme.button("Verwerfen", func():
		Legislation.draft.clear()
		Legislation.draft_title = ""
		_pkg_note = ""
		refresh(), "FlatButton"))
	var err := lg.validate_items(c, Legislation.draft, Game.state)
	var go := GameTheme.primary("Paket einbringen", func():
		if Game.issue(IntroduceBillCommand.new(c.id, Legislation.draft.duplicate(true), _package_title())):
			Legislation.draft.clear()
			Legislation.draft_title = ""
			_pkg_note = ""
			_pkg_open = false
		refresh())
	go.disabled = err != "" or float(c.politics["capital"]) < cost
	go.tooltip_text = err if err != "" else "Eine Abstimmung über alle Gesetze. Mehr als zwei Gesetze: zwei Monate Beratung."
	row2.add_child(go)
	return card


## Fertige Reformpakete: laden die Änderungen ins Reformpaket, dort lässt sich alles anpassen
func _templates_section(c: CountryState) -> void:
	_body.add_child(_gap(4))
	_body.add_child(GameTheme.heading("Reformpakete schnüren"))
	var intro := GameTheme.label("Mehrere Gesetze, Steuern und Sozialleistungen in einer Abstimmung. Wähle einen Vorschlag als Grundlage, "
		+ "dann kannst du Teile entfernen oder in den Ministerien, im Haushalt und im Sozialfenster weitere hinzufügen.", 12, GameTheme.MUTED)
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.add_child(intro)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	for pkg in Game.defs.packages:
		var b := GameTheme.button(String(pkg["name"]), func():
			var res := Legislation.new(Game.defs).template_items(c, pkg, Game.state)
			Legislation.draft.clear()
			for it in res["items"]:
				Legislation.add_to_draft(it)
			Legislation.draft_title = String(pkg["name"])
			_pkg_note = ""
			if not (res["skipped"] as Array).is_empty():
				_pkg_note = "Nicht möglich und weggelassen: " + "; ".join(res["skipped"])
			_pkg_open = false
			refresh(), "FlatButton")
		b.tooltip_text = String(pkg["desc"])
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(b)
	_body.add_child(grid)
	if _pkg_note != "":
		var n := GameTheme.label(_pkg_note, 12, GameTheme.WARN)
		n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_body.add_child(n)
	if not Legislation.draft.is_empty():
		_body.add_child(_package_card(c))


func _package_title() -> String:
	if Legislation.draft_title != "":
		return Legislation.draft_title
	var mins := []
	for it in Legislation.draft:
		var mid: String = {"tax": "finance", "social": "labor"}.get(Legislation.item_type(it), "")
		if mid == "":
			mid = String(Game.defs.law_index[it["law"]].get("ministry", ""))
		var m := String(PoliticsSystem.MINISTRIES.get(mid, ""))
		if m != "" and not (m in mins):
			mins.append(m)
	return "Reformpaket " + " und ".join(mins.slice(0, 2)) + (" u. a." if mins.size() > 2 else "")


## Vorlagen im Parlament: Abstimmungstermin, erwartetes Ergebnis, Zugeständnisse, Zurückziehen
func _bills_section(c: CountryState) -> void:
	var lg := Legislation.new(Game.defs)
	var open := lg.open_bills(c)
	_body.add_child(_gap(4))
	_body.add_child(GameTheme.heading("Vorlagen in Beratung"))
	if open.is_empty():
		_body.add_child(GameTheme.label("Keine. Gesetze bringst du im Reiter Ministerien ein.", 13, GameTheme.MUTED))
	for bill in open:
		var card := PanelContainer.new()
		card.theme_type_variation = "CardPanel"
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 6)
		card.add_child(col)
		_body.add_child(card)
		var vm := int(bill["vote_month"])
		col.add_child(GameTheme.label(String(bill["title"]), 15, GameTheme.TEXT, "Medium"))
		col.add_child(GameTheme.label("Abstimmung Anfang %s %d" % [_month_name(vm % 12 + 1), vm / 12], 12, GameTheme.MUTED))
		for it in bill["items"]:
			col.add_child(GameTheme.label("• " + lg.item_text(c, it), 12))
		var t := lg.tally(c, bill["items"], bill["concessions"])
		var total := int(c.politics["seats_total"])
		col.add_child(_meter("Erwartet", float(t["yes"]) / total, "%d Ja · %d Nein" % [t["yes"], t["no"]],
			GameTheme.GOOD if t["passed"] else GameTheme.BAD, 0.5))
		# Zugeständnisse an Parteien, die (noch) dagegen sind, nach Nähe sortiert
		var cands := []
		for pid in t["by_party"]:
			if not t["by_party"][pid] and not bill["concessions"].has(pid):
				cands.append([float(t["margin"][pid]), pid])
		cands.sort_custom(func(a, b): return a[0] > b[0])
		if not cands.is_empty():
			col.add_child(GameTheme.label("Verhandeln: Zugeständnis (Übergangsfristen, Ausnahmen, ein Projekt der Partei)", 12, GameTheme.MUTED))
			var flow := HFlowContainer.new()
			flow.add_theme_constant_override("h_separation", 4)
			flow.add_theme_constant_override("v_separation", 4)
			col.add_child(flow)
			for cd in cands.slice(0, 4):
				var pid: String = cd[1]
				var k := lg.concession_cost(c, bill, pid)
				var t2 := lg.tally(c, bill["items"], _with(bill["concessions"], pid))
				var b := GameTheme.button("%s · %d Kapital" % [PoliticsSystem.party_name(c, pid), ceili(k)], func():
					Game.issue(ConcessionCommand.new(c.id, int(bill["id"]), pid))
					refresh(), "FlatButton")
				b.tooltip_text = "Danach stimmt %s %s." % [PoliticsSystem.party_name(c, pid), "zu" if t2["by_party"].get(pid, false) else "wahrscheinlich trotzdem nicht zu"]
				b.disabled = float(c.politics["capital"]) < k
				flow.add_child(b)
		if not bill["concessions"].is_empty():
			var names := []
			for pid in bill["concessions"]:
				names.append(PoliticsSystem.party_name(c, pid))
			col.add_child(GameTheme.label("Zugesagt: " + ", ".join(names), 12, GameTheme.GOLD))
		var wd := GameTheme.button("Zurückziehen", func():
			Game.issue(WithdrawBillCommand.new(c.id, int(bill["id"])))
			refresh(), "FlatButton")
		col.add_child(wd)
	var done := []
	for b in c.politics.get("bills", []):
		if b["status"] != "reading":
			done.append(b)
	if not done.is_empty():
		_body.add_child(GameTheme.heading("Zuletzt entschieden"))
		for i in range(done.size() - 1, maxi(-1, done.size() - 6), -1):
			var b: Dictionary = done[i]
			var st: String = {"passed": "angenommen", "failed": "gescheitert", "withdrawn": "zurückgezogen"}.get(b["status"], "")
			if b.has("yes"):
				st += " %d:%d" % [b["yes"], b["no"]]
			_body.add_child(GameTheme.label("%s  (%s)" % [b["title"], st], 12, GameTheme.TEXT if b["status"] == "passed" else GameTheme.BAD))


static func _with(d: Dictionary, key: String) -> Dictionary:
	var out := d.duplicate()
	out[key] = true
	return out


func _effect_lines(from: Dictionary, to: Dictionary) -> Array:
	var out := []
	for k in EFFECT_TEXT:
		var d := float(to.get(k, 0.0)) - float(from.get(k, 0.0))
		if absf(d) < 0.0001:
			continue
		var spec: Array = EFFECT_TEXT[k]
		var good: bool = (d > 0.0) == bool(spec[2])
		var dec := 2 if absf(d) < 0.1 else 1
		out.append([spec[0], Fmt.signed(d, dec) + spec[1], GameTheme.GOOD if good else GameTheme.BAD])
	for sub in ["issues", "groups"]:
		var a: Dictionary = from.get(sub, {})
		var b: Dictionary = to.get(sub, {})
		var keys := {}
		for key in a:
			keys[key] = true
		for key in b:
			keys[key] = true
		for key in keys:
			var d := float(b.get(key, 0.0)) - float(a.get(key, 0.0))
			if absf(d) < 0.0001:
				continue
			if sub == "groups":
				out.append(["Zufriedenheit " + String(Game.defs.group_index[key]["name"]), Fmt.signed(d, 0) + " Punkte",
					GameTheme.good_bad(d)])
			else:
				out.append(["Bewertung " + String(Game.defs.issues.get(key, key)), Fmt.signed(d * 100.0, 0) + " Punkte",
					GameTheme.good_bad(d)])
	var sa: Dictionary = from.get("sector", {})
	var sb: Dictionary = to.get("sector", {})
	var skeys := {}
	for key in sa:
		skeys[key] = true
	for key in sb:
		skeys[key] = true
	for key in skeys:
		var d := float(sb.get(key, 0.0)) - float(sa.get(key, 0.0))
		if absf(d) < 0.0001:
			continue
		var sid := String(key).trim_suffix("_cap")
		var sname := sid
		for sec in Game.defs.sectors:
			if sec["id"] == sid:
				sname = String(sec["name"])
		var what := "Kapazität " if String(key).ends_with("_cap") else "Exporte "
		out.append([what + sname, Fmt.signed(d * 100.0, 1) + " %", GameTheme.good_bad(d)])
	return out


# ---------------------------------------------------------------------------
# Wahlen und Stimmung
# ---------------------------------------------------------------------------

func _build_vote(c: CountryState) -> void:
	var p := c.politics
	_body.add_child(GameTheme.heading("Aktuelle Umfrage"))
	var order: Array = p["parties"].keys()
	order.sort_custom(func(a, b): return float(p["parties"][a]["poll"]) > float(p["parties"][b]["poll"]))
	var last: Dictionary = (p["elections"] as Array).back()["votes"] if not (p["elections"] as Array).is_empty() else {}
	var top_poll := float(p["parties"][order[0]]["poll"])
	for pid in order:
		var pa: Dictionary = p["parties"][pid]
		var txt := Fmt.pct(float(pa["poll"]))
		if last.has(pid):
			txt += "  (%s)" % Fmt.signed(float(pa["poll"]) - float(last[pid]))
		_body.add_child(_bar(pa["name"], float(pa["poll"]) / maxf(1.0, top_poll), txt, Color.html(String(pa["color"]))))
	_body.add_child(_wrap("In Klammern: Veränderung seit der letzten Wahl. Unzufriedene Gruppen wenden sich von der Regierung ab und den Parteien zu, die ihnen politisch nahestehen.", 12, GameTheme.MUTED))

	_body.add_child(_gap(4))
	_body.add_child(GameTheme.heading("Stimmung im Land"))
	var u := float(p["unrest"])
	var um := _meter("Unruhe", u / 50.0, "%s (%s)" % [Fmt.number(u, 1), "ruhig" if u < 5 else ("angespannt" if u < 15 else "explosiv")],
		GameTheme.GOOD if u < 5 else (GameTheme.WARN if u < 15 else GameTheme.BAD))
	um.tooltip_text = "Entsteht, wenn Gruppen sehr unzufrieden sind (unter 35 Punkten). Ab etwa 6 drohen Proteste, Streiks kosten Wirtschaftsleistung."
	_body.add_child(um)
	var pressure: Dictionary = p.get("pressure", {})
	var worst := []
	for gid in pressure:
		if float(pressure[gid]) > 0.01:
			worst.append([float(pressure[gid]), gid])
	worst.sort_custom(func(a, b): return a[0] > b[0])
	if worst.is_empty():
		_body.add_child(GameTheme.label("Keine Gruppe ist so unzufrieden, dass sie protestiert.", 13, GameTheme.MUTED))
	for w in worst.slice(0, 3):
		_body.add_child(GameTheme.label("• %s sind unzufrieden (%s von 100 Punkten)" % [Game.defs.group_index[w[1]]["name"],
			Fmt.number(float(c.groups[w[1]]["satisfaction"]), 0)], 13, GameTheme.WARN))

	if not (p["elections"] as Array).is_empty():
		var e: Dictionary = (p["elections"] as Array).back()
		_body.add_child(_gap(4))
		_body.add_child(GameTheme.heading("Letzte Wahl · " + String(e["date"])))
		var res := []
		var vorder: Array = e["votes"].keys()
		vorder.sort_custom(func(a, b): return float(e["votes"][a]) > float(e["votes"][b]))
		for pid in vorder.slice(0, 6):
			res.append("%s %s (%d)" % [PoliticsSystem.party_name(c, pid), Fmt.pct(float(e["votes"][pid])), int(e["seats"][pid])])
		_body.add_child(_wrap(" · ".join(res), 13))

	var votes: Array = p["votes"]
	if not votes.is_empty():
		_body.add_child(_gap(4))
		_body.add_child(GameTheme.heading("Letzte Abstimmungen"))
		for i in range(votes.size() - 1, maxi(-1, votes.size() - 7), -1):
			var v: Dictionary = votes[i]
			var how := "per Dekret" if v["how"] == "decree" else ("angenommen %d:%d" % [v["yes"], v["no"]] if v["passed"] else "abgelehnt %d:%d" % [v["yes"], v["no"]])
			# Gesetze haben Stufen; Haushalts- und Sozialreformen stehen nur als Text im Protokoll
			var what := String(v["law"])
			var law: Dictionary = Game.defs.law_index.get(v["law"], {})
			if not law.is_empty():
				var levels: Array = law["levels"]
				what = "%s → %s" % [law["name"], levels[clampi(int(v["to"]), 0, levels.size() - 1)]["name"]]
			_body.add_child(GameTheme.label("%s  %s  (%s)" % [v["date"], what, how], 12,
				GameTheme.TEXT if v["passed"] else GameTheme.BAD))


# ---------------------------------------------------------------------------
# Bausteine
# ---------------------------------------------------------------------------

func _party_row(pa: Dictionary, info: String, alpha: float = 1.0) -> Control:
	var row := HBoxContainer.new()
	row.modulate.a = alpha
	row.add_child(_dot(Color.html(String(pa["color"]))))
	var n := GameTheme.label(pa["name"], 15, GameTheme.TEXT, "Medium")
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(n)
	row.add_child(GameTheme.label(info, 13, GameTheme.MUTED))
	return row


func _meter(name: String, frac: float, value: String, color: Color, marker: float = -1.0) -> Control:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 3)
	col.mouse_filter = Control.MOUSE_FILTER_PASS
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var n := GameTheme.label(name, 13, GameTheme.MUTED)
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(n)
	top.add_child(GameTheme.label(value, 13, GameTheme.TEXT, "Medium"))
	col.add_child(top)
	var bar := _BarRect.new()
	bar.frac = clampf(frac, 0.0, 1.0)
	bar.color = color
	bar.marker = marker
	col.add_child(bar)
	return col


func _bar(name: String, frac: float, value: String, color: Color) -> Control:
	var row := HBoxContainer.new()
	var n := GameTheme.label(name, 13)
	n.custom_minimum_size = Vector2(190, 0)
	n.clip_text = true
	row.add_child(n)
	var bar := _BarRect.new()
	bar.frac = clampf(frac, 0.0, 1.0)
	bar.color = color
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(bar)
	var v := GameTheme.label(value, 13, GameTheme.TEXT, "Medium")
	v.custom_minimum_size = Vector2(110, 0)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(v)
	return row


func _stars(title: String, n: int) -> Control:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	col.custom_minimum_size = Vector2(70, 0)
	if title != "":
		col.add_child(GameTheme.label(title, 10, GameTheme.MUTED))
	var s := ""
	for i in 5:
		s += "●" if i < n else "○"
	var col_c := GameTheme.GOOD if n >= 4 else (GameTheme.BAD if n <= 1 else GameTheme.TEXT)
	col.add_child(GameTheme.label(s, 12, col_c))
	return col


func _dot(col: Color) -> Control:
	var d := Panel.new()
	d.custom_minimum_size = Vector2(10, 10)
	d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	d.add_theme_stylebox_override("panel", GameTheme.flat(col, Color.TRANSPARENT, 5, 0, 0))
	return d


func _wrap(text: String, size: int, color: Color = GameTheme.TEXT) -> Label:
	var l := GameTheme.label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _gap(h: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	return c


func _pos_text(v: float, econ: bool) -> String:
	if econ:
		return "links" if v < -0.3 else ("marktliberal" if v > 0.3 else "Mitte")
	return "progressiv" if v < -0.3 else ("konservativ" if v > 0.3 else "Mitte")


func _month_name(m: int) -> String:
	return ["Januar", "Februar", "März", "April", "Mai", "Juni", "Juli", "August", "September", "Oktober",
		"November", "Dezember"][m - 1]


class _BarRect:
	extends Control
	var frac := 0.0
	var color := GameTheme.ACCENT
	var marker := -1.0

	func _init() -> void:
		custom_minimum_size = Vector2(0, 8)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.07))
		draw_rect(Rect2(Vector2.ZERO, Vector2(size.x * frac, size.y)), color)
		if marker >= 0.0:
			draw_line(Vector2(size.x * marker, -2), Vector2(size.x * marker, size.y + 2), GameTheme.TEXT, 1.5)
