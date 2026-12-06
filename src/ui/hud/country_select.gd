class_name CountrySelect
extends Control
## Landauswahl zu Beginn: Klick auf ein Land, Kennzahlen ansehen, bestätigen.

signal confirmed(country_id: String)
signal focus_requested(country_id: String)

var _card: PanelContainer
var _title: Label
var _flag: ColorRect
var _info: Label
var _play: Button
var _chosen := ""
var _name_edit: LineEdit
var _gender := "m"
var _g_m: Button
var _g_f: Button
var _hits: HBoxContainer


func _on_search(t: String) -> void:
	for ch in _hits.get_children():
		ch.queue_free()
	if t.strip_edges().length() < 2:
		return
	var ids := CountryFilter.ids(Game.state, Game.defs, "", t)
	for id in ids.slice(0, 6):
		_hits.add_child(GameTheme.button(Game.state.country(id).name, _pick.bind(id), "FlatButton"))


func _pick(id: String) -> void:
	choose(id)
	focus_requested.emit(id)


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var banner := PanelContainer.new()
	banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	banner.position.y = 20
	banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	add_child(banner)
	var bcol := VBoxContainer.new()
	banner.add_child(bcol)
	var t := GameTheme.label("Wähle dein Land", 24, GameTheme.ACCENT)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bcol.add_child(t)
	var s := GameTheme.label("Klicke auf ein Land der Karte. Mausrad zoomt, rechte Maustaste verschiebt.", 14, GameTheme.MUTED)
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bcol.add_child(s)
	# Suche: kleine Länder sind auf der Weltkarte schwer zu treffen
	var srow := HBoxContainer.new()
	srow.alignment = BoxContainer.ALIGNMENT_CENTER
	srow.add_theme_constant_override("separation", 6)
	bcol.add_child(srow)
	var search := LineEdit.new()
	search.placeholder_text = "oder Land suchen, z. B. Japan"
	search.custom_minimum_size = Vector2(320, 34)
	search.clear_button_enabled = true
	srow.add_child(search)
	_hits = HBoxContainer.new()
	_hits.alignment = BoxContainer.ALIGNMENT_CENTER
	_hits.add_theme_constant_override("separation", 4)
	bcol.add_child(_hits)
	search.text_changed.connect(_on_search)
	search.text_submitted.connect(func(t: String):
		var ids := CountryFilter.ids(Game.state, Game.defs, "", t)
		if not ids.is_empty():
			_pick(ids[0]))

	_card = PanelContainer.new()
	_card.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_card.position.y -= 30
	_card.custom_minimum_size = Vector2(520, 0)
	add_child(_card)
	var col := VBoxContainer.new()
	_card.add_child(col)
	var head := HBoxContainer.new()
	col.add_child(head)
	_flag = ColorRect.new()
	_flag.custom_minimum_size = Vector2(30, 20)
	_flag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_flag)
	_title = GameTheme.label("", 24)
	head.add_child(_title)
	_info = GameTheme.label("", 15)
	col.add_child(_info)
	# Name des Spielers: so stellt ihn die Nachrichtensprecherin vor
	var nrow := HBoxContainer.new()
	nrow.add_theme_constant_override("separation", 8)
	col.add_child(nrow)
	nrow.add_child(GameTheme.label("Dein Name", 14, GameTheme.MUTED))
	_name_edit = LineEdit.new()
	_name_edit.placeholder_text = "Vorname Nachname"
	_name_edit.max_length = 40
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_edit.text = Settings.player_name
	nrow.add_child(_name_edit)
	_g_m = GameTheme.button("Herr", func(): _set_gender("m"), "FlatButton")
	_g_f = GameTheme.button("Frau", func(): _set_gender("f"), "FlatButton")
	for b in [_g_m, _g_f]:
		b.toggle_mode = true
		nrow.add_child(b)
	_set_gender(Settings.player_gender)
	_play = GameTheme.primary("Spielen", func(): confirmed.emit(_chosen))
	_play.add_theme_font_size_override("font_size", 18)
	col.add_child(_play)
	_card.hide()


func _set_gender(g: String) -> void:
	_gender = g
	_g_m.set_pressed_no_signal(g == "m")
	_g_f.set_pressed_no_signal(g == "f")


## Name und Anrede für Nachrichten und Amtsbezeichnung
func player_name() -> String:
	return _name_edit.text.strip_edges()


func player_gender() -> String:
	return _gender


func choose(country_id: String) -> void:
	if country_id == "":
		return
	_chosen = country_id
	var c := Game.state.country(country_id)
	_flag.color = c.color
	_title.text = c.name
	var lines := [
		"Einwohner: %s Mio.    BIP: %s" % [Fmt.number(c.population, 1), Fmt.bn(c.gdp)],
		"BIP pro Kopf: %s €    Wachstum: %s" % [Fmt.number(c.gdp_per_capita(), 0), Fmt.pct(c.growth)],
		"Arbeitslosigkeit: %s    Inflation: %s" % [Fmt.pct(c.unemployment), Fmt.pct(c.inflation)],
		"Staatsschulden: %s des BIP    Defizit: %s" % [Fmt.pct(c.debt_ratio() * 100.0, 0), Fmt.pct(c.deficit_pct())],
		"Zustimmung zur Regierung: %s" % Fmt.pct(c.approval),
	]
	_info.text = "\n".join(lines)
	_play.text = "Mit %s spielen" % c.name
	_card.show()
