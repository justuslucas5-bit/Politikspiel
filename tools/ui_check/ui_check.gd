extends Node
## Automatischer Oberflächentest: startet das Spiel, wählt ein Land, öffnet Panels,
## lässt Zeit laufen und speichert Bildschirmfotos. Aufruf (mit Fenster):
##   godot res://tools/ui_check/ui_check.tscn -- <ausgabeordner>

var out_dir := "user://ui_check"


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	await _run()
	get_tree().quit()


func _shot(name: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(out_dir + "/" + name + ".png")
	print("Bild: ", name)


func _run() -> void:
	var menu: Node = load("res://src/main/main_menu.tscn").instantiate()
	add_child(menu)
	await _shot("01_hauptmenue")
	menu.queue_free()
	Game.new_game()
	var game: Node = load("res://src/main/game.tscn").instantiate()
	add_child(game)
	await _shot("02_landauswahl")
	game.country_select.choose("DEU")
	await _shot("03_land_gewaehlt")
	game._on_country_confirmed("DEU")
	Game.sim.advance_days(400)
	EventBus.month_processed.emit(Game.state.date)
	game.gov_dialog.hide()   # die Bundestagswahl 2025 hat die Regierung gewechselt
	await _shot("04_spiel")
	game._toggle_panel("economy")
	await _shot("05_wirtschaft")
	game._toggle_panel("budget")
	await _shot("06_haushalt")
	game._toggle_panel("population")
	await _shot("07_bevoelkerung")
	game._toggle_panel("politics")
	await _shot("07a_politik_regierung")
	var pp: PoliticsPanel = game.panels["politics"]
	pp._set_tab("parl")
	await _shot("07b_politik_parlament")
	pp._set_tab("laws")
	pp._sel_law = "min_wage"
	pp._sel_level = 3
	pp.refresh()
	await _shot("07c_politik_gesetze")
	pp._set_tab("vote")
	await _shot("07d_politik_wahlen")
	game._toggle_panel("politics")
	game.gov_dialog.open("Regierungswechsel: Die neue Regierung wird von Christliche Union geführt (Christliche Union, Sozialdemokraten).")
	await _shot("07e_regierungswechsel")
	game.gov_dialog.hide()
	EventBus.map_mode_changed.emit("unemployment")
	game.mode_bar._select("unemployment")
	game.province_panel.show_province(10)
	await _shot("08_kartenmodus")
	game.camera.focus_on(Vector2(1300, 1200), 2.5)
	game.map.set_zoom_level(2.5)
	await _shot("09_zoom")
	game.pause_menu.open()
	await _shot("10_menue")
