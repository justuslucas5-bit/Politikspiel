class_name BudgetPanel
extends SidePanel
## Staatshaushalt mit Reitern: Überblick (Saldo, Schulden, Refinanzierung, Einnahmen), Ausgaben je
## Ressort mit Unterposten, Steuern und Freibeträge.

var _summary := {}
var _revenue := {}
var _sliders := {}
var _values := {}
var _interest: Label
var _law_spend: Label
var _world_spend: Label
var _proj_spend: Label
var _preview: Label
var _apply_btn: Button
var _names := {}
var _prog_boxes := {}
var _prog_sliders := {}      ## Programm-ID -> HSlider (Anteil am Ressort, 0 bis 100)
var _prog_values := {}


const TABS := [["overview", "Überblick"], ["spending", "Ausgaben"], ["taxes", "Steuern"]]
const REVENUE_ROWS := [["income", "Einkommensteuer"], ["social", "Sozialabgaben"], ["corporate", "Körperschaftsteuer"],
	["trade", "Gewerbesteuer"], ["vat", "Mehrwertsteuer"], ["capital_gains", "Kapitalertragsteuer"], ["energy", "Energiesteuer"],
	["excise", "Verbrauchsteuern"], ["wealth", "Vermögensteuer"], ["inheritance", "Erbschaftsteuer"], ["property", "Grundsteuer"],
	["other", "Sonstige Einnahmen"], ["laws", "Durch Gesetze (z. B. CO2-Preis)"]]

var _tab := "overview"
var _tab_buttons := {}
var _pages := {}
var _taxes: TaxEditor
var _forecast: PreviewBox


