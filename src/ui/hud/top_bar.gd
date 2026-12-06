class_name TopBar
extends PanelContainer
## Leiste oben: Land, Datum, Zeitsteuerung und die wichtigsten Kennzahlen.

signal menu_pressed

var _flag: ColorRect
var _country: Label
var _date: Label
var _pause: Button
var _pips: Label
var _stats := {}


func _init() -> void:
	var sb := GameTheme.panel_box(GameTheme.PANEL, GameTheme.BORDER, 0, 8)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	add_theme_stylebox_override("panel", sb)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	add_child(row)

	_flag = ColorRect.new()
	_flag.custom_minimum_size = Vector2(26, 18)
	_flag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_flag)
	_country = GameTheme.label("", 18)
	row.add_child(_country)
	row.add_child(VSeparator.new())

	_date = GameTheme.label("", 17)
	_date.custom_minimum_size = Vector2(170, 0)
	row.add_child(_date)
	_pause = GameTheme.button("▶", func(): Game.toggle_pause())
	_pause.custom_minimum_size = Vector2(40, 0)
	_pause.tooltip_text = "Pause / Weiter (Leertaste)"
	row.add_child(_pause)
	var minus := GameTheme.button("−", func(): Game.set_speed(Game.speed - 1))
	minus.tooltip_text = "Langsamer (Taste -)"
	row.add_child(minus)
	_pips = GameTheme.label("", 16, GameTheme.ACCENT)
	_pips.tooltip_text = "Geschwindigkeit (Tasten 1 bis 5)"
	_pips.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(_pips)
	var plus := GameTheme.button("+", func(): Game.set_speed(Game.speed + 1))
	plus.tooltip_text = "Schneller (Taste +)"
	row.add_child(plus)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)

	for s in [["gdp", "BIP"], ["growth", "Wachstum"], ["inflation", "Inflation"], ["unemployment", "Arbeitslos"],
			["deficit", "Defizit"], ["debt", "Schulden"], ["approval", "Zustimmung"]]:
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 0)
		box.mouse_filter = Control.MOUSE_FILTER_PASS
		var t := GameTheme.label(s[1], 11, GameTheme.MUTED)
		t.mouse_filter = Control.MOUSE_FILTER_PASS
		box.add_child(t)
		var v := GameTheme.label("–", 16)
		v.mouse_filter = Control.MOUSE_FILTER_PASS
		box.add_child(v)
		row.add_child(box)
		_stats[s[0]] = [box, v]
	row.add_child(VSeparator.new())
	row.add_child(GameTheme.button("Menü", func(): menu_pressed.emit()))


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
		_flag.color = GameTheme.MUTED
		return
	_country.text = c.name
	_flag.color = c.color
	_set_stat("gdp", Fmt.bn(c.gdp), GameTheme.TEXT, "Bruttoinlandsprodukt pro Jahr")
	_set_stat("growth", Fmt.pct(c.growth), GameTheme.good_bad(c.growth),
		Fmt.causes("Reales Wachstum zum Vorjahr", c.explain.get("growth", []), "Prozentpunkten"))
	_set_stat("inflation", Fmt.pct(c.inflation), GameTheme.BAD if c.inflation > 4.0 else GameTheme.TEXT,
		Fmt.causes("Inflation", c.explain.get("inflation", []), "Prozentpunkten"))
	_set_stat("unemployment", Fmt.pct(c.unemployment), GameTheme.BAD if c.unemployment > 10.0 else GameTheme.TEXT,
		Fmt.causes("Arbeitslosenquote", c.explain.get("unemployment", []), "Prozentpunkten"))
	var d := c.deficit_pct()
	_set_stat("deficit", Fmt.pct(d), GameTheme.BAD if d > 3.0 else GameTheme.TEXT, "Haushaltsdefizit in % des BIP")
	_set_stat("debt", Fmt.pct(c.debt_ratio() * 100.0, 0), GameTheme.BAD if c.debt_ratio() > 1.2 else GameTheme.TEXT,
		"Staatsschulden in %% des BIP: %s" % Fmt.bn(c.debt))
	_set_stat("approval", Fmt.pct(c.approval), GameTheme.BAD if c.approval < 30.0 else GameTheme.TEXT,
		Fmt.causes("Zustimmung zur Regierung", c.explain.get("approval", []), "Prozentpunkten"))


func _set_stat(key: String, text: String, color: Color, tip: String) -> void:
	var l: Label = _stats[key][1]
	l.text = text
	l.add_theme_color_override("font_color", color)
	_stats[key][0].tooltip_text = tip
	l.tooltip_text = tip


func _refresh_date() -> void:
	if Game.state:
		_date.text = Game.state.date.format_long()


func _refresh_speed() -> void:
	_pause.text = "▶" if Game.paused else "❚❚"
	var s := ""
	for i in range(1, 6):
		s += "●" if i <= Game.speed else "○"
	_pips.text = s
	_pips.add_theme_color_override("font_color", GameTheme.MUTED if Game.paused else GameTheme.ACCENT)
