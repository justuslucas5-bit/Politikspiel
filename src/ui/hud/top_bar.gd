class_name TopBar
extends PanelContainer
## Leiste oben: Land, Datum, Zeitsteuerung und die wichtigsten Kennzahlen als "Chips"
## mit Trendpfeil (Vergleich zum Vormonat).

signal menu_pressed

## Kennzahl, Titel, ob "höher ist besser" (für die Pfeilfarbe; 0 = neutral)
const STATS := [
	["gdp", "BIP", 1], ["growth", "Wachstum", 1], ["inflation", "Inflation", -1],
	["unemployment", "Arbeitslos", -1], ["deficit", "Defizit", -1], ["debt", "Schulden", -1],
	["approval", "Zustimmung", 1], ["capital", "Kapital", 1], ["election", "Wahl in", 0],
]

var _flag: Panel
var _country: Label
var _gov: Label
var _date: Label
var _pause: Button
var _pause_icon: UiIcon
var _pips: Array[Panel] = []
var _stats := {}


func _init() -> void:
	var sb := GameTheme.flat(GameTheme.PANEL, Color.TRANSPARENT, 0, 14, 8)
	sb.border_width_bottom = 1
	sb.border_color = GameTheme.BORDER
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 12
	add_theme_stylebox_override("panel", sb)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	add_child(row)

	# Land: farbiges Abzeichen + Name + kleiner Untertitel
	_flag = Panel.new()
	_flag.custom_minimum_size = Vector2(6, 38)
	_flag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_flag)
	var name_box := VBoxContainer.new()
	name_box.add_theme_constant_override("separation", -2)
	name_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_gov = GameTheme.label("REGIERUNG", 10, GameTheme.MUTED, "SemiBold")
	_gov.add_theme_font_override("font", GameTheme.spaced_font("SemiBold", 2))
	name_box.add_child(_gov)
	_country = GameTheme.label("", 19, GameTheme.TEXT, "Bold")
	name_box.add_child(_country)
	row.add_child(name_box)
	_gap(row, 8)

	# Zeit-Pille: Pause, Datum, Geschwindigkeit
	var pill := PanelContainer.new()
	pill.add_theme_stylebox_override("panel", GameTheme.flat(GameTheme.PANEL_LIGHT, GameTheme.BORDER, 20, 6, 4))
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(pill)
	var prow := HBoxContainer.new()
	prow.add_theme_constant_override("separation", 8)
	pill.add_child(prow)
	_pause = _round_button(func(): Game.toggle_pause(), "Pause / Weiter (Leertaste)")
	_pause_icon = UiIcon.new("play", 14)
	_pause_icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_icon.custom_minimum_size = Vector2.ZERO
	_pause_icon.offset_left = 8
	_pause_icon.offset_top = 8
	_pause_icon.offset_right = -8
	_pause_icon.offset_bottom = -8
	_pause.add_child(_pause_icon)
	prow.add_child(_pause)
	_date = GameTheme.label("", 15, GameTheme.TEXT, "SemiBold")
	_date.custom_minimum_size = Vector2(150, 0)
	_date.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prow.add_child(_date)
	var minus := _round_button(func(): Game.set_speed(Game.speed - 1), "Langsamer (Taste -)")
	minus.text = "−"
	prow.add_child(minus)
	var pips := HBoxContainer.new()
	pips.add_theme_constant_override("separation", 3)
	pips.tooltip_text = "Geschwindigkeit (Tasten 1 bis 5)"
	pips.mouse_filter = Control.MOUSE_FILTER_PASS
	for i in 5:
		var p := Panel.new()
		p.custom_minimum_size = Vector2(5, 8 + i * 2)
		p.size_flags_vertical = Control.SIZE_SHRINK_END
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pips.add_child(p)
		_pips.append(p)
	var pip_wrap := MarginContainer.new()
	pip_wrap.add_theme_constant_override("margin_bottom", 9)
	pip_wrap.add_child(pips)
	prow.add_child(pip_wrap)
	var plus := _round_button(func(): Game.set_speed(Game.speed + 1), "Schneller (Taste +)")
	plus.text = "+"
	prow.add_child(plus)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)

	for s in STATS:
		var chip := PanelContainer.new()
		chip.add_theme_stylebox_override("panel", GameTheme.flat(GameTheme.PANEL_LIGHT, Color.TRANSPARENT, 10, 10, 4))
		chip.mouse_filter = Control.MOUSE_FILTER_STOP
		chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", -2)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.add_child(box)
		var t := GameTheme.label(s[1].to_upper(), 9, GameTheme.MUTED, "SemiBold")
		t.add_theme_font_override("font", GameTheme.spaced_font("SemiBold", 1))
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(t)
		var vrow := HBoxContainer.new()
		vrow.add_theme_constant_override("separation", 4)
		vrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(vrow)
		var v := GameTheme.label("–", 15, GameTheme.TEXT, "SemiBold")
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vrow.add_child(v)
		var arrow := GameTheme.label("", 11, GameTheme.MUTED, "Bold")
		arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		vrow.add_child(arrow)
		row.add_child(chip)
		_stats[s[0]] = [chip, v, arrow, s[2]]
	_gap(row, 4)
	var menu := Button.new()
	menu.theme_type_variation = "FlatButton"
	menu.custom_minimum_size = Vector2(40, 40)
	menu.tooltip_text = "Menü (Esc)"
	menu.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	menu.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	menu.pressed.connect(func(): menu_pressed.emit())
	var mi := UiIcon.new("menu", 20)
	mi.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mi.custom_minimum_size = Vector2.ZERO
	mi.offset_left = 9
	mi.offset_top = 9
	mi.offset_right = -9
	mi.offset_bottom = -9
	menu.add_child(mi)
	row.add_child(menu)