func _init() -> void:
	super("Staatshaushalt")
	custom_minimum_size = Vector2(620, 0)
	var seg := HBoxContainer.new()
	seg.add_theme_constant_override("separation", 4)
	content.add_child(seg)
	for t in TABS:
		var b := GameTheme.button(t[1], _set_tab.bind(t[0]), "FlatButton")
		b.toggle_mode = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		seg.add_child(b)
		_tab_buttons[t[0]] = b
	var root := content
	for t in TABS:
		var page := VBoxContainer.new()
		page.add_theme_constant_override("separation", 8)
		page.visible = t[0] == _tab
		root.add_child(page)
		_pages[t[0]] = page
	content = _pages["overview"]
	var grid := add_grid()
	for row in [
		["revenue", "Einnahmen", "Summe aller Steuern und Abgaben pro Jahr"],
		["spending", "Ausgaben", "Summe aller Ausgaben inklusive Zinsen pro Jahr"],
		["deficit", "Neuverschuldung (Defizit)", "Ausgaben minus Einnahmen. Muss jedes Jahr mit neuen Krediten bezahlt werden."],
		["primary", "Primärsaldo", "Einnahmen minus Ausgaben ohne Zinsen. Positiv heißt: Der Staat finanziert seine laufenden Aufgaben selbst und leiht nur noch für die Zinsen."],
		["interest", "Zinsausgaben", "Zinsen auf alle Staatsschulden pro Jahr"],
	]:
		_summary[row[0]] = add_kpi(grid, row[1], row[2])
	add_section("Schulden und Refinanzierung")
	var dgrid := add_grid()
	for row in [
		["debt", "Staatsschulden", "Gesamte Schulden des Staates"],
		["avg_rate", "Durchschnittszins der Schulden", "Mittlerer Zins aller laufenden Anleihen. Folgt dem Marktzins nur langsam, weil alte Anleihen erst nach und nach auslaufen."],
		["new_rate", "Zins für neue Anleihen", "So viel muss der Staat heute für zehnjährige Anleihen zahlen: Leitzins, Inflationserwartung und Risikoaufschlag."],
		["maturity", "Durchschnittliche Laufzeit", "Je länger die Laufzeit, desto langsamer wirken steigende Zinsen auf den Haushalt."],
		["rollover", "Refinanzierungsbedarf pro Jahr", "Auslaufende Anleihen plus Neuverschuldung: So viel muss sich der Staat jedes Jahr am Markt neu leihen."],
		["rating", "Bonität", "Bewertung der Kreditwürdigkeit. Schlechtere Bonität heißt höhere Zinsen."],
	]:
		_summary[row[0]] = add_kpi(dgrid, row[1], row[2])
	add_section("Einnahmen")
	var rgrid := add_grid()
	for row in REVENUE_ROWS:
		_revenue[row[0]] = add_kpi(rgrid, row[1], "Anteil an den Einnahmen siehe Tooltip")

	content = _pages["taxes"]
	_taxes = TaxEditor.new()
	content.add_child(_taxes)

	content = _pages["spending"]
	add_section("Ausgaben in % des BIP")
	var hint := GameTheme.label("Ausgaben werden als Anteil an der Wirtschaftsleistung geplant. Viele wirken erst nach Jahren. Klicke auf ein Ressort, um seine Unterposten zu sehen und das Geld darin umzuverteilen. Renten und Soziales folgen aus den Sozialgesetzen (Sozialstaat, F6).", 13, GameTheme.MUTED)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(hint)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 2)
	content.add_child(list)
	for item in Game.defs.budget_items:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		list.add_child(row)
		var id: String = item["id"]
		var has_progs: bool = Game.defs.ministry_programs.has(id)
		var n := GameTheme.button(("▸ " if has_progs else "   ") + String(item["name"]), _toggle_ministry.bind(id), "FlatButton")
		n.alignment = HORIZONTAL_ALIGNMENT_LEFT
		n.custom_minimum_size = Vector2(190, 0)
		n.tooltip_text = "%s\nWirkung: %s\nVolle Wirkung nach etwa %s Jahren" % [item["name"], item["effect"], Fmt.number(float(item["lag_years"]), 1)]
		row.add_child(n)
		_names[id] = n
		var s := HSlider.new()
		s.min_value = 0.0
		s.max_value = float(item["max_pct"])
		s.step = 0.0
		s.custom_minimum_size = Vector2(150, 20)
		s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		s.value_changed.connect(func(_v): _update_preview())
		row.add_child(s)
		var v := GameTheme.label("", 14)
		v.custom_minimum_size = Vector2(130, 0)
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(v)
		_sliders[id] = s
		_values[id] = v
		if has_progs:
			var box := VBoxContainer.new()
			box.add_theme_constant_override("separation", 2)
			box.visible = false
			list.add_child(box)
			_prog_boxes[id] = box
	var igrid := add_grid()
	_interest = add_kpi(igrid, "Zinsen auf Staatsschulden", "Ergibt sich aus Schuldenstand und Zinsniveau. Nicht direkt einstellbar.")
	_law_spend = add_kpi(igrid, "Mehrkosten durch Gesetze", "Ausgaben, die durch geänderte Gesetze entstehen (z. B. Grundeinkommen, früheres Rentenalter). Negativ = Einsparung.")
	_world_spend = add_kpi(igrid, "Krieg, Wiederaufbau, Flüchtlinge", "Kosten, die aus der Außenpolitik entstehen. Einzelheiten im Fenster Außenpolitik (F7).")
	_proj_spend = add_kpi(igrid, "Bauprojekte", "Baustellen und Betrieb fertiger Anlagen (Windparks, Wohnungen, Bahnstrecken ...). Einzelheiten im Fenster Bauprojekte.")
	_preview = GameTheme.label("", 13, GameTheme.MUTED)
	_preview.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(_preview)
	_forecast = PreviewBox.new(_planned, "budget")
	content.add_child(_forecast)
	var btns := HBoxContainer.new()
	content.add_child(btns)
	_apply_btn = GameTheme.primary("Haushalt beschließen", _apply)
	btns.add_child(_apply_btn)
	btns.add_child(GameTheme.button("Zurücksetzen", _reset))
	content = root


