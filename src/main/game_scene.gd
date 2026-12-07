extends Node
## Die Spielszene: Karte, Kamera und alle Oberflächenteile. Baut sich beim Start selbst auf.

var map: MapView
var camera: MapCamera
var ui: Control
var top_bar: TopBar
var panels := {}
var province_panel: ProvincePanel
var mode_bar: MapModeBar
var notifications: Notifications
var country_select: CountrySelect
var pause_menu: PauseMenu
var side_nav: SideNav
var gov_dialog: GovernmentDialog
var news_dialog: NewsDialog
var cabinet_dialog: CabinetDialog
var game_over: GameOverDialog
var coalition_dialog: CoalitionDialog
var military_layer: MilitaryLayer
var unit_info: UnitInfo
var _picking_army := ""
var _hud: Array[Control] = []


func _ready() -> void:
	if not Game.has_game():
		Game.new_game()
	map = MapView.new()
	map.name = "MapView"
	add_child(map)
	# Nach der Karte eingefügt: bekommt Mausklicks zuerst (Truppen vor Provinzen).
	military_layer = MilitaryLayer.new()
	add_child(military_layer)
	camera = MapCamera.new()
	camera.map_size = map.map_size()
	add_child(camera)
	camera.make_current()
	camera.zoom_changed.connect(map.set_zoom_level)
	camera.zoom_changed.connect(military_layer.set_zoom_level)
	map.province_clicked.connect(_on_province_clicked)

	var layer := CanvasLayer.new()
	add_child(layer)
	ui = Control.new()
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.theme = GameTheme.get_theme()
	layer.add_child(ui)

	top_bar = TopBar.new()
	top_bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top_bar.menu_pressed.connect(func(): pause_menu.open())
	ui.add_child(top_bar)

	side_nav = SideNav.new([["economy", "Wirtschaft", "economy", "F1"], ["budget", "Haushalt", "budget", "F2"],
			["population", "Volk", "population", "F3"], ["politics", "Politik", "politics", "F4"],
			["military", "Militär", "military", "F5"], ["social", "Sozial", "social", "F6"],
			["diplomacy", "Welt", "diplomacy", "F7"], ["projects", "Bauen", "build", "F8"]])
	side_nav.position = Vector2(12, 76)
	side_nav.selected.connect(_toggle_panel)
	ui.add_child(side_nav)
	_hud.append(side_nav)
	for entry in [["economy", EconomyPanel], ["budget", BudgetPanel], ["population", PopulationPanel],
			["politics", PoliticsPanel], ["military", MilitaryPanel], ["social", SocialPanel],
			["diplomacy", DiplomacyPanel], ["projects", ProjectsPanel]]:
		var panel: SidePanel = entry[1].new()
		panel.position = Vector2(112, 76)
		panel.size = Vector2(panel.custom_minimum_size.x, 0)
		panel.anchor_bottom = 1.0
		panel.offset_bottom = -96
		panel.hide()
		panel.closed.connect(func(): side_nav.set_active(""))
		ui.add_child(panel)
		panels[entry[0]] = panel
	var mp: MilitaryPanel = panels["military"]
	mp.layer = military_layer
	mp.pick_objective.connect(_start_pick_objective)
	military_layer.selection_changed.connect(func(_ids):
		if mp.visible:
			mp.refresh())

	unit_info = UnitInfo.new()
	unit_info.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	unit_info.grow_vertical = Control.GROW_DIRECTION_BEGIN
	unit_info.position += Vector2(112, -96)
	unit_info.layer = military_layer
	ui.add_child(unit_info)
	military_layer.selection_changed.connect(unit_info.show_units)

	province_panel = ProvincePanel.new()
	province_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	province_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	province_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	province_panel.position -= Vector2(12, 96)
	ui.add_child(province_panel)

	mode_bar = MapModeBar.new()
	mode_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	mode_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	mode_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	mode_bar.position.y -= 12
	ui.add_child(mode_bar)
	_hud.append(mode_bar)

	notifications = Notifications.new()
	notifications.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	notifications.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	notifications.position += Vector2(-12, 76)
	ui.add_child(notifications)

	country_select = CountrySelect.new()
	country_select.confirmed.connect(_on_country_confirmed)
	country_select.focus_requested.connect(_focus_country)
	ui.add_child(country_select)

	pause_menu = PauseMenu.new()
	ui.add_child(pause_menu)

	gov_dialog = GovernmentDialog.new()
	ui.add_child(gov_dialog)
	coalition_dialog = CoalitionDialog.new()
	ui.add_child(coalition_dialog)
	EventBus.formation_open.connect(func(id: String):
		if id == Game.state.player_country:
			gov_dialog.hide()
			coalition_dialog.open(id))
	EventBus.government_changed.connect(func(id: String, text: String):
		if id == Game.state.player_country and not coalition_dialog.visible:
			gov_dialog.open(text))
	# Fernsehnachrichten: nach jedem Tag und jedem Befehl prüfen, ob eine Meldung ansteht
	news_dialog = NewsDialog.new()
	ui.add_child(news_dialog)
	pause_menu.news_replay.connect(func(): news_dialog.replay())
	EventBus.day_passed.connect(func(_d): _poll_news.call_deferred())
	EventBus.state_changed.connect(func(): _poll_news.call_deferred())
	coalition_dialog.visibility_changed.connect(func(): _poll_news.call_deferred())
	gov_dialog.visibility_changed.connect(func(): _poll_news.call_deferred())
	# Minister melden sich (nach den Nachrichten), Spielende nach einem Sturz
	cabinet_dialog = CabinetDialog.new()
	ui.add_child(cabinet_dialog)
	news_dialog.visibility_changed.connect(func(): _poll_news.call_deferred())
	cabinet_dialog.visibility_changed.connect(func(): _poll_news.call_deferred())
	game_over = GameOverDialog.new()
	ui.add_child(game_over)
	game_over.load_requested.connect(func():
		game_over.hide()
		pause_menu.open_load())
	pause_menu.visibility_changed.connect(func(): _poll_news.call_deferred())

	camera.fit_map()
	map.set_zoom_level(camera.zoom.x)
	military_layer.set_zoom_level(camera.zoom.x)
	_set_selecting(Game.state.player_country == "")
	if Game.state.player_country != "":
		_focus_country(Game.state.player_country)