func _gap(row: Control, w: int) -> void:
	var c := Control.new()
	c.custom_minimum_size = Vector2(w, 0)
	row.add_child(c)


func _round_button(cb: Callable, tip: String) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(30, 30)
	b.tooltip_text = tip
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.focus_mode = Control.FOCUS_NONE
	var n := GameTheme.flat(GameTheme.PANEL_HOVER, Color.TRANSPARENT, 15, 0, 0)
	var h := GameTheme.flat(GameTheme.BORDER, Color.TRANSPARENT, 15, 0, 0)
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", h)
	b.add_theme_font_override("font", GameTheme.font("Bold"))
	b.add_theme_font_size_override("font_size", 16)
	b.pressed.connect(cb)
	return b


func _ready() -> void:
	EventBus.day_passed.connect(func(_d): _refresh_date())
	EventBus.month_processed.connect(func(_d): refresh())
	EventBus.state_changed.connect(refresh)
	EventBus.speed_changed.connect(func(_s, _p): _refresh_speed())
	refresh()


func refresh() -> void:
	var st := Game.state
	if st == null:
		return
	var c := st.player()
	_refresh_date()
	_refresh_speed()
	if c == null:
		_country.text = "Kein Land gewählt"
		_flag.add_theme_stylebox_override("panel", GameTheme.flat(GameTheme.MUTED, Color.TRANSPARENT, 3))
		return
	_country.text = c.name
	_flag.add_theme_stylebox_override("panel", GameTheme.flat(c.color, Color.TRANSPARENT, 3))
	_set_stat(c, "gdp", Fmt.bn(c.gdp), GameTheme.TEXT, "Bruttoinlandsprodukt pro Jahr")
	_set_stat(c, "growth", Fmt.pct(c.growth), GameTheme.good_bad(c.growth),
		Fmt.causes("Reales Wachstum zum Vorjahr", c.explain.get("growth", []), "Prozentpunkten"))
	_set_stat(c, "inflation", Fmt.pct(c.inflation), GameTheme.BAD if c.inflation > 4.0 else GameTheme.TEXT,
		Fmt.causes("Inflation", c.explain.get("inflation", []), "Prozentpunkten"))
	_set_stat(c, "unemployment", Fmt.pct(c.unemployment), GameTheme.BAD if c.unemployment > 10.0 else GameTheme.TEXT,
		Fmt.causes("Arbeitslosenquote", c.explain.get("unemployment", []), "Prozentpunkten"))
	var d := c.deficit_pct()
	_set_stat(c, "deficit", Fmt.pct(d), GameTheme.BAD if d > 3.0 else GameTheme.TEXT, "Haushaltsdefizit in % des BIP")
	_set_stat(c, "debt", Fmt.pct(c.debt_ratio() * 100.0, 0), GameTheme.BAD if c.debt_ratio() > 1.2 else GameTheme.TEXT,
		"Staatsschulden in %% des BIP: %s" % Fmt.bn(c.debt))
	_set_stat(c, "approval", Fmt.pct(c.approval), GameTheme.BAD if c.approval < 30.0 else GameTheme.TEXT,
		Fmt.causes("Zustimmung zur Regierung", c.explain.get("approval", []), "Prozentpunkten"))
	if not c.politics.is_empty():
		var p := c.politics
		_set_stat(c, "capital", str(floori(float(p["capital"]))), GameTheme.GOLD,
			"Politisches Kapital: wird für Gesetze, Ministerwechsel und Neuwahlen gebraucht.\nRegierung: %s" % PoliticsSystem.coalition_text(c))
		var ne: Array = p["next_election"]
		var months := maxi(0, int(ne[0]) * 12 + int(ne[1]) - (st.date.year * 12 + st.date.month))
		var unrest := float(p["unrest"])
		_set_stat(c, "election", "%d Mon." % months, GameTheme.WARN if months <= 3 else GameTheme.TEXT,
			"Nächste Wahl: %02d/%d\nUnruhe im Land: %s" % [int(ne[1]), int(ne[0]), Fmt.number(unrest, 1)])
		_gov.text = ("REGIERUNG · " + PoliticsSystem.party_name(c, p["head"])).to_upper()


func _set_stat(c: CountryState, key: String, text: String, color: Color, tip: String) -> void:
	var it: Array = _stats[key]
	var l: Label = it[1]
	l.text = text
	l.add_theme_color_override("font_color", color)
	it[0].tooltip_text = tip
	# Trendpfeil: Vergleich mit dem Vormonat
	var arrow: Label = it[2]
	var hist: Array = c.history.get(key, [])
	arrow.text = ""
	if hist.size() >= 2:
		var diff: float = float(hist[-1]) - float(hist[-2])
		var eps: float = absf(float(hist[-2])) * 0.002 if key == "gdp" else 0.05
		if absf(diff) > eps:
			arrow.text = "▲" if diff > 0 else "▼"
			var good: bool = (diff > 0) == (int(it[3]) > 0)
			arrow.add_theme_color_override("font_color", GameTheme.GOOD if good else GameTheme.BAD)


func _refresh_date() -> void:
	if Game.state:
		_date.text = Game.state.date.format_long()


func _refresh_speed() -> void:
	_pause_icon.kind = "play" if Game.paused else "pause"
	_pause_icon.color = GameTheme.ACCENT if Game.paused else GameTheme.TEXT
	for i in 5:
		var on: bool = i < Game.speed
		var col: Color = (GameTheme.MUTED if Game.paused else GameTheme.ACCENT) if on else GameTheme.BORDER
		_pips[i].add_theme_stylebox_override("panel", GameTheme.flat(col, Color.TRANSPARENT, 2, 0, 0))