func refresh() -> void:
	var c := player()
	if c == null:
		return
	set_title("Staatshaushalt · " + c.name)
	for k in _tab_buttons:
		_tab_buttons[k].set_pressed_no_signal(k == _tab)
	var y := c.gdp
	_summary["revenue"].text = "%s (%s)" % [Fmt.bn(c.total_revenue), Fmt.pct(c.total_revenue / y * 100.0)]
	_summary["spending"].text = "%s (%s)" % [Fmt.bn(c.total_spending), Fmt.pct(c.total_spending / y * 100.0)]
	var d := c.deficit_pct()
	_summary["deficit"].text = "%s (%s)" % [Fmt.bn(c.deficit), Fmt.pct(d)]
	_summary["deficit"].add_theme_color_override("font_color", GameTheme.BAD if d > 3.0 else (GameTheme.GOOD if d < 0.0 else GameTheme.TEXT))
	var interest := float(c.spending.get("interest", 0.0))
	var primary := c.total_revenue - (c.total_spending - interest)
	_summary["primary"].text = "%s (%s)" % [("+" if primary >= 0.0 else "−") + Fmt.bn(absf(primary)), Fmt.signed(primary / y * 100.0) + " %"]
	_summary["primary"].add_theme_color_override("font_color", GameTheme.good_bad(primary))
	_summary["interest"].text = "%s (%s, %s der Einnahmen)" % [Fmt.bn(interest), Fmt.pct(interest / y * 100.0, 1), Fmt.pct(interest / maxf(1.0, c.total_revenue) * 100.0, 0)]
	_summary["debt"].text = "%s (%s)" % [Fmt.bn(c.debt), Fmt.pct(c.debt_ratio() * 100.0, 0)]
	_summary["avg_rate"].text = Fmt.pct(c.avg_debt_rate, 2)
	_summary["new_rate"].text = Fmt.pct(c.bond_yield, 2)
	_summary["new_rate"].add_theme_color_override("font_color", GameTheme.BAD if c.bond_yield > c.avg_debt_rate + 1.0 else GameTheme.TEXT)
	var mat := float(c.calib.get("maturity", 7.0))
	_summary["maturity"].text = Fmt.number(mat, 1) + " Jahre"
	var roll := c.debt / mat + maxf(0.0, c.deficit)
	_summary["rollover"].text = "%s (%s)" % [Fmt.bn(roll), Fmt.pct(roll / y * 100.0)]
	_summary["rating"].text = FinanceSystem.rating(c) + ("" if FinanceSystem.access_open(c) else "  · kein Marktzugang")
	_summary["rating"].add_theme_color_override("font_color", GameTheme.TEXT if FinanceSystem.access_open(c) else GameTheme.BAD)
	for id in _revenue:
		var v: float = c.revenue.get(id, 0.0)
		_revenue[id].text = "%s (%s)" % [Fmt.bn(v), Fmt.pct(v / y * 100.0, 2 if v / y < 0.01 else 1)]
		_revenue[id].tooltip_text = "%s der Einnahmen" % Fmt.pct(v / c.total_revenue * 100.0)
	_taxes.reset()
	_law_spend.text = Fmt.bn(c.spending.get("laws", 0.0))
	_proj_spend.text = Fmt.bn(float(c.spending.get("projects", 0.0)))
	_world_spend.text = Fmt.bn(float(c.spending.get("war", 0.0)) + float(c.spending.get("rebuild", 0.0)) + float(c.spending.get("refugees", 0.0)))
	_reset()


func _set_tab(t: String) -> void:
	_tab = t
	for k in _pages:
		_pages[k].visible = k == t
	refresh()


func _reset() -> void:
	var c := player()
	if c == null:
		return
	for id in _sliders:
		var r := FiscalRules.budget_range(Game.defs, c, id)
		var s: HSlider = _sliders[id]
		var wait := FiscalRules.cooldown_left(Game.state, c, "budget_" + id)
		s.editable = wait == 0 and not id in SetSocialCommand.LAW_DRIVEN
		s.min_value = r.x
		s.max_value = r.y
		s.set_value_no_signal(float(c.budget[id]))
		s.tooltip_text = ("Gerade geändert: wieder änderbar in %d Monat(en)" % wait) if wait > 0 else \
			"Pro Beschluss höchstens ±%s %% des BIP" % Fmt.number(FiscalRules.budget_step(c, id), 2)
		if id in SetSocialCommand.LAW_DRIVEN:
			s.tooltip_text = "Ergibt sich aus den Sozialgesetzen (Empfänger × Leistung). Ändern über Sozialstaat (F6)."
	_update_preview()


