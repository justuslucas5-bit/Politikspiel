class_name GameTheme
extends RefCounted
## Farben, Schriften und Godot-Theme der Oberfläche.
## Stil: dunkles Glas über der Karte, kühler Cyan-Akzent, Gold für Hervorhebungen,
## Schrift Inter (liegt in assets/fonts, Lizenz OFL).

const BG := Color("0a0e13")
const PANEL := Color(0.055, 0.075, 0.105, 0.97)
const PANEL_SOLID := Color("0e131b")
const PANEL_LIGHT := Color("161e2a")
const PANEL_HOVER := Color("1d2735")
const BORDER := Color("243041")
const ACCENT := Color("4cc2ff")
const GOLD := Color("e3b341")
const TEXT := Color("e8edf3")
const MUTED := Color("8a96a6")
const GOOD := Color("4ade80")
const BAD := Color("f87171")
const WARN := Color("fbbf24")

const FONT_DIR := "res://assets/fonts/"

static var _theme: Theme
static var _fonts := {}


static func font(weight: String = "Regular") -> Font:
	if not _fonts.has(weight):
		var path := FONT_DIR + "Inter-" + weight + ".otf"
		if weight.begins_with("Display"):
			path = FONT_DIR + "InterDisplay-" + weight.substr(7) + ".otf"
		_fonts[weight] = load(path) if ResourceLoader.exists(path) else ThemeDB.fallback_font
	return _fonts[weight]


## Schrift mit zusätzlichem Zeichenabstand (für Überschriften in Großbuchstaben)
static func spaced_font(weight: String, spacing: int) -> Font:
	var key := "%s_%d" % [weight, spacing]
	if not _fonts.has(key):
		var fv := FontVariation.new()
		fv.base_font = font(weight)
		fv.spacing_glyph = spacing
		_fonts[key] = fv
	return _fonts[key]


static func get_theme() -> Theme:
	if _theme == null:
		_theme = _build()
	return _theme


static func panel_box(bg: Color = PANEL, border: Color = BORDER, radius: int = 12, pad: int = 14) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(pad)
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 18
	sb.shadow_offset = Vector2(0, 6)
	sb.anti_aliasing = true
	return sb


static func flat(bg: Color, border: Color = Color.TRANSPARENT, radius: int = 8, pad_h: int = 12, pad_v: int = 7) -> StyleBoxFlat:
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
	sb.anti_aliasing = true
	return sb


static func _circle(size: int, col: Color, ring: Color = Color.TRANSPARENT) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c := (size - 1) / 2.0
	for y in size:
		for x in size:
			var d := Vector2(x - c, y - c).length()
			var a := clampf(c - d + 0.5, 0.0, 1.0)
			var px := col
			if ring.a > 0.0 and d > c - 2.5:
				px = ring
			px.a *= a
			img.set_pixel(x, y, px)
	return ImageTexture.create_from_image(img)


