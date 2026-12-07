extends Node
## Bildschirmfotos der Ministermeldungen und des Sturzes. Aufruf (mit Fenster):
##   godot res://tools/ui_check/cabinet_shots.tscn -- <ausgabeordner>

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
	get_viewport().get_texture().get_image().save_png(out_dir + "/" + name + ".png")
	print("Bild: ", name)


func _months(n: int) -> void:
	for i in n:
		Game.sim.advance_days(30)
		Game.state.news.clear()
		if not (Game.state.world.get("cabinet_queue", []) as Array).is_empty() or Game.state.world.has("toppled"):
			return


func _run() -> void:
	Settings.news_voice = false
	Game.new_game()
	var game: Node = load("res://src/main/game.tscn").instantiate()
	add_child(game)
	game.country_select.choose("DEU")
	game.country_select._name_edit.text = "Alex Neumann"
	game._on_country_confirmed("DEU")
	await get_tree().process_frame
	game.coalition_dialog._apply_start()
	game.coalition_dialog._selected = ["CD", "LIB"]
	game.coalition_dialog._rebuild()
	game.coalition_dialog._confirm()
	game.coalition_dialog.hide()
	game.news_dialog._finish()
	Game.state.news.clear()
	Game.sim.advance_days(150)
	Game.state.news.clear()
	game.gov_dialog.hide()
	game.coalition_dialog.hide()
	(Game.state.world.get("cabinet_queue", []) as Array).clear()
	var c := Game.state.player()
	var ps := ProjectSystem.new(Game.defs)
	for i in 12:
		ps.start(Game.state, c, "homes")
	for i in 6:
		ps.start(Game.state, c, "wind_offshore")
	SetTaxCommand.new(c.id, "income", float(c.taxes["income"]) - 0.04).execute(Game.state, Game.defs)
	var n := 0
	for round in 6:
		_months(14)
		if Game.state.world.has("toppled"):
			break
		game._poll_news()
		await get_tree().create_timer(2.5).timeout
		while game.cabinet_dialog.visible:
			game.cabinet_dialog._text.visible_characters = -1
			await get_tree().create_timer(0.3).timeout
			n += 1
			await _shot("16_%d_minister" % n)
			game.cabinet_dialog._show_next()
			await get_tree().create_timer(0.5).timeout
		if n >= 4:
			break
	# Sturz: Staat ohne Einnahmen
	for t in ["income", "corporate", "vat"]:
		SetTaxCommand.new(c.id, t, 0.0).execute(Game.state, Game.defs)
	for i in 80:
		Game.sim.advance_days(30)
		Game.state.news.clear()
		var q: Array = Game.state.world.get("cabinet_queue", [])
		for it in q:
			if String(it["tone"]) == "alarm":
				game._poll_news()
				await get_tree().create_timer(2.0).timeout
				game.cabinet_dialog._text.visible_characters = -1
				await _shot("16_9_letzte_warnung")
				game.cabinet_dialog._finish()
				break
		q.clear()
		if Game.state.world.has("toppled"):
			break
	Game.state.news.clear()
	game.cabinet_dialog.hide()
	game.news_dialog.hide()
	game._poll_news()
	await get_tree().create_timer(1.0).timeout
	await _shot("17_gestuerzt")