func _changed() -> Dictionary:
	var c := player()
	var out := {}
	for id in _sliders:
		var v: float = _sliders[id].value
		if absf(v - float(c.budget[id])) > 0.001:
			out[id] = v
	return out


func _update_preview() -> void:
	var c := player()
	if c == null:
		return
	var ypot_n := c.potential_real * c.price_level
	var delta := 0.0
	for id in _sliders:
		var v: float = _sliders[id].value
		var old: float = c.budget[id]
		delta += (v - old) / 100.0 * ypot_n
		var l: Label = _values[id]
		l.text = "%s  %s" % [Fmt.pct(v, 2), Fmt.bn(c.spending.get(id, 0.0) * (v / old if old > 0.0 else 1.0))]
		var eff := float(c.budget_eff.get(id, old))
		l.tooltip_text = "Beschlossen: %s des BIP\nTatsächlich ausgegeben: %s des BIP (Ministerien setzen Änderungen über mehrere Monate um)" % [Fmt.pct(old, 2), Fmt.pct(eff, 2)]
		l.mouse_filter = Control.MOUSE_FILTER_PASS
		l.add_theme_color_override("font_color", GameTheme.ACCENT if absf(v - old) > 0.001 else GameTheme.TEXT)
	var changed := _changed()
	_apply_btn.disabled = changed.is_empty()
	_forecast.invalidate(not changed.is_empty())
	if changed.is_empty():
		_preview.text = ""
	else:
		var new_deficit := (c.deficit + delta) / c.gdp * 100.0
		var cost := 0.0
		var blocks := []
		for id in changed:
			cost += FiscalRules.budget_cost(c, id, changed[id])
			var ct := Coalition.conflict_text(c, Coalition.budget_conflicts(c, id, changed[id]))
			if ct != "":
				blocks.append(Game.defs.budget_name(id) + ": " + ct)
			var vt := Parliament.budget_forecast(c, id, changed[id])
			if vt != "":
				blocks.append(Game.defs.budget_name(id) + ": " + vt)
		var cap := FiscalRules.capital(c)
		_preview.text = "Geplante Änderung: %s %s pro Jahr. Defizit danach etwa %s des BIP (ohne Folgewirkungen). Kosten: %d politisches Kapital (vorhanden: %d)." % [
			"Mehrausgaben" if delta >= 0.0 else "Einsparungen", Fmt.bn(absf(delta)), Fmt.pct(new_deficit), ceili(cost), int(cap)]
		if not blocks.is_empty():
			_preview.text += "\n" + "\n".join(blocks)
		_preview.add_theme_color_override("font_color", GameTheme.BAD if cost > cap else (GameTheme.GOLD if not blocks.is_empty() else GameTheme.MUTED))
		_apply_btn.disabled = cost > cap


func _planned() -> Array:
	var c := player()
	var out := []
	var ch := _changed()
	for id in ch:
		out.append(SetBudgetCommand.new(c.id, id, ch[id]))
	return out


func _apply() -> void:
	var c := player()
	var ok := 0
	for id in _changed():
		if Game.issue(SetBudgetCommand.new(c.id, id, _sliders[id].value)):
			ok += 1
	if ok > 0:
		EventBus.notification.emit(c.id, "Haushaltsänderung beschlossen. Die Ministerien setzen sie in den nächsten Monaten um.", 0)
	refresh()


func _toggle_ministry(id: String) -> void:
	if not _prog_boxes.has(id):
		return
	var box: VBoxContainer = _prog_boxes[id]
	box.visible = not box.visible
	_names[id].text = ("▾ " if box.visible else "▸ ") + Game.defs.budget_name(id)
	if box.visible:
		_build_programs(id)