static func _build() -> Theme:
	var t := Theme.new()
	t.default_font = font("Regular")
	t.default_font_size = 15
	for type in ["Label", "Button", "CheckBox", "LineEdit", "ItemList", "TabBar", "TooltipLabel"]:
		t.set_color("font_color", type, TEXT)

	# Knöpfe: ruhig, beim Überfahren Akzentrand, aktiv mit Akzentfläche
	t.set_font("font", "Button", font("Medium"))
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", ACCENT)
	t.set_color("font_hover_pressed_color", "Button", ACCENT.lightened(0.2))
	t.set_color("font_focus_color", "Button", TEXT)
	t.set_color("font_disabled_color", "Button", MUTED.darkened(0.35))
	t.set_stylebox("normal", "Button", flat(PANEL_LIGHT, BORDER))
	t.set_stylebox("hover", "Button", flat(PANEL_HOVER, ACCENT.darkened(0.35)))
	t.set_stylebox("pressed", "Button", flat(Color(ACCENT, 0.14), ACCENT))
	t.set_stylebox("hover_pressed", "Button", flat(Color(ACCENT, 0.2), ACCENT))
	t.set_stylebox("disabled", "Button", flat(Color(PANEL_LIGHT, 0.5), Color(BORDER, 0.5)))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())

	# Hauptaktion (z. B. "Gesetz einbringen")
	t.set_type_variation("PrimaryButton", "Button")
	t.set_stylebox("normal", "PrimaryButton", flat(ACCENT.darkened(0.15), Color.TRANSPARENT))
	t.set_stylebox("hover", "PrimaryButton", flat(ACCENT, Color.TRANSPARENT))
	t.set_stylebox("pressed", "PrimaryButton", flat(ACCENT.darkened(0.3), Color.TRANSPARENT))
	t.set_stylebox("disabled", "PrimaryButton", flat(Color(ACCENT, 0.15), Color.TRANSPARENT))
	t.set_color("font_color", "PrimaryButton", BG)
	t.set_color("font_hover_color", "PrimaryButton", BG)
	t.set_color("font_pressed_color", "PrimaryButton", BG)
	t.set_color("font_disabled_color", "PrimaryButton", MUTED)
	t.set_font("font", "PrimaryButton", font("SemiBold"))

	# Flache Knöpfe ohne Rahmen (Navigation, Symbole)
	t.set_type_variation("FlatButton", "Button")
	t.set_stylebox("normal", "FlatButton", flat(Color.TRANSPARENT))
	t.set_stylebox("hover", "FlatButton", flat(Color(1, 1, 1, 0.05)))
	t.set_stylebox("pressed", "FlatButton", flat(Color(ACCENT, 0.12)))
	t.set_stylebox("hover_pressed", "FlatButton", flat(Color(ACCENT, 0.18)))

	# Flächen
	t.set_stylebox("panel", "PanelContainer", panel_box())
	t.set_stylebox("panel", "Panel", panel_box())
	t.set_type_variation("CardPanel", "PanelContainer")
	t.set_stylebox("panel", "CardPanel", flat(Color(1, 1, 1, 0.03), Color(1, 1, 1, 0.06), 10, 12, 10))
	t.set_stylebox("panel", "TooltipPanel", flat(Color("070a0e"), Color(ACCENT, 0.45), 8, 12, 10))
	t.set_font_size("font_size", "TooltipLabel", 14)

	# Schieberegler mit rundem Griff
	t.set_stylebox("slider", "HSlider", flat(Color(1, 1, 1, 0.08), Color.TRANSPARENT, 4, 0, 2))
	t.set_stylebox("grabber_area", "HSlider", flat(ACCENT.darkened(0.25), Color.TRANSPARENT, 4, 0, 2))
	t.set_stylebox("grabber_area_highlight", "HSlider", flat(ACCENT, Color.TRANSPARENT, 4, 0, 2))
	t.set_icon("grabber", "HSlider", _circle(16, TEXT))
	t.set_icon("grabber_highlight", "HSlider", _circle(16, Color.WHITE, ACCENT))

	# Balken
	t.set_stylebox("background", "ProgressBar", flat(Color(1, 1, 1, 0.07), Color.TRANSPARENT, 5, 0, 0))
	t.set_stylebox("fill", "ProgressBar", flat(ACCENT, Color.TRANSPARENT, 5, 0, 0))

	# Bildlaufleisten schmal und dezent
	for sb_type in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", sb_type, flat(Color.TRANSPARENT, Color.TRANSPARENT, 4, 3, 3))
		t.set_stylebox("grabber", sb_type, flat(Color(1, 1, 1, 0.12), Color.TRANSPARENT, 4, 3, 3))
		t.set_stylebox("grabber_highlight", sb_type, flat(Color(1, 1, 1, 0.22), Color.TRANSPARENT, 4, 3, 3))
		t.set_stylebox("grabber_pressed", sb_type, flat(Color(ACCENT, 0.5), Color.TRANSPARENT, 4, 3, 3))

	# Eingaben, Listen, Auswahl
	t.set_stylebox("normal", "LineEdit", flat(Color("070a0e"), BORDER, 8, 10, 8))
	t.set_stylebox("focus", "LineEdit", flat(Color("070a0e"), ACCENT, 8, 10, 8))
	t.set_stylebox("panel", "ItemList", flat(Color("070a0e"), BORDER, 8, 8, 8))
	t.set_stylebox("selected", "ItemList", flat(Color(ACCENT, 0.18)))
	t.set_stylebox("selected_focus", "ItemList", flat(Color(ACCENT, 0.18)))
	t.set_stylebox("hovered", "ItemList", flat(Color(1, 1, 1, 0.04)))
	t.set_stylebox("focus", "ItemList", StyleBoxEmpty.new())
	t.set_constant("v_separation", "ItemList", 8)
	t.set_color("font_hover_color", "CheckBox", Color.WHITE)
	t.set_color("font_pressed_color", "CheckBox", TEXT)
	t.set_color("font_hover_pressed_color", "CheckBox", Color.WHITE)
	for st in ["normal", "pressed", "hover", "hover_pressed", "focus"]:
		t.set_stylebox(st, "CheckBox", flat(Color.TRANSPARENT, Color.TRANSPARENT, 6, 4, 4))
	t.set_stylebox("normal", "OptionButton", flat(PANEL_LIGHT, BORDER))
	t.set_stylebox("hover", "OptionButton", flat(PANEL_HOVER, ACCENT.darkened(0.35)))
	t.set_stylebox("pressed", "OptionButton", flat(PANEL_HOVER, ACCENT))
	t.set_stylebox("panel", "PopupMenu", flat(PANEL_SOLID, BORDER, 8, 6, 6))
	t.set_stylebox("hover", "PopupMenu", flat(Color(ACCENT, 0.18), Color.TRANSPARENT, 6, 6, 4))
	t.set_color("font_color", "PopupMenu", TEXT)
	t.set_color("font_hover_color", "PopupMenu", Color.WHITE)

	# Reiter
	t.set_stylebox("tab_selected", "TabBar", _tab(true))
	t.set_stylebox("tab_unselected", "TabBar", _tab(false))
	t.set_stylebox("tab_hovered", "TabBar", _tab(false, true))
	t.set_stylebox("tab_focus", "TabBar", StyleBoxEmpty.new())
	t.set_color("font_selected_color", "TabBar", Color.WHITE)
	t.set_color("font_unselected_color", "TabBar", MUTED)
	t.set_color("font_hovered_color", "TabBar", TEXT)
	t.set_font("font", "TabBar", font("Medium"))

	t.set_constant("separation", "VBoxContainer", 6)
	t.set_constant("separation", "HBoxContainer", 8)
	var line := StyleBoxLine.new()
	line.color = Color(1, 1, 1, 0.07)
	line.thickness = 1
	t.set_stylebox("separator", "HSeparator", line)
	var vline := StyleBoxLine.new()
	vline.color = Color(1, 1, 1, 0.08)
	vline.thickness = 1
	vline.vertical = true
	t.set_stylebox("separator", "VSeparator", vline)
	return t


