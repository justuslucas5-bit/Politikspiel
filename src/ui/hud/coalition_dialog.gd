class_name CoalitionDialog
extends Control
## Regierungsbildung: zu Spielbeginn und nach jeder Wahl stellt der Spieler seine Koalition frei zusammen.
## Zu Spielbeginn kann er außerdem das Wahlergebnis und die Wahlbeteiligung selbst festlegen; die Sitze
## werden nach dem Wahlverfahren des Landes berechnet.

var _country := ""
var _selected: Array = []
var _list: VBoxContainer
var _seats: Label
var _seat_bar: ProgressBar
var _profile: Label
var _lines: Label
var _error: Label
var _form: Button
var _title: Label
var _sub: Label
var _start_btn: Button
var _prog_box: VBoxContainer
var _prog_buttons := {}
var _prog_text: Label
var _program := "keep"
var _start_box: VBoxContainer
var _vote_sliders := {}
var _vote_labels := {}
var _turnout: HSlider
var _turnout_label: Label
var _start_info: Label


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.62)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", GameTheme.panel_box(GameTheme.PANEL_SOLID, GameTheme.BORDER, 16, 24))
	box.custom_minimum_size = Vector2(820, 0)
	center.add_child(box)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	box.add_child(col)
	col.add_child(GameTheme.heading("Regierungsbildung"))
	_title = GameTheme.title("", 28)
	col.add_child(_title)
	_sub = _wrap("", 14, GameTheme.MUTED)
	col.add_child(_sub)

	_start_btn = GameTheme.button("Wahlergebnis selbst festlegen", _toggle_start, "FlatButton")
	_start_btn.toggle_mode = true
	_start_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(_start_btn)
	_start_box = VBoxContainer.new()
	_start_box.add_theme_constant_override("separation", 6)
	_start_box.visible = false
	col.add_child(_start_box)

	# Regierungsprogramm (nur zu Spielbeginn): Ausrichtung der Regierung mit konkreten Maßnahmen
	_prog_box = VBoxContainer.new()
	_prog_box.add_theme_constant_override("separation", 6)
	col.add_child(_prog_box)
	_prog_box.add_child(GameTheme.heading("Ausrichtung der Regierung"))
	var seg := HBoxContainer.new()
	seg.add_theme_constant_override("separation", 4)
	_prog_box.add_child(seg)
	for pr in Game.defs.start_programs:
		var b := GameTheme.button(pr["name"], _pick_program.bind(String(pr["id"])), "FlatButton")
		b.toggle_mode = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		seg.add_child(b)
		_prog_buttons[pr["id"]] = b
	_prog_text = _wrap("", 13, GameTheme.MUTED)
	_prog_box.add_child(_prog_text)

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 24)
	col.add_child(body)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 4)
	_list.custom_minimum_size = Vector2(420, 0)
	body.add_child(_list)
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 8)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(right)
	right.add_child(GameTheme.heading("Mehrheit"))
	_seats = GameTheme.label("", 16, GameTheme.TEXT, "SemiBold")
	right.add_child(_seats)
	_seat_bar = ProgressBar.new()
	_seat_bar.show_percentage = false
	_seat_bar.custom_minimum_size = Vector2(0, 10)
	right.add_child(_seat_bar)
	right.add_child(GameTheme.heading("Profil"))
	_profile = GameTheme.label("", 15, GameTheme.TEXT, "Medium")
	right.add_child(_profile)
	right.add_child(GameTheme.heading("Programme der Partner"))
	_lines = _wrap("", 13)
	_lines.custom_minimum_size = Vector2(320, 0)
	right.add_child(_lines)
	_error = _wrap("", 13, GameTheme.WARN)
	right.add_child(_error)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 10)
	col.add_child(row)
	row.add_child(GameTheme.button("Vorschlag der Parteien übernehmen", _suggest, "FlatButton"))
	_form = GameTheme.primary("Regierung bilden", _confirm)
	row.add_child(_form)


