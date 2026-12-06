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
	game.country_select._name_edit.text = "Alex Neumann"
	await _shot("03_land_gewaehlt")
	game._on_country_confirmed("DEU")
	var cdlg: CoalitionDialog = game.coalition_dialog
	await get_tree().process_frame
	cdlg._vote_sliders["CD"].value = 36.0
	cdlg._vote_sliders["LIB"].value = 12.0
	await _shot("03a_startlage")
	cdlg._apply_start()
	game.coalition_dialog._selected = ["CD", "LIB"]
	game.coalition_dialog._rebuild()
	await _shot("03b_regierungsbildung")
	game.coalition_dialog._confirm()
	game.coalition_dialog.hide()
	for i in 3:
		await get_tree().process_frame
	await get_tree().create_timer(4.0).timeout
	await _shot("03c_nachrichten_amtsantritt")
	game.news_dialog._text.visible_characters = -1
	game.news_dialog._finish()
	Game.state.news.clear()
	Game.sim.advance_days(400)
	Game.state.news.clear()
	EventBus.month_processed.emit(Game.state.date)
	game.gov_dialog.hide()   # die Bundestagswahl 2025 hat die Regierung gewechselt
	game.coalition_dialog.hide()
	await _shot("04_spiel")
	game._toggle_panel("economy")
	await _shot("05_wirtschaft")
	var ep: EconomyPanel = game.panels["economy"]
	for t in [["sectors", "05b_branchen"], ["labor", "05c_arbeit"], ["prices", "05d_preise"], ["compare", "05e_vergleich"]]:
		ep._set_tab(t[0])
		await _shot(t[1])
	ep._set_tab("overview")
	game._toggle_panel("budget")
	await _shot("06_haushalt")
	var bp: BudgetPanel = game.panels["budget"]
	bp._set_tab("taxes")
	await _shot("06c_haushalt_steuern")
	var te: TaxEditor = bp._taxes
	te._sliders["t:vat"].value = te._sliders["t:vat"].max_value
	te._preview._start()
	while te._preview._thread != null:
		await get_tree().process_frame
	await get_tree().process_frame
	var tsc := bp.find_children("*", "ScrollContainer", true, false)
	if not tsc.is_empty():
		(tsc[0] as ScrollContainer).scroll_vertical = 10000
	await _shot("06d_steuern_vorschau")
	te.reset()
	bp._set_tab("spending")
	bp._toggle_ministry("defense")
	bp._toggle_ministry("education")
	await get_tree().process_frame
	var sc := bp.find_children("*", "ScrollContainer", true, false)
	if not sc.is_empty():
		(sc[0] as ScrollContainer).scroll_vertical = 520
	await _shot("06b_haushalt_unterposten")
	bp._set_tab("overview")
	game._toggle_panel("population")
	await _shot("07_bevoelkerung")
	game._toggle_panel("social")
	await _shot("07s_sozialstaat")
	var sp: SocialPanel = game.panels["social"]
	var c0 := Game.state.player()
	c0.politics["capital"] = 100.0
	(sp._rows["retirement_age"]["slider"] as HSlider).value = float(c0.social["law"]["retirement_age"]) + 1.0
	(sp._rows["basic_rate"]["slider"] as HSlider).value = float(c0.social["law"]["basic_rate"]) + 50.0
	await get_tree().process_frame
	var ssc := sp.find_children("*", "ScrollContainer", true, false)
	if not ssc.is_empty():
		(ssc[0] as ScrollContainer).scroll_vertical = 480
	await _shot("07t_sozialstaat_gesetze")
	if not ssc.is_empty():
		(ssc[0] as ScrollContainer).scroll_vertical = 900
	await _shot("07u_sozialstaat_gesetze2")
	game._toggle_panel("politics")
	await _shot("07a_politik_regierung")
	var pp: PoliticsPanel = game.panels["politics"]
	pp._set_tab("parl")
	await _shot("07b_politik_parlament")
	pp._set_tab("laws")
	pp._ministry = "labor"
	pp._sel_law = "min_wage"
	pp._sel_level = int(Game.state.player().politics["laws"]["min_wage"]) + 1
	pp.refresh()
	await _shot("07c_politik_gesetze")
	# Prognose abwarten (läuft im Hintergrund), dann die Vorlage durchblättern
	for i in 600:
		var busy := false
		for k in PreviewBox._jobs:
			if PreviewBox._jobs[k]["thread"] != null:
				busy = true
		if not busy and i > 5:
			break
		await get_tree().create_timer(0.1).timeout
	var psc := pp.find_children("*", "ScrollContainer", true, false)
	for step in [["07c3_vorlage_teil1", 520], ["07c4_vorlage_teil2", 1150], ["07c5_vorlage_teil3", 1700]]:
		if not psc.is_empty():
			(psc[0] as ScrollContainer).scroll_vertical = step[1]
		await _shot(step[0])
	# Reformpaket und Vorlage im Parlament
	Legislation.draft = [{"law": "dismissal", "level": int(Game.state.player().politics["laws"]["dismissal"]) - 1},
		{"law": "temp_work", "level": int(Game.state.player().politics["laws"]["temp_work"]) - 1}]
	pp._sel_law = ""
	pp.refresh()
	if not psc.is_empty():
		(psc[0] as ScrollContainer).scroll_vertical = 0
	await _shot("07c6_reformpaket")
	Game.state.player().politics["capital"] = 100.0
	Game.issue(IntroduceBillCommand.new(Game.state.player().id, Legislation.draft.duplicate(true), pp._package_title()))
	Legislation.draft.clear()
	pp._set_tab("parl")
	await get_tree().process_frame
	if not psc.is_empty():
		(psc[0] as ScrollContainer).scroll_vertical = 900
	await _shot("07c7_vorlage_im_parlament")
	var tres := Legislation.new(Game.defs).template_items(Game.state.player(), Game.defs.packages[0], Game.state)
	for it in tres["items"]:
		Legislation.add_to_draft(it)
	Legislation.draft_title = String(Game.defs.packages[0]["name"])
	pp.refresh()
	await get_tree().process_frame
	if not psc.is_empty():
		(psc[0] as ScrollContainer).scroll_vertical = 100000
	await _shot("07c8_paketvorschlaege")
	Legislation.draft.clear()
	Legislation.draft_title = ""
	pp._ministry = "environment"
	pp._set_tab("laws")
	pp._sel_law = "farm_subsidies"
	pp._sel_level = 0
	pp.refresh()
	pp._set_tab("vote")
	await _shot("07d_politik_wahlen")
	game._toggle_panel("politics")
	game.gov_dialog.open("Regierungswechsel: Die neue Regierung wird von Christliche Union geführt (Christliche Union, Sozialdemokraten).")
	await _shot("07e_regierungswechsel")
	game.gov_dialog.hide()
	game._toggle_panel("diplomacy")
	var dp: DiplomacyPanel = game.panels["diplomacy"]
	dp._set_tab("overview")
	await _shot("14a_aussenpolitik_lage")
	dp.select_country("GBR")
	dp._plan_sanction(3)
	await _shot("14b_aussenpolitik_land_sanktion")
	var dsc := dp.find_children("*", "ScrollContainer", true, false)
	if not dsc.is_empty():
		(dsc[0] as ScrollContainer).scroll_vertical = 420
	await _shot("14c_aussenpolitik_laender")
	if not dsc.is_empty():
		(dsc[0] as ScrollContainer).scroll_vertical = 0
	game._toggle_panel("diplomacy")
	await _military(game)
	EventBus.map_mode_changed.emit("unemployment")
	game.mode_bar._select("unemployment")
	game.province_panel.show_province(10)
	await _shot("08_kartenmodus")
	game.camera.focus_on(Vector2(1300, 1200), 2.5)
	game.map.set_zoom_level(2.5)
	await _shot("09_zoom")
	game.province_panel.hide()
	var pps := ProjectSystem.new(Game.defs)
	for pid in ["wind_onshore", "wind_onshore", "solar_park", "homes", "rail", "nuclear"]:
		pps.start(Game.state, Game.state.player(), pid)
	Game.state.player().projects["built"]["wind_onshore"] = 12
	Game.state.player().projects["built"]["grid"] = 1
	game._toggle_panel("projects")
	await _shot("15a_bauprojekte")
	var prj: ProjectsPanel = game.panels["projects"]
	var prsc := prj.find_children("*", "ScrollContainer", true, false)
	if not prsc.is_empty():
		(prsc[0] as ScrollContainer).scroll_vertical = 700
	await _shot("15b_bauprojekte_katalog")
	game._toggle_panel("projects")
	game.pause_menu.open()
	await _shot("10_menue")
	# Finanzkrise: alle Steuern auf 0 (direkt gesetzt, ohne Spielregeln)
	game.pause_menu.hide()
	get_tree().paused = false
	var pc := Game.state.player()
	for t in pc.taxes:
		pc.taxes[t] = 0.0
	Game.sim.advance_days(150)
	EventBus.month_processed.emit(Game.state.date)
	game._toggle_panel("economy")
	await _shot("12_finanzkrise")


