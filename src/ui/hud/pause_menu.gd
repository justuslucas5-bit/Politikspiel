class_name PauseMenu
extends Control
## Spielmenü (Esc): Weiter, Speichern, Laden, Einstellungen, Hauptmenü, Beenden.

var _box: PanelContainer
var _dialog: SaveLoadDialog
var _was_paused := true
var _auto: CheckBox
var _pause_box: CheckBox
signal news_replay
var _news_box: CheckBox
var _cab_box: CheckBox
var _voice_box: CheckBox
var _voice_status: Label


func _on_voice_status(text: String) -> void:
	_voice_status.text = text


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	_box = PanelContainer.new()
	_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_box.grow_vertical = Control.GROW_DIRECTION_BOTH
	_box.custom_minimum_size = Vector2(320, 0)
	add_child(_box)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	_box.add_child(col)
	var t := GameTheme.label("Spielmenü", 22, GameTheme.ACCENT)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(t)
	col.add_child(GameTheme.primary("Weiterspielen", close))
	col.add_child(GameTheme.button("Speichern", func(): _box.hide(); _dialog.open(true)))
	col.add_child(GameTheme.button("Laden", func(): _box.hide(); _dialog.open(false)))
	col.add_child(HSeparator.new())
	var auto := CheckBox.new()
	_auto = auto
	auto.text = "Automatisch speichern (monatlich)"
	auto.button_pressed = true
	auto.toggled.connect(func(on): Settings.autosave_enabled = on; Settings.save())
	col.add_child(auto)
	var pause := CheckBox.new()
	_pause_box = pause
	pause.text = "Bei Warnungen anhalten"
	pause.button_pressed = true
	pause.toggled.connect(func(on): Settings.pause_on_warnings = on; Settings.save())
	col.add_child(pause)
	_news_box = CheckBox.new()
	_news_box.text = "Nachrichten im Fernsehen"
	_news_box.tooltip_text = "Bei wichtigen Ereignissen meldet sich die Nachrichtensprecherin."
	_news_box.toggled.connect(func(on): Settings.news_enabled = on; Settings.save())
	col.add_child(_news_box)
	_cab_box = CheckBox.new()
	_cab_box.text = "Minister melden sich (Lob und Kritik)"
	_cab_box.tooltip_text = "Ministerinnen und Minister sprechen dich zu deinen Entscheidungen an. Warnungen vor einem Sturz kommen immer."
	_cab_box.toggled.connect(func(on): Settings.cabinet_enabled = on; Settings.save())
	col.add_child(_cab_box)
	_voice_box = CheckBox.new()
	_voice_box.text = "Sprecherin liest vor"
	_voice_box.tooltip_text = "Die Meldungen werden mit der deutschen Stimme deines Computers vorgelesen."
	_voice_box.toggled.connect(func(on):
		Settings.news_voice = on
		Settings.save()
		if not on and NewsVoice.instance:
			NewsVoice.instance.stop())
	col.add_child(_voice_box)
	# Mac: mitgeliefertes Sprachprogramm freigeben (macOS sperrt Programme aus dem Internet)
	var vrow := HBoxContainer.new()
	vrow.add_theme_constant_override("separation", 8)
	col.add_child(vrow)
	vrow.add_child(GameTheme.button("Stimme testen", func():
		if NewsVoice.instance:
			if not NewsVoice.instance.status_changed.is_connected(_on_voice_status):
				NewsVoice.instance.status_changed.connect(_on_voice_status)
			NewsVoice.instance.unlock_and_test(), "FlatButton"))
	_voice_status = GameTheme.label("", 12, GameTheme.MUTED)
	_voice_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_voice_status.custom_minimum_size = Vector2(220, 0)
	_voice_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vrow.add_child(_voice_status)
	col.add_child(GameTheme.button("Letzte Nachrichten ansehen", func():
		close()
		news_replay.emit(), "FlatButton"))
	var mrow := HBoxContainer.new()
	mrow.add_theme_constant_override("separation", 8)
	col.add_child(mrow)
	var ml := GameTheme.label("Musik", 14, GameTheme.MUTED)
	ml.tooltip_text = "Taste M schaltet die Musik stumm."
	ml.mouse_filter = Control.MOUSE_FILTER_PASS
	mrow.add_child(ml)
	var vol := HSlider.new()
	vol.min_value = 0.0
	vol.max_value = 1.0
	vol.step = 0.05
	vol.value = Settings.music_volume
	vol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vol.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	vol.value_changed.connect(func(v: float):
		Settings.music_volume = v
		Settings.music_muted = false
		Settings.save())
	mrow.add_child(vol)
	var srow := HBoxContainer.new()
	srow.add_theme_constant_override("separation", 8)
	col.add_child(srow)
	var sl := GameTheme.label("Scrollen", 14, GameTheme.MUTED)
	sl.tooltip_text = "Wie stark Mausrad und Trackpad Karte und Listen bewegen. Weiter links = ruhiger."
	sl.mouse_filter = Control.MOUSE_FILTER_PASS
	srow.add_child(sl)
	var sens := HSlider.new()
	sens.min_value = 0.1
	sens.max_value = 1.5
	sens.step = 0.05
	sens.value = Settings.scroll_sensitivity
	sens.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sens.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var sval := GameTheme.label("%d %%" % roundi(Settings.scroll_sensitivity * 100.0), 13)
	sval.custom_minimum_size = Vector2(46, 0)
	sens.value_changed.connect(func(v: float):
		Settings.scroll_sensitivity = v
		sval.text = "%d %%" % roundi(v * 100.0)
		Settings.save())
	srow.add_child(sens)
	srow.add_child(sval)
	col.add_child(HSeparator.new())
	col.add_child(GameTheme.button("Hauptmenü", func(): get_tree().change_scene_to_file("res://src/main/main_menu.tscn")))
	col.add_child(GameTheme.button("Spiel beenden", func(): get_tree().quit()))
	_dialog = SaveLoadDialog.new()
	_dialog.finished.connect(_on_dialog_finished)
	add_child(_dialog)
	hide()


func open() -> void:
	_was_paused = Game.paused
	Game.set_paused(true)
	_auto.set_pressed_no_signal(Settings.autosave_enabled)
	_pause_box.set_pressed_no_signal(Settings.pause_on_warnings)
	_news_box.set_pressed_no_signal(Settings.news_enabled)
	_cab_box.set_pressed_no_signal(Settings.cabinet_enabled)
	_voice_box.set_pressed_no_signal(Settings.news_voice)
	_box.show()
	_dialog.hide()
	show()


## Direkt zum Laden (nach einem Sturz)
func open_load() -> void:
	open()
	_box.hide()
	_dialog.open(false)


func close() -> void:
	hide()
	Game.set_paused(_was_paused)


func _on_dialog_finished(loaded: bool) -> void:
	if loaded:
		hide()
		get_tree().reload_current_scene()
	else:
		_box.show()
