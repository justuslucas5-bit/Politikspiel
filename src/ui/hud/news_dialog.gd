class_name NewsDialog
extends Control
## Fernsehnachrichten als großes Fenster: Studio mit Sprecherin, Schlagzeile, Sprechertext.
## Zeigt die Meldungen aus Game.state.news nacheinander. Das Spiel pausiert, solange die Sendung läuft.

var _studio: NewsStudio
var _text: Label
var _date: Label
var _next: Button
var _close: Button
var _was_paused := true
var _reveal := 0.0
var _current: Dictionary = {}
var _shown_at := 0
var _voice: NewsVoice
var _unlock: Button

const CHARS_PER_SEC := 55.0


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	# Fernseher: dunkler Rahmen, Bildschirm, darunter der Sprechertext
	var tv := PanelContainer.new()
	tv.add_theme_stylebox_override("panel", GameTheme.panel_box(Color("05080f"), Color("2b3445"), 22, 16))
	center.add_child(tv)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	tv.add_child(col)
	_voice = NewsVoice.new()
	add_child(_voice)
	_studio = NewsStudio.new()
	col.add_child(_studio)
	var cap := PanelContainer.new()
	cap.add_theme_stylebox_override("panel", GameTheme.panel_box(GameTheme.PANEL, GameTheme.BORDER, 10, 14))
	col.add_child(cap)
	var ccol := VBoxContainer.new()
	ccol.add_theme_constant_override("separation", 6)
	cap.add_child(ccol)
	_date = GameTheme.label("", 12, GameTheme.MUTED)
	ccol.add_child(_date)
	_text = GameTheme.label("", 16)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(728, 96)
	_text.mouse_filter = Control.MOUSE_FILTER_STOP
	_text.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and (e as InputEventMouseButton).pressed:
			_reveal = 1e9)
	ccol.add_child(_text)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 8)
	ccol.add_child(row)
	# Wenn macOS das mitgelieferte Sprachprogramm sperrt: Freigabe direkt hier
	_unlock = GameTheme.button("Stimme Kerstin freigeben", func():
		_unlock.hide()
		_voice.unlock_and_test(), "FlatButton")
	_unlock.tooltip_text = "macOS sperrt Programme aus dem Internet beim ersten Start. Ein Klick hebt die Sperre für die mitgelieferte Stimme auf."
	_unlock.hide()
	row.add_child(_unlock)
	_voice.status_changed.connect(func(t: String):
		_unlock.visible = _voice.kerstin_failed and OS.get_name() == "macOS")
	var off := GameTheme.button("Nachrichten ausschalten", func():
		Settings.news_enabled = false
		Settings.save()
		Game.state.news.clear()
		_finish(), "FlatButton")
	off.tooltip_text = "Im Spielmenü wieder einschalten."
	row.add_child(off)
	_close = GameTheme.button("Schließen", func():
		Game.state.news.clear()
		_finish())
	row.add_child(_close)
	_next = GameTheme.primary("Nächste Meldung", _show_next)
	row.add_child(_next)
	hide()


## Prüft die Warteschlange und startet die Sendung, wenn es etwas zu zeigen gibt
func poll() -> void:
	if visible or Game.state == null or Game.state.news.is_empty():
		return
	if not Settings.news_enabled:
		Game.state.news.clear()
		return
	_was_paused = Game.paused
	Game.set_paused(true)
	_shown_at = Time.get_ticks_msec()
	print("[Nachrichten] Sendung startet: %d Meldung(en)" % Game.state.news.size())
	show()
	_show_next()


## Letzte Sendungen noch einmal zeigen (Knopf im Spielmenü)
func replay() -> void:
	var arch: Array = Game.state.world.get("news_archive", []) if Game.state else []
	if arch.is_empty() or visible:
		return
	for item in arch:
		Game.state.news.append((item as Dictionary).duplicate())
	var was := Settings.news_enabled
	Settings.news_enabled = true
	poll()
	Settings.news_enabled = was


func _show_next() -> void:
	if Game.state.news.is_empty():
		_finish()
		return
	_current = Game.state.news.pop_front()
	var c := Game.state.player()
	_studio.headline = String(_current["headline"])
	_studio.country_color = c.color if c else Color("3b82f6")
	_studio.ticker = _ticker_text(c)
	_date.text = "%s · %s" % [NewsStudio.CHANNEL, _current["date"]]
	_text.text = String(_current["text"])
	_text.visible_characters = 0
	_reveal = 0.0
	_studio.talking = true
	_voice.speak(String(_current["text"]))
	_update_buttons()


func _update_buttons() -> void:
	var more := Game.state.news.size()
	_next.visible = more > 0
	_next.text = "Nächste Meldung (%d)" % more
	_close.text = "Weiter" if more == 0 else "Alle schließen"
	if more == 0:
		_close.theme_type_variation = ""


func _process(delta: float) -> void:
	if not visible:
		return
	var total := _text.get_total_character_count()
	if _text.visible_characters >= 0 and _text.visible_characters < total:
		_reveal += delta * CHARS_PER_SEC
		_text.visible_characters = mini(total, int(_reveal))
		if _text.visible_characters >= total:
			_text.visible_characters = -1
	# Mund bewegt sich, solange getippt wird oder die Stimme noch spricht
	_studio.talking = (_text.visible_characters >= 0 and _text.visible_characters < total) or _voice.speaking()


func _finish() -> void:
	_voice.stop()
	hide()
	_studio.talking = false
	Game.set_paused(_was_paused)


func _unhandled_key_input(event: InputEvent) -> void:
	# In der ersten Sekunde keine Tasten: sonst schließt die Leertaste (Zeit starten) die Sendung sofort
	if visible and Time.get_ticks_msec() - _shown_at < 1500:
		get_viewport().set_input_as_handled()
		return
	if visible and event.is_pressed() and (event as InputEventKey).keycode in [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		if (event as InputEventKey).keycode != KEY_ESCAPE and not Game.state.news.is_empty():
			_show_next()
		else:
			Game.state.news.clear()
			_finish()
		get_viewport().set_input_as_handled()


func _ticker_text(c: CountryState) -> String:
	if c == null:
		return ""
	var parts := [
		"Wachstum %s" % Fmt.pct(c.growth), "Inflation %s" % Fmt.pct(c.inflation),
		"Arbeitslosigkeit %s" % Fmt.pct(c.unemployment), "Staatsschulden %s des BIP" % Fmt.pct(c.debt_ratio() * 100.0, 0),
		"Zustimmung zur Regierung %s" % Fmt.pct(c.approval, 0),
		"Energiepreis Weltmarkt %d %% von 2025" % roundi(float(Game.state.world.get("energy_price", 1.0)) * 100.0),
	]
	return "    +++    ".join(parts) + "    +++"