func open(country_id: String) -> void:
	_country = country_id
	var c := Game.state.country(country_id)
	if c == null or c.politics.is_empty():
		return
	_selected = (c.politics["government"] as Array).duplicate()
	_title.text = "Regierung bilden · " + c.name
	_sub.text = "Wähle frei die Parteien deiner Koalition; die größte stellt den Regierungschef. " \
		+ "Die Partner blockieren nichts, aber Entscheidungen gegen ihr Programm senken das Koalitionsklima, " \
		+ "die Zustimmung und die Stabilität. Erst monatelanger Streit kann eine Koalition sprengen."
	var can_start := SetStartElectionCommand.new(country_id, {}, 70.0).validate(Game.state, Game.defs) != "Das Wahlergebnis kann nur zu Spielbeginn festgelegt werden."
	_start_btn.visible = can_start
	_prog_box.visible = can_start and not c.politics.has("start_program")
	_pick_program("keep")
	_start_btn.set_pressed_no_signal(false)
	_start_box.visible = false
	_rebuild()
	show()


# --- Eigene Startlage -------------------------------------------------------

func _toggle_start() -> void:
	_start_box.visible = _start_btn.button_pressed
	if _start_box.visible:
		_build_start()


func _build_start() -> void:
	var c := Game.state.country(_country)
	var p := c.politics
	for ch in _start_box.get_children():
		ch.queue_free()
	_vote_sliders.clear()
	_vote_labels.clear()
	var method := {"sainte_lague": "Sainte-Laguë", "dhondt": "D'Hondt", "hare": "Hare (größte Reste)", "majoritarian": "Mehrheitswahl in Wahlkreisen"}
	var info := "Stimmenanteile frei einstellen, Ausgangswerte sind die Umfragen zum Spielstart (werden auf 100 %% umgerechnet). Sitzverteilung: %s" % method.get(String(p.get("method", "dhondt")), "Verhältniswahl")
	if float(p["threshold"]) > 0.0 and p["system"] == "proportional":
		info += ", Sperrklausel %s %%" % Fmt.number(float(p["threshold"]), 1)
	_start_box.add_child(_wrap(info + ".", 13, GameTheme.MUTED))
	var g := GridContainer.new()
	g.columns = 4
	g.add_theme_constant_override("h_separation", 12)
	g.add_theme_constant_override("v_separation", 2)
	_start_box.add_child(g)
	var order: Array = (p["parties"] as Dictionary).keys()
	order.sort_custom(func(a, b): return float(p["parties"][a]["poll"]) > float(p["parties"][b]["poll"]))
	for pid in order:
		var pa: Dictionary = p["parties"][pid]
		var n := GameTheme.label(pa["name"], 14)
		n.custom_minimum_size = Vector2(220, 0)
		g.add_child(n)
		var sl := HSlider.new()
		sl.min_value = 0.0
		sl.max_value = 60.0
		sl.step = 0.1
		sl.value = float(pa.get("last_vote", pa["poll"]))
		sl.custom_minimum_size = Vector2(280, 18)
		sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sl.value_changed.connect(func(_v): _update_start())
		g.add_child(sl)
		var v := GameTheme.label("", 14)
		v.custom_minimum_size = Vector2(70, 0)
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		g.add_child(v)
		var st := GameTheme.label("", 14, GameTheme.ACCENT)
		st.custom_minimum_size = Vector2(90, 0)
		st.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		g.add_child(st)
		_vote_sliders[pid] = sl
		_vote_labels[pid] = [v, st]
	g.add_child(GameTheme.label("Wahlbeteiligung", 14, GameTheme.MUTED))
	_turnout = HSlider.new()
	_turnout.min_value = 30.0
	_turnout.max_value = 95.0
	_turnout.step = 0.5
	_turnout.value = float(p.get("turnout", 70.0))
	_turnout.custom_minimum_size = Vector2(280, 18)
	_turnout.value_changed.connect(func(_v): _update_start())
	g.add_child(_turnout)
	_turnout_label = GameTheme.label("", 14)
	_turnout_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	g.add_child(_turnout_label)
	g.add_child(Control.new())
	_start_info = _wrap("", 12, GameTheme.MUTED)
	_start_box.add_child(_start_info)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_start_box.add_child(row)
	row.add_child(GameTheme.primary("Ergebnis übernehmen", _apply_start))
	_update_start()


