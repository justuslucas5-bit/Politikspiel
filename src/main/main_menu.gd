extends Control
## Hauptmenü: Neues Spiel, Spiel laden, Beenden.

const GAME_SCENE := "res://src/main/game.tscn"

var _dialog: SaveLoadDialog
var _menu: VBoxContainer
var _map: TextureRect
var _t := 0.0


func _ready() -> void:
	theme = GameTheme.get_theme()
	var bg := ColorRect.new()
	bg.color = GameTheme.BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	# Karte im Hintergrund, die langsam schwenkt
	_map = TextureRect.new()
	# Europa bei Nacht: aus den gemeinfreien Natural-Earth-Karten des Spiels gezeichnet (tools/art/keyart.py)
	_map.texture = load("res://assets/images/titel_europa_nacht.png") as Texture2D
	_map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_map.offset_left = -120
	_map.offset_right = 120
	_map.offset_top = -80
	_map.offset_bottom = 80
	_map.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_map.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_map.modulate = Color(1, 1, 1, 0.95)
	add_child(_map)
	# Abdunklung links (dort steht das Menü) und Vignette
	var shade := TextureRect.new()
	shade.texture = _gradient_tex([Color(GameTheme.BG, 0.97), Color(GameTheme.BG, 0.75), Color(GameTheme.BG, 0.1)], [0.0, 0.35, 0.8], false)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	add_child(shade)
	var vignette := TextureRect.new()
	vignette.texture = _gradient_tex([Color(0, 0, 0, 0), Color(0, 0, 0, 0.6)], [0.55, 1.0], true)
	vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vignette.stretch_mode = TextureRect.STRETCH_SCALE
	add_child(vignette)

	_menu = VBoxContainer.new()
	_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_menu.offset_left = 110
	_menu.alignment = BoxContainer.ALIGNMENT_CENTER
	_menu.add_theme_constant_override("separation", 10)
	add_child(_menu)
	var kicker := GameTheme.heading("Politische Simulation · Europa 2025")
	_menu.add_child(kicker)
	var title := GameTheme.label("MANDAT", 96, GameTheme.TEXT)
	title.add_theme_font_override("font", GameTheme.spaced_font("DisplayBold", 6))
	_menu.add_child(title)
	var line := ColorRect.new()
	line.color = GameTheme.ACCENT
	line.custom_minimum_size = Vector2(64, 3)
	line.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_menu.add_child(line)
	var sub := GameTheme.label("Regieren. Wirtschaften. Bestehen.", 19, GameTheme.MUTED, "DisplayLight")
	_menu.add_child(sub)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 36)
	_menu.add_child(spacer)
	var first := true
	for b in [["Neues Spiel", _new_game], ["Spiel laden", _load], ["Beenden", func(): get_tree().quit()]]:
		var btn := GameTheme.primary(b[0], b[1]) if first else GameTheme.button(b[0], b[1])
		btn.custom_minimum_size = Vector2(300, 52)
		btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		btn.add_theme_font_size_override("font_size", 18)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_menu.add_child(btn)
		first = false
	var version := GameTheme.label("Version 0.3 · Musik: FreePD (gemeinfrei) · Taste M: Musik aus", 12, GameTheme.MUTED)
	version.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	version.position += Vector2(110, -44)
	add_child(version)
	GameTheme.slide_in(_menu, Vector2(-40, 0))

	_dialog = SaveLoadDialog.new()
	_dialog.finished.connect(_on_dialog_finished)
	add_child(_dialog)
	Music.set_mood("menu")


func _process(delta: float) -> void:
	_t += delta
	_map.position = Vector2(sin(_t * 0.05) * 100.0 - 120.0, cos(_t * 0.037) * 60.0 - 80.0)


func _gradient_tex(colors: Array, offsets: Array, radial: bool) -> GradientTexture2D:
	var g := Gradient.new()
	g.colors = PackedColorArray(colors)
	g.offsets = PackedFloat32Array(offsets)
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 256
	gt.height = 256
	if radial:
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.1, 1.1)
	else:
		gt.fill_from = Vector2(0, 0)
		gt.fill_to = Vector2(1, 0)
	return gt


func _new_game() -> void:
	Game.new_game()
	get_tree().change_scene_to_file(GAME_SCENE)


func _load() -> void:
	_menu.hide()
	_dialog.open(false)


func _on_dialog_finished(loaded: bool) -> void:
	if loaded:
		get_tree().change_scene_to_file(GAME_SCENE)
	else:
		_menu.show()


## Einfarbige Karte (Land hell, Meer dunkel) als Hintergrund.
func _map_preview() -> Texture2D:
	var src: Image = (load("res://data/map/provinces.png") as Texture2D).get_image()
	if src.is_compressed():
		src.decompress()
	src.resize(src.get_width() / 3, src.get_height() / 3, Image.INTERPOLATE_NEAREST)
	var img := Image.create(src.get_width(), src.get_height(), false, Image.FORMAT_RGBA8)
	var land := Color(0.13, 0.17, 0.22)
	var playable := Color(0.17, 0.30, 0.40)
	var count: int = Game.defs.province_count()
	for y in src.get_height():
		for x in src.get_width():
			var c := src.get_pixel(x, y)
			var id := int(round(c.r * 255.0)) + 256 * int(round(c.g * 255.0))
			if id == 0:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
			else:
				img.set_pixel(x, y, playable if id <= count else land)
	return ImageTexture.create_from_image(img)