func _military(game: Node) -> void:
	game._toggle_panel("military")
	var mp: MilitaryPanel = game.panels["military"]
	mp._set_tab("over")
	await _shot("11a_militaer_uebersicht")
	mp._design = {"infantry": 6, "artillery": 2, "armor": 1}
	mp._design_name = "Sturmdivision"
	mp._set_tab("divs")
	await _shot("11b_militaer_divisionen")
	mp._set_tab("prod")
	await _shot("11c_militaer_produktion")
	# Krieg gegen Frankreich: alle Divisionen in eine Armee, Angriff
	var me := "DEU"
	Game.issue(DeclareWarCommand.new(me, "FRA"))
	var c := Game.state.country(me)
	var ids := []
	for u in Game.state.units.values():
		if u["country"] == me:
			ids.append(u["id"])
	var aid: String = c.military["armies"].keys()[0] if not c.military["armies"].is_empty() else ""
	if aid == "":
		Game.issue(ArmyCommand.new(me, "create"))
		aid = c.military["armies"].keys()[0]
	Game.issue(ArmyCommand.new(me, "assign", aid, {"units": ids}))
	Game.issue(ArmyCommand.new(me, "order", aid, {"order": "attack", "enemy": "FRA"}))
	Game.sim.advance_days(20)
	EventBus.month_processed.emit(Game.state.date)
	EventBus.state_changed.emit()
	game.gov_dialog.hide()
	mp._set_tab("armies")
	await _shot("11d_militaer_armeen")
	mp._set_tab("war")
	await _shot("11e_militaer_krieg")
	game._toggle_panel("military")
	EventBus.map_mode_changed.emit("military")
	game.mode_bar._select("military")
	var info: Dictionary = Game.defs.map["countries"]["FRA"]
	var fr := Vector2(info["label"][0], info["label"][1])
	info = Game.defs.map["countries"]["DEU"]
	var de := Vector2(info["label"][0], info["label"][1])
	game.camera.focus_on(fr.lerp(de, 0.55), 1.6)
	game.map.set_zoom_level(1.6)
	game.military_layer.set_zoom_level(1.6)
	var sel := []
	for u in Game.state.units.values():
		if u["country"] == me and int(u["training"]) == 0 and sel.size() < 3:
			sel.append(u["id"])
	game.military_layer.select_units(sel)
	await _shot("12_militaer_karte")
	Game.sim.advance_days(90)
	EventBus.month_processed.emit(Game.state.date)
	EventBus.day_passed.emit(Game.state.date)
	game.gov_dialog.hide()
	game.military_layer.select_units([])
	await _shot("13_militaer_front_nach_3_monaten")
	game._toggle_panel("diplomacy")
	(game.panels["diplomacy"] as DiplomacyPanel)._set_tab("overview")
	await _shot("14d_aussenpolitik_im_krieg")
	game._toggle_panel("diplomacy")
	EventBus.map_mode_changed.emit("political")
	game.mode_bar._select("political")
	game.camera.fit_map()
	game.map.set_zoom_level(game.camera.zoom.x)
	game.military_layer.set_zoom_level(game.camera.zoom.x)