## Unterposten eines Ressorts: Anteile verschieben (höchstens 15 Prozentpunkte je Beschluss)
func _build_programs(ministry: String) -> void:
	var c := player()
	var box: VBoxContainer = _prog_boxes[ministry]
	for ch in box.get_children():
		ch.queue_free()
	var card := PanelContainer.new()
	card.theme_type_variation = "CardPanel"
	box.add_child(card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	card.add_child(col)
	var cur: Dictionary = c.programs.get(ministry, {})
	var wait := FiscalRules.cooldown_left(Game.state, c, "prog_" + ministry)
	for pid in Game.defs.ministry_programs[ministry]:
		var p: Dictionary = Game.defs.program_index[pid]
		var row := HBoxContainer.new()
		col.add_child(row)
		var l := GameTheme.label(p["name"], 13)
		l.custom_minimum_size = Vector2(190, 0)
		l.clip_text = true
		l.mouse_filter = Control.MOUSE_FILTER_PASS
		l.tooltip_text = "%s\n%s\nVolle Wirkung nach etwa %s Jahren" % [p["desc"], Game.sim.economy.programs.describe_effects(p), Fmt.number(float(p["lag_years"]), 1)]
		row.add_child(l)
		var s := HSlider.new()
		var share := float(cur.get(pid, p["share"]))
		s.min_value = maxf(0.0, share - SetProgramsCommand.MAX_SHIFT) * 100.0
		s.max_value = minf(1.0, share + SetProgramsCommand.MAX_SHIFT) * 100.0
		s.step = 1.0
		s.value = roundf(share * 100.0)
		s.editable = wait == 0 and not ministry in SetSocialCommand.LAW_DRIVEN
		s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		s.value_changed.connect(func(_v): _update_programs(ministry))
		row.add_child(s)
		var v := GameTheme.label("", 13)
		v.custom_minimum_size = Vector2(130, 0)
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(v)
		_prog_sliders[pid] = s
		_prog_values[pid] = v
	var foot := HBoxContainer.new()
	col.add_child(foot)
	var info := GameTheme.label("", 12, GameTheme.MUTED)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.name = "Info"
	foot.add_child(info)
	var b := GameTheme.button("Aufteilung beschließen", func():
		var shares := {}
		var sum := 0.0
		for pid in Game.defs.ministry_programs[ministry]:
			sum += float(_prog_sliders[pid].value)
		for pid in Game.defs.ministry_programs[ministry]:
			shares[pid] = float(_prog_sliders[pid].value) / sum
		if Game.issue(SetProgramsCommand.new(c.id, ministry, shares)):
			EventBus.notification.emit(c.id, "%s neu aufgeteilt." % Game.defs.budget_name(ministry), 0)
		_build_programs(ministry))
	b.name = "Apply"
	b.disabled = wait > 0 or ministry in SetSocialCommand.LAW_DRIVEN
	b.visible = not ministry in SetSocialCommand.LAW_DRIVEN
	foot.add_child(b)
	if wait > 0:
		info.text = "Gerade neu aufgeteilt: wieder möglich in %d Monat(en)." % wait
	_update_programs(ministry)


func _update_programs(ministry: String) -> void:
	var c := player()
	var sum := 0.0
	for pid in Game.defs.ministry_programs[ministry]:
		sum += float(_prog_sliders[pid].value)
	var total := float(c.spending.get(ministry, 0.0))
	for pid in Game.defs.ministry_programs[ministry]:
		var share := float(_prog_sliders[pid].value) / maxf(1.0, sum)
		var cur := float(c.programs.get(ministry, {}).get(pid, 0.0))
		var lbl: Label = _prog_values[pid]
		lbl.text = "%s  %s" % [Fmt.pct(share * 100.0, 0), Fmt.bn(total * share)]
		lbl.add_theme_color_override("font_color", GameTheme.ACCENT if absf(share - cur) > 0.005 else GameTheme.TEXT)
	var box: VBoxContainer = _prog_boxes[ministry]
	var info: Label = box.find_child("Info", true, false)
	if info and ministry in SetSocialCommand.LAW_DRIVEN:
		info.text = "Diese Aufteilung ergibt sich aus den Sozialgesetzen. Ändern über Sozialstaat (F6)."
	elif info and FiscalRules.cooldown_left(Game.state, c, "prog_" + ministry) == 0:
		info.text = "Anteile werden auf 100 %% umgerechnet. Höchstens ±15 Prozentpunkte je Programm und Beschluss, kostet %d politisches Kapital." % int(SetProgramsCommand.CAPITAL_COST)


func category() -> String:
	return "Finanzen"
