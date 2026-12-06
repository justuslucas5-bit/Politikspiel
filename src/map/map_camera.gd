class_name MapCamera
extends Camera2D
## Kamera für die Weltkarte: Mausrad zoomt zur Mausposition, rechte oder mittlere Maustaste
## verschiebt, WASD und Pfeiltasten auch.

signal zoom_changed(zoom_level: float)

const MIN_ZOOM := 0.12   # ganze Welt (8192 Pixel breit) passt auf den Bildschirm
const MAX_ZOOM := 20.0
const KEY_SPEED := 900.0
const ZOOM_STEP := 1.15

var map_size: Vector2 = Vector2(2400, 2142)
var _dragging := false


func _ready() -> void:
	position_smoothing_enabled = false


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		# factor: Stärke des Rad-Schritts (Trackpads schicken kleine Schritte), gedämpft über die Einstellungen
		var f := mb.factor if mb.factor > 0.0 else 1.0
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom_at(pow(ZOOM_STEP, f), get_global_mouse_position())
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom_at(1.0 / pow(ZOOM_STEP, f), get_global_mouse_position())
		elif mb.button_index in [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			_dragging = mb.pressed
	elif event is InputEventMouseMotion and _dragging:
		position -= (event as InputEventMouseMotion).relative / zoom.x
		_clamp()
	elif event is InputEventMagnifyGesture:
		_zoom_at((event as InputEventMagnifyGesture).factor, get_global_mouse_position())
	elif event is InputEventPanGesture:
		position += (event as InputEventPanGesture).delta * 20.0 / zoom.x
		_clamp()


func _process(delta: float) -> void:
	var dir := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		dir.x -= 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		dir.x += 1
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		dir.y -= 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		dir.y += 1
	if dir != Vector2.ZERO and get_viewport().gui_get_focus_owner() == null:
		position += dir.normalized() * KEY_SPEED * delta / zoom.x
		_clamp()


func _zoom_at(factor: float, world_point: Vector2) -> void:
	var old := zoom.x
	var z := clampf(old * factor, MIN_ZOOM, MAX_ZOOM)
	if is_equal_approx(z, old):
		return
	# Punkt unter der Maus bleibt an derselben Stelle
	position = world_point + (position - world_point) * old / z
	zoom = Vector2(z, z)
	_clamp()
	zoom_changed.emit(z)


func focus_on(world_point: Vector2, z: float = -1.0) -> void:
	position = world_point
	if z > 0.0:
		zoom = Vector2(z, z)
		zoom_changed.emit(z)
	_clamp()


func fit_map() -> void:
	var view := get_viewport_rect().size
	var z := minf(view.x / map_size.x, view.y / map_size.y) * 1.1
	focus_on(map_size / 2.0, clampf(z, MIN_ZOOM, MAX_ZOOM))


func _clamp() -> void:
	position = position.clamp(Vector2.ZERO, map_size)
