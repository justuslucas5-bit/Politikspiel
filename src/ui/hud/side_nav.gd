class_name SideNav
extends PanelContainer
## Schmale Navigationsleiste links mit Symbolen. Zeigt an, welches Panel offen ist.

signal selected(key: String)

var _items := {}   ## key -> [Button, UiIcon, ColorRect]


func _init(entries: Array) -> void:
	add_theme_stylebox_override("panel", GameTheme.panel_box(GameTheme.PANEL, GameTheme.BORDER, 14, 6))
	mouse_filter = Control.MOUSE_FILTER_STOP
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	add_child(col)
	for e in entries:
		var key: String = e[0]
		var b := Button.new()
		b.theme_type_variation = "FlatButton"
		b.custom_minimum_size = Vector2(78, 66)
		b.tooltip_text = "%s (%s)" % [e[1], e[3]]
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.pressed.connect(func(): selected.emit(key))
		col.add_child(b)
		var inner := VBoxContainer.new()
		inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		inner.alignment = BoxContainer.ALIGNMENT_CENTER
		inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_theme_constant_override("separation", 4)
		b.add_child(inner)
		var icon := UiIcon.new(e[2], 22)
		icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		inner.add_child(icon)
		var l := GameTheme.label(e[1], 11, GameTheme.MUTED, "Medium")
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(l)
		var bar := ColorRect.new()
		bar.color = GameTheme.ACCENT
		bar.custom_minimum_size = Vector2(3, 0)
		bar.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
		bar.offset_right = 3
		bar.offset_top = 14
		bar.offset_bottom = -14
		bar.visible = false
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(bar)
		_items[key] = [b, icon, l, bar]


func set_active(key: String) -> void:
	for k in _items:
		var on: bool = k == key
		var it: Array = _items[k]
		it[1].color = GameTheme.ACCENT if on else GameTheme.MUTED
		it[2].add_theme_color_override("font_color", GameTheme.TEXT if on else GameTheme.MUTED)
		it[3].visible = on
