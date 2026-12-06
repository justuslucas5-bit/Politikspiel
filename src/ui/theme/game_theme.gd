class_name GameTheme
extends RefCounted
## Farben und Godot-Theme der Oberfläche: dunkler Kartentisch, klare Typografie,
## goldener Akzent. Alle Panels nutzen diese Werte, damit das Spiel einheitlich aussieht.

const BG := Color("11151b")
const PANEL := Color("181e27")
const PANEL_LIGHT := Color("212936")
const BORDER := Color("2e3846")
const ACCENT := Color("d4a945")
const TEXT := Color("e6e9ee")
const MUTED := Color("97a1ae")
const GOOD := Color("6fbf73")
const BAD := Color("e06c6c")
const WARN := Color("e0b24f")

static var _theme: Theme


static func get_theme() -> Theme:
	if _theme == null:
		_theme = _build()
	return _theme


static func panel_box(bg: Color = PANEL, border: Color = BORDER, radius: int = 6, pad: int = 12) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(pad)
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 6
	return sb


static func _flat(bg: Color, border: Color = Color.TRANSPARENT, radius: int = 4, pad_h: int = 10, pad_v: int = 6) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	if border.a > 0.0:
		sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb


static func _build() -> Theme:
	var t := Theme.new()
	t.default_font_size = 15
	t.set_color("font_color", "Label", TEXT)
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", BG)
	t.set_color("font_disabled_color", "Button", MUTED.darkened(0.3))
	t.set_stylebox("normal", "Button", _flat(PANEL_LIGHT, BORDER))
	t.set_stylebox("hover", "Button", _flat(PANEL_LIGHT.lightened(0.08), ACCENT.darkened(0.3)))
	t.set_stylebox("pressed", "Button", _flat(ACCENT, ACCENT))
	t.set_stylebox("disabled", "Button", _flat(PANEL, BORDER))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_stylebox("panel", "PanelContainer", panel_box())
	t.set_stylebox("panel", "Panel", panel_box())
	t.set_stylebox("panel", "TooltipPanel", _flat(Color("0d1117"), ACCENT.darkened(0.4), 4, 10, 8))
	t.set_color("font_color", "TooltipLabel", TEXT)
	t.set_font_size("font_size", "TooltipLabel", 14)
	# Schieberegler
	var track := _flat(Color("0f141a"), BORDER, 3, 0, 3)
	t.set_stylebox("slider", "HSlider", track)
	var fill := _flat(ACCENT.darkened(0.35), Color.TRANSPARENT, 3, 0, 3)
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", _flat(ACCENT.darkened(0.2), Color.TRANSPARENT, 3, 0, 3))
	# Balken
	t.set_stylebox("background", "ProgressBar", _flat(Color("0f141a"), BORDER, 3, 0, 0))
	t.set_stylebox("fill", "ProgressBar", _flat(ACCENT, Color.TRANSPARENT, 3, 0, 0))
	# Eingabefelder und Listen
	t.set_stylebox("normal", "LineEdit", _flat(Color("0f141a"), BORDER, 4, 8, 6))
	t.set_stylebox("focus", "LineEdit", _flat(Color("0f141a"), ACCENT, 4, 8, 6))
	t.set_color("font_color", "LineEdit", TEXT)
	t.set_stylebox("panel", "ItemList", _flat(Color("0f141a"), BORDER, 4, 6, 6))
	t.set_color("font_color", "ItemList", TEXT)
	t.set_stylebox("selected", "ItemList", _flat(ACCENT.darkened(0.5)))
	t.set_stylebox("selected_focus", "ItemList", _flat(ACCENT.darkened(0.5)))
	t.set_color("font_color", "CheckBox", TEXT)
	t.set_color("font_pressed_color", "CheckBox", TEXT)
	t.set_color("font_hover_color", "CheckBox", Color.WHITE)
	t.set_color("font_hover_pressed_color", "CheckBox", Color.WHITE)
	for st in ["normal", "pressed", "hover", "hover_pressed"]:
		t.set_stylebox(st, "CheckBox", _flat(Color.TRANSPARENT, Color.TRANSPARENT, 4, 4, 4))
	t.set_constant("separation", "VBoxContainer", 6)
	t.set_constant("separation", "HBoxContainer", 8)
	t.set_stylebox("separator", "HSeparator", _line())
	return t


static func _line() -> StyleBoxLine:
	var l := StyleBoxLine.new()
	l.color = BORDER
	l.thickness = 1
	return l


## Hilfen zum Aufbau von Oberflächen in Code
static func label(text: String, size: int = 15, color: Color = TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


static func heading(text: String) -> Label:
	var l := label(text.to_upper(), 13, ACCENT)
	return l


static func button(text: String, callback: Callable = Callable()) -> Button:
	var b := Button.new()
	b.text = text
	if callback.is_valid():
		b.pressed.connect(callback)
	return b


static func good_bad(v: float, good_if_high: bool = true) -> Color:
	if absf(v) < 0.0001:
		return TEXT
	return GOOD if (v > 0.0) == good_if_high else BAD
