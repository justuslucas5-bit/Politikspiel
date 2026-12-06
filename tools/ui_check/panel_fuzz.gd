extends Node
## Robustheitstest der Oberfläche: klickt sich durch alle Reiter und Gesetze, über Jahre hinweg.
## Aufruf: godot --headless res://tools/ui_check/panel_fuzz.tscn

func _ready() -> void:
	await _run()
	print("FUZZ FERTIG")
	get_tree().quit()


func _frames(n: int = 2) -> void:
	for i in n:
		await get_tree().process_frame


func _run() -> void:
	PreviewBox.auto_enabled = false
	Game.new_game()
	var game: Node = load("res://src/main/game.tscn").instantiate()
	add_child(game)
	game.country_select.choose("DEU")
	game._on_country_confirmed("DEU")
	var cdlg: CoalitionDialog = game.coalition_dialog
	await _frames()
	cdlg._vote_sliders["CD"].value = 36.0
	cdlg._vote_sliders["LIB"].value = 12.0
	cdlg._apply_start()
	cdlg._selected = ["CD", "LIB"]
	cdlg._rebuild()
	cdlg._confirm()
	cdlg.hide()
	game._toggle_panel("politics")
	var pp: PoliticsPanel = game.panels["politics"]
	for month in 60:
		for tab in ["gov", "parl", "laws", "vote"]:
			pp._set_tab(tab)
			await _frames(1)
		pp._set_tab("laws")
		var law: Dictionary = Game.defs.laws[(month * 3) % Game.defs.laws.size()]
		pp._ministry = law["ministry"]
		for lvl in law["levels"].size():
			pp._sel_law = law["id"]
			pp._sel_level = lvl
			pp.refresh()
			await _frames(1)
		# Vorschau starten und sofort den Reiter wechseln
		var boxes := pp.find_children("*", "PreviewBox", true, false)
		if not boxes.is_empty() and month % 7 == 0:
			(boxes[0] as PreviewBox)._start()
			await _frames(1)
		var nl: int = (int(Game.state.player().politics["laws"][law["id"]]) + 1) % law["levels"].size()
		if month % 3 == 0:
			Legislation.draft.append({"law": law["id"], "level": nl})
			var law2: Dictionary = Game.defs.laws[(month * 3 + 1) % Game.defs.laws.size()]
			Legislation.draft.append({"law": law2["id"], "level": (int(Game.state.player().politics["laws"][law2["id"]]) + 1) % law2["levels"].size()})
			if month % 6 == 0:
				var pc0 := Game.state.player()
				Legislation.add_to_draft({"type": "tax", "tax": "vat", "value": float(pc0.taxes["vat"]) + 0.01})
				Legislation.add_to_draft({"type": "social", "key": "child_benefit", "value": float(pc0.social["law"]["child_benefit"]) * 1.05})
			pp._pkg_open = true
			pp.refresh()
			await _frames(1)
			var pc: Node = pp._package_card(Game.state.player())
			pc.queue_free()
			Game.issue(IntroduceBillCommand.new("DEU", Legislation.draft.duplicate(true), pp._package_title()))
			Legislation.draft.clear()
		else:
			pp._submit(Game.state.player(), law["id"], nl, false)
		pp._set_tab("parl")
		await _frames(1)
		var lg := Legislation.new(Game.defs)
		if month % 3 == 1:
			var pkg: Dictionary = Game.defs.packages[month % Game.defs.packages.size()]
			var res := lg.template_items(Game.state.player(), pkg, Game.state)
			for it in res["items"]:
				Legislation.add_to_draft(it)
			Legislation.draft_title = String(pkg["name"])
			pp._pkg_note = "; ".join(res["skipped"])
			pp._pkg_open = true
			pp.refresh()
			await _frames(1)
			if not Legislation.draft.is_empty():
				Game.issue(IntroduceBillCommand.new("DEU", Legislation.draft.duplicate(true), pp._package_title()))
			Legislation.draft.clear()
			Legislation.draft_title = ""
		for b in lg.open_bills(Game.state.player()):
			var t := lg.tally(Game.state.player(), b["items"], b["concessions"])
			for pid in t["by_party"]:
				if not t["by_party"][pid]:
					Game.issue(ConcessionCommand.new("DEU", int(b["id"]), pid))
					break
			if month % 4 == 1:
				Game.issue(WithdrawBillCommand.new("DEU", int(b["id"])))
		pp.refresh()
		await _frames(1)
		pp._set_tab("vote")
		await _frames(1)
		for mid in PoliticsSystem.MINISTRIES:
			pp._set_tab("laws")
			pp._ministry = mid
			pp._law_cat = "Alle"
			pp._open_ministry = mid if month % 5 == 0 else ""
			pp.refresh()
			await _frames(1)
		if month % 6 == 0:
			for key in ["economy", "budget", "population", "military", "social", "diplomacy", "projects", "politics"]:
				game._toggle_panel(key)
				var panel: Node = game.panels[key]
				if "TABS" in panel:
					for t in panel.TABS:
						panel._set_tab(t[0])
						await _frames(1)
				await _frames(1)
		# Bauprojekte: Bereiche durchklicken, bauen, gelegentlich abbrechen
		game._toggle_panel("projects")
		var prj: ProjectsPanel = game.panels["projects"]
		for cat in ProjectsPanel.CATS:
			prj._cat = cat
			prj.refresh()
			await _frames(1)
		var plist: Array = Game.defs.projects["projects"]
		Game.state.player().politics["capital"] = maxf(10.0, float(Game.state.player().politics["capital"]))
		Game.issue(BuildProjectCommand.new("DEU", String(plist[month % plist.size()]["id"])))
		if month % 5 == 4 and not (Game.state.player().projects["active"] as Array).is_empty():
			Game.issue(CancelProjectCommand.new("DEU", int(Game.state.player().projects["active"][0]["uid"])))
		prj.refresh()
		await _frames(1)
		game._toggle_panel("projects")
		# Fernsehnachrichten: anzeigen, weiterblättern, schließen
		if month % 4 == 0:
			News.add(Game.state, "DEU", "Testmeldung %d" % month, "Dies ist eine Testmeldung.", 2)
		game.news_dialog.poll()
		await _frames(2)
		if game.news_dialog.visible:
			game.news_dialog._show_next()
			await _frames(1)
			game.news_dialog._finish()
		Parliament.vote(Game.state, Game.state.player(), "Nachtragshaushalt Test", "econ", 0.0, 0.3)
		Game.sim.advance_days(30)
		EventBus.month_processed.emit(Game.state.date)
		if game.gov_dialog.visible:
			game.gov_dialog.hide()
		if cdlg.visible:
			cdlg._selected = cdlg._selected if not cdlg._selected.is_empty() else []
			cdlg.hide()
		await _frames(1)