func _set_selecting(on: bool) -> void:
	country_select.visible = on
	top_bar.visible = not on
	for c in _hud:
		c.visible = not on
	if on:
		for p in panels.values():
			p.hide()


func _on_province_clicked(id: int) -> void:
	if country_select.visible:
		if id > 0:
			country_select.choose(Game.state.province_owner[id])
		return
	if _picking_army != "":
		var army := _picking_army
		_picking_army = ""
		Input.set_default_cursor_shape(Input.CURSOR_ARROW)
		if id > 0:
			var a: Dictionary = Game.state.country(Game.state.player_country).military["armies"].get(army, {})
			if not a.is_empty():
				Game.issue(ArmyCommand.new(Game.state.player_country, "order", army,
					{"order": a["order"], "enemy": a["enemy"], "objective": id}))
				EventBus.notification.emit(Game.state.player_country, "%s: neues Angriffsziel %s." % [a["name"], Game.defs.province_names[id]], 0)
		return
	province_panel.show_province(id)


func _start_pick_objective(army_id: String) -> void:
	_picking_army = army_id
	Input.set_default_cursor_shape(Input.CURSOR_CROSS)
	EventBus.notification.emit(Game.state.player_country, "Klicke auf die Provinz, die die Armee erobern soll.", 0)


func _on_country_confirmed(country_id: String) -> void:
	Game.set_player_country(country_id)
	Game.state.world["player_name"] = country_select.player_name()
	Game.state.world["player_gender"] = country_select.player_gender()
	Settings.player_name = country_select.player_name()
	Settings.player_gender = country_select.player_gender()
	Settings.save()
	_set_selecting(false)
	_focus_country(country_id)
	map.select_province(-1)
	EventBus.notification.emit(country_id, "Willkommen im Amt. Drücke die Leertaste, um die Zeit laufen zu lassen.", 0)
	top_bar.refresh()
	Music.update_mood()
	coalition_dialog.open(country_id)


func _poll_news() -> void:
	if country_select.visible or coalition_dialog.visible or gov_dialog.visible or pause_menu.visible:
		return
	news_dialog.poll()
	if news_dialog.visible:
		return
	cabinet_dialog.poll()
	if cabinet_dialog.visible:
		return
	game_over.poll()


func _focus_country(country_id: String) -> void:
	var info: Dictionary = Game.defs.map["countries"][country_id]
	# Zoom nach Landesgröße: das Land füllt etwa die halbe Bildschirmhöhe
	var area := 0.0
	for p in Game.defs.map["provinces"]:
		if p["country"] == country_id:
			area += float(p["area_km2"])
	var extent := sqrt(maxf(area, 1000.0)) / float(Game.defs.map.get("km_per_pixel", 1.4))
	var z := clampf(get_viewport().get_visible_rect().size.y * 0.3 / extent, 0.5, 6.0)
	camera.focus_on(Vector2(info["label"][0], info["label"][1]), z)
	map.set_zoom_level(camera.zoom.x)
	military_layer.set_zoom_level(camera.zoom.x)


func _toggle_panel(key: String) -> void:
	var active := ""
	for k in panels:
		if k == key and not panels[k].visible:
			panels[k].show()
			GameTheme.slide_in(panels[k], Vector2(-24, 0))
			active = k
		else:
			panels[k].hide()
	side_nav.set_active(active)


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var k := (event as InputEventKey).keycode
	if k == KEY_ESCAPE:
		if _picking_army != "":
			_picking_army = ""
			Input.set_default_cursor_shape(Input.CURSOR_ARROW)
		elif not military_layer.selected.is_empty():
			military_layer.select_units([])
		elif pause_menu.visible:
			pause_menu.close()
		elif _any_panel_open():
			_toggle_panel("")
		else:
			pause_menu.open()
	elif country_select.visible or pause_menu.visible or gov_dialog.visible or coalition_dialog.visible or news_dialog.visible \
			or cabinet_dialog.visible or game_over.visible:
		return
	elif k == KEY_SPACE:
		Game.toggle_pause()
	elif k >= KEY_1 and k <= KEY_5:
		Game.set_speed(k - KEY_0)
	elif k == KEY_PLUS or k == KEY_KP_ADD or k == KEY_EQUAL:
		Game.set_speed(Game.speed + 1)
	elif k == KEY_MINUS or k == KEY_KP_SUBTRACT:
		Game.set_speed(Game.speed - 1)
	elif k == KEY_F1:
		_toggle_panel("economy")
	elif k == KEY_F2:
		_toggle_panel("budget")
	elif k == KEY_F3:
		_toggle_panel("population")
	elif k == KEY_F4:
		_toggle_panel("politics")
	elif k == KEY_F5:
		_toggle_panel("military")
	elif k == KEY_F6:
		_toggle_panel("social")
	elif k == KEY_F7:
		_toggle_panel("diplomacy")
	elif k == KEY_F8:
		_toggle_panel("projects")
	else:
		return
	get_viewport().set_input_as_handled()


func _any_panel_open() -> bool:
	for p in panels.values():
		if p.visible:
			return true
	return false
