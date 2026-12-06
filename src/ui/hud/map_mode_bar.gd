class_name MapModeBar
extends PanelContainer
## Knöpfe für die Kartenmodi und eine Legende.

var _buttons := {}
var _legend_lo: Label
var _legend_hi: Label
var _legend_bar: TextureRect
var _legend: HBoxContainer


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var col := VBoxContainer.new()
	add_child(col)
	var row := HBoxContainer.new()
	col.add_child(row)
	for m in MapModes.MODES:
		var b := GameTheme.button(m["name"], _select.bind(m["id"]), "FlatButton")
		b.toggle_mode = true
		b.add_theme_font_size_override("font_size", 13)
		row.add_child(b)
		_buttons[m["id"]] = b
	_legend = HBoxContainer.new()
	col.add_child(_legend)
	_legend_lo = GameTheme.label("", 12, GameTheme.MUTED)
	_legend.add_child(_legend_lo)
	_legend_bar = TextureRect.new()
	var grad := Gradient.new()
	grad.set_color(0, MapModes.LOW)
	grad.add_point(0.5, MapModes.MID)
	grad.set_color(2, MapModes.HIGH)
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.width = 256
	gt.height = 8
	_legend_bar.texture = gt
	_legend_bar.custom_minimum_size = Vector2(300, 10)
	_legend_bar.stretch_mode = TextureRect.STRETCH_SCALE
	_legend_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_legend_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_legend.add_child(_legend_bar)
	_legend_hi = GameTheme.label("", 12, GameTheme.MUTED)
	_legend.add_child(_legend_hi)


func _ready() -> void:
	_select("political")


func _select(id: String) -> void:
	for k in _buttons:
		_buttons[k].set_pressed_no_signal(k == id)
	var m := MapModes.mode_info(id)
	_legend.visible = id != "political"
	if m.has("min"):
		# links der niedrige, rechts der hohe Wert; bei "hoch = schlecht" ist der Farbverlauf gespiegelt
		_legend_lo.text = MapModes.format_value(id, m["min"])
		_legend_hi.text = MapModes.format_value(id, m["max"])
		_legend_bar.flip_h = m.get("invert", false)
		_legend_bar.tooltip_text = m["key"]
	EventBus.map_mode_changed.emit(id)