static func _tab(selected: bool, hover: bool = false) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(ACCENT, 0.10) if selected else (Color(1, 1, 1, 0.04) if hover else Color.TRANSPARENT)
	sb.border_color = ACCENT if selected else Color.TRANSPARENT
	sb.border_width_bottom = 2
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	sb.corner_radius_top_left = 6
	sb.corner_radius_top_right = 6
	return sb


# --- Bausteine für Oberflächen in Code ---

static func label(text: String, size: int = 15, color: Color = TEXT, weight: String = "Regular") -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if weight != "Regular":
		l.add_theme_font_override("font", font(weight))
	return l


## Kleine Überschrift in Großbuchstaben mit Abstand
static func heading(text: String, color: Color = ACCENT) -> Label:
	var l := label(text.to_upper(), 11, color)
	l.add_theme_font_override("font", spaced_font("SemiBold", 1))
	return l


static func title(text: String, size: int = 22) -> Label:
	return label(text, size, TEXT, "SemiBold")


static func button(text: String, callback: Callable = Callable(), variation: String = "") -> Button:
	var b := Button.new()
	b.text = text
	if variation != "":
		b.theme_type_variation = variation
	if callback.is_valid():
		b.pressed.connect(callback)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return b


static func primary(text: String, callback: Callable = Callable()) -> Button:
	return button(text, callback, "PrimaryButton")


static func good_bad(v: float, good_if_high: bool = true) -> Color:
	if absf(v) < 0.0001:
		return TEXT
	return GOOD if (v > 0.0) == good_if_high else BAD


## Weiches Einblenden (z. B. beim Öffnen eines Panels)
static func slide_in(c: Control, from: Vector2 = Vector2(-24, 0)) -> void:
	var target := c.position
	c.position = target + from
	c.modulate.a = 0.0
	var tw := c.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "position", target, 0.22)
	tw.tween_property(c, "modulate:a", 1.0, 0.18)
