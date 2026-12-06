extends Control
## Hauptmenü: Neues Spiel, Spiel laden, Beenden.

const GAME_SCENE := "res://src/main/game.tscn"

var _dialog: SaveLoadDialog
var _menu: VBoxContainer


func _ready() -> void:
	theme = GameTheme.get_theme()
	var bg := ColorRect.new()
	bg.color = GameTheme.BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var map := TextureRect.new()
	map.texture = _map_preview()
	map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	map.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	map.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	map.modulate = Color(1, 1, 1, 0.35)
	add_child(map)

	_menu = VBoxContainer.new()
	_menu.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_menu.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_menu.grow_vertical = Control.GROW_DIRECTION_BOTH
	_menu.custom_minimum_size = Vector2(360, 0)
	_menu.add_theme_constant_override("separation", 12)
	add_child(_menu)
	var title := GameTheme.label("MANDAT", 64, GameTheme.ACCENT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_menu.add_child(title)
	var sub := GameTheme.label("Regieren. Wirtschaften. Bestehen.", 18, GameTheme.MUTED)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_menu.add_child(sub)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 24)
	_menu.add_child(spacer)
	for b in [["Neues Spiel", _new_game], ["Spiel laden", _load], ["Beenden", func(): get_tree().quit()]]:
		var btn := GameTheme.button(b[0], b[1])
		btn.custom_minimum_size = Vector2(0, 48)
		btn.add_theme_font_size_override("font_size", 19)
		_menu.add_child(btn)
	var version := GameTheme.label("Meilenstein 1 · Europa 2025", 12, GameTheme.MUTED)
	version.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	version.position += Vector2(16, -28)
	add_child(version)

	_dialog = SaveLoadDialog.new()
	_dialog.finished.connect(_on_dialog_finished)
	add_child(_dialog)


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
	var land := Color(0.22, 0.27, 0.34)
	var playable := Color(0.36, 0.40, 0.46)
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
