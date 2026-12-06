class_name UnitInfo
extends PanelContainer
## Kleine Karte unten links: zeigt die auf der Karte ausgewählten Divisionen
## (Stärke, Organisation, Versorgung, Ziel) und erlaubt "Anhalten".

var layer: MilitaryLayer
var _ids: Array = []
var _box: VBoxContainer


func _init() -> void:
	custom_minimum_size = Vector2(340, 0)
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override("panel", GameTheme.panel_box(GameTheme.PANEL, GameTheme.BORDER, 12, 14))
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 4)
	add_child(_box)
	hide()


func _ready() -> void:
	EventBus.day_passed.connect(func(_d): if visible: _rebuild())


func show_units(ids: Array) -> void:
	_ids = ids.duplicate()
	visible = not _ids.is_empty()
	if visible:
		_rebuild()


func _rebuild() -> void:
	var st := Game.state
	for ch in _box.get_children():
		ch.queue_free()
	var units := []
	for id in _ids:
		if st.units.has(id):
			units.append(st.units[id])
	if units.is_empty():
		hide()
		return
	_box.add_child(GameTheme.heading("Ausgewählt"))
	_box.add_child(GameTheme.label("%d Division%s" % [units.size(), "" if units.size() == 1 else "en"], 18, GameTheme.TEXT, "SemiBold"))
	var men := 0.0
	var strength := 0.0
	var org := 0.0
	var supply := 0.0
	var moving := 0
	for u in units:
		var s := Game.sim.military.division_stats(u)
		men += float(s["men"]) * float(u["strength"])
		strength += float(u["strength"])
		org += float(u["org"])
		supply += float(u.get("supply", 1.0))
		if not (u["path"] as Array).is_empty():
			moving += 1
	var n := float(units.size())
	_box.add_child(_bar("Stärke", strength / n, GameTheme.GOOD))
	_box.add_child(_bar("Organisation", org / n, GameTheme.ACCENT))
	_box.add_child(_bar("Versorgung", supply / n, GameTheme.GOLD))
	_box.add_child(GameTheme.label("%s Soldaten · %d unterwegs" % [Fmt.number(men, 0), moving], 12, GameTheme.MUTED))
	for i in mini(units.size(), 5):
		var u: Dictionary = units[i]
		var where: String = Game.defs.province_names[int(u["province"])]
		if int(u["target"]) > 0:
			where += " → " + Game.defs.province_names[int(u["target"])]
		if bool(u.get("combat", false)):
			where += " · im Kampf"
		if int(u["training"]) > 0:
			where = "in Ausbildung (%d Tage)" % int(u["training"])
		var l := GameTheme.label("%s · %s" % [u["name"], where], 12)
		l.clip_text = true
		l.custom_minimum_size = Vector2(310, 0)
		_box.add_child(l)
	if units.size() > 5:
		_box.add_child(GameTheme.label("… und %d weitere" % (units.size() - 5), 12, GameTheme.MUTED))
	_box.add_child(GameTheme.label("Rechtsklick auf eine Provinz: dorthin marschieren oder angreifen.", 11, GameTheme.MUTED))
	var row := HBoxContainer.new()
	row.add_child(GameTheme.button("Anhalten", func():
		for u in units:
			Game.issue(MoveCommand.new(st.player_country, [u["id"]], int(u["province"])))
		_rebuild(), "FlatButton"))
	row.add_child(GameTheme.button("Auswahl aufheben", func(): if layer: layer.select_units([]), "FlatButton"))
	_box.add_child(row)


func _bar(title: String, v: float, col: Color) -> Control:
	var row := HBoxContainer.new()
	var l := GameTheme.label(title, 12, GameTheme.MUTED)
	l.custom_minimum_size = Vector2(100, 0)
	row.add_child(l)
	var bar := ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 1.0
	bar.value = clampf(v, 0.0, 1.0)
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(160, 8)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var fill := StyleBoxFlat.new()
	fill.bg_color = col
	fill.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("fill", fill)
	var bg := StyleBoxFlat.new()
	bg.bg_color = GameTheme.PANEL_LIGHT
	bg.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("background", bg)
	row.add_child(bar)
	row.add_child(GameTheme.label(Fmt.pct(v * 100.0, 0), 12))
	return row
