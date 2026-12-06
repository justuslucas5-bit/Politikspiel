class_name Notifications
extends VBoxContainer
## Meldungen unten rechts. Neue oben, höchstens sechs, ältere verblassen nach einiger Zeit.

const MAX_ITEMS := 6
const LIFETIME := 14.0


func _init() -> void:
	alignment = BoxContainer.ALIGNMENT_END
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(360, 0)
	add_theme_constant_override("separation", 6)


func _ready() -> void:
	EventBus.notification.connect(push)


func push(_country_id: String, text: String, level: int) -> void:
	var color: Color = [GameTheme.MUTED, GameTheme.WARN, GameTheme.BAD][clampi(level, 0, 2)]
	var panel := PanelContainer.new()
	var sb := GameTheme.panel_box(Color("161b23ee"), color.darkened(0.2), 4, 10)
	sb.border_width_left = 4
	panel.add_theme_stylebox_override("panel", sb)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	panel.add_child(col)
	if Game.state:
		col.add_child(GameTheme.label(Game.state.date.format_long(), 11, GameTheme.MUTED))
	var l := GameTheme.label(text, 14)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(330, 0)
	col.add_child(l)
	panel.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed: panel.queue_free())
	panel.tooltip_text = "Klicken zum Entfernen"
	add_child(panel)
	move_child(panel, 0)
	while get_child_count() > MAX_ITEMS:
		var last := get_child(get_child_count() - 1)
		remove_child(last)
		last.queue_free()
	var tween := panel.create_tween()
	tween.tween_interval(LIFETIME)
	tween.tween_property(panel, "modulate:a", 0.0, 2.0)
	tween.tween_callback(panel.queue_free)