func _start_votes() -> Dictionary:
	var out := {}
	for pid in _vote_sliders:
		out[pid] = float(_vote_sliders[pid].value)
	return out


func _update_start() -> void:
	var c := Game.state.country(_country)
	var votes := _start_votes()
	var sum := 0.0
	for pid in votes:
		sum += float(votes[pid])
	var seats := SetStartElectionCommand.seats_for(Game.defs, c, votes)
	for pid in _vote_labels:
		var share := float(votes[pid]) / maxf(0.001, sum) * 100.0
		_vote_labels[pid][0].text = Fmt.pct(share)
		_vote_labels[pid][1].text = "%d Sitze" % int(seats.get(pid, 0))
	_turnout_label.text = Fmt.pct(_turnout.value)
	_start_info.text = "Parlament: %d Sitze, Mehrheit ab %d. Höhere Wahlbeteiligung gibt der Regierung mehr Rückhalt (politisches Kapital)." % [
		int(c.politics["seats_total"]), int(c.politics["seats_total"]) / 2 + 1]


func _apply_start() -> void:
	if Game.issue(SetStartElectionCommand.new(_country, _start_votes(), _turnout.value)):
		var c := Game.state.country(_country)
		_selected = (Game.sim.politics.form_government(c)["parties"] as Array).duplicate()
		_start_btn.set_pressed_no_signal(false)
		_start_box.visible = false
		_rebuild()


func _rebuild() -> void:
	var c := Game.state.country(_country)
	var p := c.politics
	for ch in _list.get_children():
		ch.queue_free()
	var order: Array = (p["parties"] as Dictionary).keys()
	order.sort_custom(func(a, b): return int(p["parties"][a]["seats"]) > int(p["parties"][b]["seats"]))
	for pid in order:
		var pa: Dictionary = p["parties"][pid]
		if int(pa["seats"]) == 0:
			continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var cb := CheckBox.new()
		cb.button_pressed = pid in _selected
		var blocked := ""
		if bool(pa["fragmented"]):
			blocked = "Keine einheitliche Partei."
		cb.disabled = blocked != ""
		cb.tooltip_text = blocked
		if pid in p["isolated"]:
			cb.tooltip_text = "Gilt als nicht koalitionsfähig. Eine Zusammenarbeit ist möglich, kostet aber Koalitionsklima und Ansehen."
		cb.toggled.connect(func(on: bool):
			if on and not (pid in _selected):
				_selected.append(pid)
			elif not on:
				_selected.erase(pid)
			_update())
		row.add_child(cb)
		var dot := ColorRect.new()
		dot.color = Color.html(String(pa["color"]))
		dot.custom_minimum_size = Vector2(12, 12)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(dot)
		var name_col := VBoxContainer.new()
		name_col.add_theme_constant_override("separation", -2)
		name_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_col.add_child(GameTheme.label(pa["name"], 15, GameTheme.MUTED if blocked != "" else GameTheme.TEXT, "Medium"))
		name_col.add_child(GameTheme.label(_position_text(float(pa["econ"]), float(pa["social"])), 12, GameTheme.MUTED))
		row.add_child(name_col)
		row.add_child(GameTheme.label("%d Sitze" % int(pa["seats"]), 14))
		_list.add_child(row)
	_update()


func _position_text(e: float, s: float) -> String:
	var a := "links" if e < -0.5 else ("mitte-links" if e < -0.15 else ("Mitte" if e < 0.15 else ("mitte-rechts" if e < 0.5 else "marktliberal")))
	var b := "progressiv" if s < -0.4 else ("gesellschaftlich Mitte" if s < 0.3 else "konservativ")
	return "Wirtschaft: %s · %s" % [a, b]


