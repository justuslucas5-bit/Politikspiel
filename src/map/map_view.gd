class_name MapView
extends Node2D
## Zeigt die Weltkarte, färbt sie je Kartenmodus und meldet Klicks auf Provinzen.

signal province_clicked(province_id: int)
signal province_hovered(province_id: int)

const ID_TEXTURE := "res://data/map/provinces.png"
const SHADER := "res://assets/shaders/map.gdshader"

var mode: String = "political"
var province_count: int = 0
var selected_province: int = -1

var _sprite: Sprite2D
var _material: ShaderMaterial
var _id_image: Image
var _color_image: Image
var _color_tex: ImageTexture
var _occ_image: Image
var _occ_tex: ImageTexture
var _side_image: Image
var _side_tex: ImageTexture
var _labels: MapLabels
var _owner_index: Dictionary = {}   ## Land-ID -> Nummer im Alpha-Kanal
var _hovered: int = -1


func _ready() -> void:
	var tex: Texture2D = load(ID_TEXTURE)
	_id_image = tex.get_image()
	if _id_image.is_compressed():
		_id_image.decompress()
	_material = ShaderMaterial.new()
	_material.shader = load(SHADER)
	_material.set_shader_parameter("id_tex", tex)
	_material.set_shader_parameter("id_size", Vector2(_id_image.get_size()))
	_sprite = Sprite2D.new()
	_sprite.texture = tex
	_sprite.centered = false
	_sprite.material = _material
	add_child(_sprite)
	_labels = MapLabels.new()
	add_child(_labels)

	var defs: Definitions = Game.defs
	province_count = defs.province_count()
	var total_ids: int = province_count + (defs.map["foreign"] as Array).size() + 1
	var rows := int(ceil(total_ids / 256.0))
	_color_image = Image.create(256, rows, false, Image.FORMAT_RGBA8)
	_color_tex = ImageTexture.create_from_image(_color_image)
	_material.set_shader_parameter("color_tex", _color_tex)
	_occ_image = Image.create(256, rows, false, Image.FORMAT_RGBA8)
	_occ_tex = ImageTexture.create_from_image(_occ_image)
	_material.set_shader_parameter("occ_tex", _occ_tex)
	_side_image = Image.create(256, rows, false, Image.FORMAT_RGBA8)
	_side_tex = ImageTexture.create_from_image(_side_image)
	_material.set_shader_parameter("side_tex", _side_tex)
	var i := 1
	for id in defs.country_ids():
		_owner_index[id] = i
		i += 1
	refresh()

	EventBus.month_processed.connect(func(_d): refresh())
	EventBus.day_passed.connect(func(_d): _refresh_control())
	EventBus.state_changed.connect(refresh)
	EventBus.map_mode_changed.connect(set_mode)


func map_size() -> Vector2:
	return Vector2(_id_image.get_size())


func set_mode(m: String) -> void:
	mode = m
	refresh()


## Färbt alle Provinzen neu ein.
func refresh() -> void:
	var defs: Definitions = Game.defs
	var state: GameState = Game.state
	if state == null:
		return
	var country_colors := {}
	for id in state.country_ids:
		country_colors[id] = MapModes.country_color(mode, state.country(id))
	for p in defs.map["provinces"]:
		var pid := int(p["id"])
		var owner: String = state.province_owner[pid]
		var ctrl: String = state.province_controller[pid] if state.province_controller.size() > pid else owner
		# In politischen Ansichten zählt, wer die Provinz kontrolliert; besetzte Provinzen bekommen Streifen
		var shown := ctrl if MapModes.shows_control(mode) else owner
		var col: Color = country_colors[shown]
		if MapModes.shows_control(mode):
			col = col * MapModes.province_shade(pid)
		col.a = _owner_index[shown] / 255.0
		_set_color(pid, col)
		var occ := Color(0, 0, 0, 0)
		if ctrl != owner and MapModes.shows_control(mode):
			occ = country_colors[owner]
			occ.a = 1.0
		_occ_image.set_pixel(pid % 256, pid / 256, occ)
		# Front aus Sicht des Spielers: eigene Seite gegen Kriegsgegner
		var side := 0.0
		var me := state.player_country
		if me != "":
			if ctrl == me:
				side = 0.5
			elif state.at_war(me, ctrl):
				side = 1.0
		_side_image.set_pixel(pid % 256, pid / 256, Color(side, 0, 0, 1))
	_occ_tex.update(_occ_image)
	_side_tex.update(_side_image)
	_control_hash = hash(state.province_controller)
	var k := 0
	for f in defs.map["foreign"]:
		var col := MapModes.FOREIGN
		col.a = (100 + k) / 255.0
		_set_color(int(f["id"]), col)
		k += 1
	_color_tex.update(_color_image)
	var p := state.player()
	_material.set_shader_parameter("selected_owner", _owner_index.get(state.player_country, -1) if p else -1)
	_labels.queue_redraw()


var _control_hash := 0


## Täglich: nur neu färben, wenn sich die Front verschoben hat.
func _refresh_control() -> void:
	if Game.state and hash(Game.state.province_controller) != _control_hash:
		refresh()


func _set_color(id: int, col: Color) -> void:
	_color_image.set_pixel(id % 256, id / 256, col)


func select_province(id: int) -> void:
	selected_province = id
	_material.set_shader_parameter("selected_id", id)


## Provinznummer an einer Weltposition (0 = Meer, über province_count = fremdes Land).
func province_at(world_pos: Vector2) -> int:
	var local := _sprite.to_local(world_pos)
	var x := int(local.x)
	var y := int(local.y)
	if x < 0 or y < 0 or x >= _id_image.get_width() or y >= _id_image.get_height():
		return 0
	var c := _id_image.get_pixel(x, y)
	return int(round(c.r * 255.0)) + 256 * int(round(c.g * 255.0))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			var id := province_at(get_global_mouse_position())
			if id > province_count:
				id = 0
			select_province(id if id > 0 else -1)
			province_clicked.emit(id)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion:
		var id := province_at(get_global_mouse_position())
		if id > province_count:
			id = 0
		if id != _hovered:
			_hovered = id
			_material.set_shader_parameter("hovered_id", id)
			province_hovered.emit(id)


func set_zoom_level(z: float) -> void:
	_labels.zoom_level = z
	_labels.queue_redraw()
