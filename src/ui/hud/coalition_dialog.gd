class_name CoalitionDialog
extends Control
## Regierungsbildung: zu Spielbeginn und nach jeder Wahl stellt der Spieler seine Koalition zusammen.
## Die Koalition bestimmt das Profil der Regierung und welche Vorhaben die Partner mittragen.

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
	right.add_child(GameTheme.heading("Rote Linien der Partner"))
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
	_sub.text = "Wähle die Parteien deiner Koalition. Die größte Partei stellt den Regierungschef. " \
		+ "Die Partner tragen nur mit, was zu ihrem Programm passt: Eine wirtschaftsliberale Koalition blockiert " \
		+ "starke Steuererhöhungen und neue Sozialausgaben, eine linke Koalition Kürzungen im Sozialstaat."
	_rebuild()
	show()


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
		if pid in p["isolated"]:
			blocked = "Nicht koalitionsfähig: alle anderen Parteien lehnen eine Zusammenarbeit ab."
		elif bool(pa["fragmented"]):
			blocked = "Keine einheitliche Partei."
		cb.disabled = blocked != ""
		cb.tooltip_text = blocked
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
		_lines.text = "• " + "\n• ".join(lines) if not lines.is_empty() else "Keine besonderen Einschränkungen."
	var err := Coalition.check_members(c, _selected)
	if err == "" and s < need:
		_error.text = "Minderheitsregierung: Gesetze brauchen Stimmen der Opposition, Haushaltsänderungen kosten doppelt so viel politisches Kapital, Misstrauensvoten drohen."
		_error.add_theme_color_override("font_color", GameTheme.WARN)
	else:
		_error.text = err
		_error.add_theme_color_override("font_color", GameTheme.BAD)
	_form.disabled = err != ""


func _suggest() -> void:
	var c := Game.state.country(_country)
	_selected = (Game.sim.politics.form_government(c)["parties"] as Array).duplicate()
	_rebuild()


func _confirm() -> void:
	if Game.issue(FormGovernmentCommand.new(_country, _selected)):
		hide()


func _wrap(text: String, size: int, color: Color = GameTheme.TEXT) -> Label:
	var l := GameTheme.label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l
