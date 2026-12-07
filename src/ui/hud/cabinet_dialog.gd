class_name CabinetDialog
extends Control
## Großes Fenster, in dem sich eine Ministerin oder ein Minister persönlich meldet: Porträt im Büro,
## Name und Amt, Lob oder Kritik mit echten Zahlen (Inhalt aus CabinetTalk). Der Text wird mit der
## Stimme der Person vorgelesen. Das Spiel pausiert, solange das Fenster offen ist.

var _portrait: MinisterPortrait
var _badge: Label
var _badge_box: PanelContainer
var _headline: Label
var _who: Label
var _office: Label
var _text: Label
var _date: Label
var _ok: Button
var _voice: NewsVoice
var _frame: PanelContainer
var _was_paused := true
var _reveal := 0.0
var _shown_at := 0
var _current: Dictionary = {}

const CHARS_PER_SEC := 50.0
const TONES := {
	"praise": ["LOB", Color("4ade80")],
	"warn": ["WARNUNG", Color("fbbf24")],
	"alarm": ["LETZTE WARNUNG", Color("f87171")],
}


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
	_frame = PanelContainer.new()
	_frame.add_theme_stylebox_override("panel", GameTheme.panel_box(GameTheme.PANEL_SOLID, GameTheme.BORDER, 18, 0))
	center.add_child(_frame)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	_frame.add_child(row)
	_portrait = MinisterPortrait.new()
	row.add_child(_portrait)
	var right := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		right.add_theme_constant_override("margin_" + side, 26)
	row.add_child(right)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	col.custom_minimum_size = Vector2(520, 0)
	right.add_child(col)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	col.add_child(top)
	_badge_box = PanelContainer.new()
	_badge = GameTheme.label("", 12, Color.BLACK, "Bold")
	_badge_box.add_child(_badge)
	top.add_child(_badge_box)
	_date = GameTheme.label("", 12, GameTheme.MUTED)
	_date.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(_date)
	_headline = GameTheme.label("", 26, GameTheme.TEXT, "Bold")
	_headline.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_headline)
	_who = GameTheme.label("", 17, GameTheme.ACCENT, "Bold")
	col.add_child(_who)
	_office = GameTheme.label("", 13, GameTheme.MUTED)
	col.add_child(_office)
	col.add_child(HSeparator.new())
	_text = GameTheme.label("", 18)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(520, 230)
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_text.mouse_filter = Control.MOUSE_FILTER_STOP
	_text.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and (e as InputEventMouseButton).pressed:
			_reveal = 1e9)
	col.add_child(_text)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	buttons.add_theme_constant_override("separation", 8)
	col.add_child(buttons)
	var off := GameTheme.button("Ministermeldungen ausschalten", func():
		Settings.cabinet_enabled = false
		Settings.save()
		_queue().clear()
		_finish(), "FlatButton")
	off.tooltip_text = "Im Spielmenü wieder einschalten. Warnungen vor einem Sturz kommen trotzdem."
	buttons.add_child(off)
	_ok = GameTheme.primary("Verstanden", _show_next)
	buttons.add_child(_ok)
	_voice = NewsVoice.new()
	add_child(_voice)
	hide()


func _queue() -> Array:
	return Game.state.world.get_or_add("cabinet_queue", [])


## Prüft die Warteschlange und öffnet das Fenster, wenn eine Meldung ansteht
func poll() -> void:
	if visible or Game.state == null:
		return
	var q := _queue()
	if q.is_empty():
		return
	if not Settings.cabinet_enabled:
		# Warnungen vor dem Sturz kommen immer, alles andere entfällt
		var keep := q.filter(func(it): return String(it.get("tone", "")) == "alarm" or String(it.get("topic", "")).begins_with("crisis"))
		q.clear()
		q.append_array(keep)
		if q.is_empty():
			return
	_was_paused = Game.paused
	Game.set_paused(true)
	_shown_at = Time.get_ticks_msec()
	show()
	_show_next()


func _show_next() -> void:
	var q := _queue()
	if q.is_empty():
		_finish()
		return
	_current = q.pop_front()
	var tone: Array = TONES.get(String(_current.get("tone", "warn")), TONES["warn"])
	_badge.text = "  %s  " % tone[0]
	_badge_box.add_theme_stylebox_override("panel", GameTheme.flat(tone[1], Color.TRANSPARENT, 6, 8, 3))
	_frame.add_theme_stylebox_override("panel", GameTheme.panel_box(GameTheme.PANEL_SOLID, (tone[1] as Color).darkened(0.35), 18, 0))
	_date.text = String(_current.get("date", ""))
	_headline.text = String(_current.get("headline", ""))
	var party := String(_current.get("party", ""))
	_who.text = String(_current.get("name", "")) + ("" if party == "" else "  ·  " + party)
	_office.text = String(_current.get("office", ""))
	_text.text = "„%s“" % String(_current.get("text", ""))
	_text.visible_characters = 0
	_reveal = 0.0
	var c := Game.state.player()
	_portrait.setup(String(_current.get("portrait", "m1")), c.color if c else Color("3b82f6"), String(_current.get("tone", "warn")))
	_voice.speak(News._speakable(String(_current.get("text", "")).replace("\u00A0", " ")), String(_current.get("voice", "kerstin")))
	_ok.text = "Weiter (%d)" % q.size() if not q.is_empty() else "Verstanden"


func _process(delta: float) -> void:
	if not visible:
		return
	var total := _text.get_total_character_count()
	if _text.visible_characters >= 0 and _text.visible_characters < total:
		_reveal += delta * CHARS_PER_SEC
		_text.visible_characters = mini(total, int(_reveal))
		if _text.visible_characters >= total:
			_text.visible_characters = -1
	_portrait.talking = (_text.visible_characters >= 0 and _text.visible_characters < total) or _voice.speaking()


func _finish() -> void:
	_voice.stop()
	hide()
	_portrait.talking = false
	Game.set_paused(_was_paused)


func _unhandled_key_input(event: InputEvent) -> void:
	if visible and Time.get_ticks_msec() - _shown_at < 1500:
		get_viewport().set_input_as_handled()
		return
	if visible and event.is_pressed() and (event as InputEventKey).keycode in [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		if (event as InputEventKey).keycode == KEY_ESCAPE:
			_queue().clear()
			_finish()
		else:
			_show_next()
		get_viewport().set_input_as_handled()