func _update() -> void:
	var c := Game.state.country(_country)
	var p := c.politics
	var total := int(p["seats_total"])
	var s := Coalition.seats(c, _selected) if not _selected.is_empty() else 0
	var need := total / 2 + 1
	_seats.text = "%d von %d Sitzen · Mehrheit ab %d" % [s, total, need]
	_seats.add_theme_color_override("font_color", GameTheme.GOOD if s >= need else GameTheme.WARN)
	_seat_bar.max_value = total
	_seat_bar.value = s
	if _selected.is_empty():
		_profile.text = "–"
		_lines.text = ""
	else:
		_profile.text = Coalition.profile_text(Coalition.profile(c, _selected))
		var lines := Coalition.red_lines(c, _selected)
		_lines.text = "• " + "\n• ".join(lines) if not lines.is_empty() else "Keine besonderen Wünsche."
		var mood := Coalition.start_mood(c, _selected)
		var avg := 0.0
		for pid in mood:
			avg += float(mood[pid])
		avg /= maxf(1.0, mood.size())
		_lines.text += "\nKoalitionsklima zu Beginn: %d von 100" % roundi(avg)
	var err := Coalition.check_members(c, _selected)
	var notes: Array = Coalition.warnings(c, _selected) if err == "" and not _selected.is_empty() else []
	if err == "" and s < need:
		notes.append("Minderheitsregierung: Große Reformen brauchen Stimmen der Opposition, Änderungen kosten mehr politisches Kapital, Misstrauensvoten drohen.")
	if err != "":
		_error.text = err
		_error.add_theme_color_override("font_color", GameTheme.BAD)
	else:
		_error.text = "\n".join(notes)
		_error.add_theme_color_override("font_color", GameTheme.WARN)
	_form.disabled = err != ""


func _suggest() -> void:
	var c := Game.state.country(_country)
	_selected = (Game.sim.politics.form_government(c)["parties"] as Array).duplicate()
	_rebuild()


func _confirm() -> void:
	if Coalition.check_members(Game.state.country(_country), _selected) != "":
		return
	if _prog_box.visible:
		Game.issue(StartProgramCommand.new(_country, _program))
	if Game.issue(FormGovernmentCommand.new(_country, _selected)):
		hide()


# --- Regierungsprogramm -----------------------------------------------------

func _pick_program(id: String) -> void:
	_program = id
	for k in _prog_buttons:
		_prog_buttons[k].set_pressed_no_signal(k == id)
	var c := Game.state.country(_country)
	if c == null:
		return
	var pr := StartProgramCommand.find(Game.defs, id)
	var lines := PackedStringArray()
	for law_id in pr.get("laws", {}):
		var law: Dictionary = Game.defs.law_index[law_id]
		var cur := int(c.politics["laws"][law_id])
		var lv := clampi(cur + int(pr["laws"][law_id]), 0, (law["levels"] as Array).size() - 1)
		if lv != cur:
			lines.append("%s: %s → %s" % [law["name"], law["levels"][cur]["name"], law["levels"][lv]["name"]])
	for t in pr.get("taxes", {}):
		var old := float(c.taxes.get(t, 0.0))
		var nv := clampf(old + float(pr["taxes"][t]), 0.0, 0.9)
		if nv != old:
			lines.append("%s: %s → %s" % [Game.defs.tax_index[t]["name"], Fmt.pct(old * 100.0), Fmt.pct(nv * 100.0)])
	for t in pr.get("taxes_min", {}):
		if float(c.taxes.get(t, 0.0)) < float(pr["taxes_min"][t]):
			lines.append("%s: neu %s" % [Game.defs.tax_index[t]["name"], Fmt.pct(float(pr["taxes_min"][t]) * 100.0)])
	var social := SocialSystem.new(Game.defs)
	for key in pr.get("social", {}):
		var old := float(c.social["law"][key])
		lines.append("%s: %s → %s" % [Game.defs.social_lever_index[key]["name"], social.format_value(key, old),
			social.format_value(key, old + float(pr["social"][key]))])
	for item in pr.get("budget", {}):
		lines.append("%s: %s %% des BIP" % [Game.defs.budget_index[item]["name"], Fmt.signed(float(pr["budget"][item]), 1)])
	var txt: String = pr.get("summary", "")
	if not lines.is_empty():
		txt += "\n• " + "\n• ".join(lines)
		txt += "\nWird mit der Regierung beschlossen (Koalitionsvertrag). Parteien, die weit von dieser Ausrichtung entfernt stehen, starten unzufriedener."
	_prog_text.text = txt


func _wrap(text: String, size: int, color: Color = GameTheme.TEXT) -> Label:
	var l := GameTheme.label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l
