class_name LineChart
extends Control
## Einfaches Verlaufsdiagramm für Monatswerte (z. B. Inflation der letzten Jahre).

var values: Array = []
var title: String = ""
var unit: String = "%"
var line_color: Color = GameTheme.ACCENT
var end_month_index: int = 0   ## Monat des letzten Werts (für Jahresbeschriftung)
var max_points: int = 120


func _init() -> void:
	custom_minimum_size = Vector2(300, 150)


func set_data(p_values: Array, p_title: String, p_unit: String, p_end_month: int) -> void:
	values = p_values.slice(maxi(0, p_values.size() - max_points))
	title = p_title
	unit = p_unit
	end_month_index = p_end_month
	queue_redraw()


func _draw() -> void:
	var font := get_theme_default_font()
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(r, Color("0f141a"))
	draw_rect(r, GameTheme.BORDER, false, 1.0)
	draw_string(font, Vector2(8, 16), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, GameTheme.MUTED)
	if values.size() < 2:
		return
	var lo: float = values.min()
	var hi: float = values.max()
	var pad := maxf((hi - lo) * 0.15, 0.5)
	lo -= pad
	hi += pad
	var plot := Rect2(44, 24, size.x - 54, size.y - 44)
	var to_y := func(v: float) -> float: return plot.end.y - (v - lo) / (hi - lo) * plot.size.y
	# Gitter und Achsen
	for i in 3:
		var v := lo + (hi - lo) * i / 2.0
		var y: float = to_y.call(v)
		draw_line(Vector2(plot.position.x, y), Vector2(plot.end.x, y), Color(1, 1, 1, 0.06))
		draw_string(font, Vector2(4, y + 4), Fmt.number(v, 1), HORIZONTAL_ALIGNMENT_LEFT, 38, 11, GameTheme.MUTED)
	if lo < 0.0 and hi > 0.0:
		var y0: float = to_y.call(0.0)
		draw_line(Vector2(plot.position.x, y0), Vector2(plot.end.x, y0), Color(1, 1, 1, 0.25))
	# Jahresmarken
	var n := values.size()
	var step_x := plot.size.x / float(n - 1)
	for i in n:
		var m := end_month_index - (n - 1 - i)
		if m % 12 == 0:
			var x := plot.position.x + i * step_x
			draw_line(Vector2(x, plot.position.y), Vector2(x, plot.end.y), Color(1, 1, 1, 0.05))
			draw_string(font, Vector2(x - 14, size.y - 6), str(m / 12), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, GameTheme.MUTED)
	# Linie
	var pts := PackedVector2Array()
	for i in n:
		pts.append(Vector2(plot.position.x + i * step_x, to_y.call(float(values[i]))))
	draw_polyline(pts, line_color, 2.0, true)
	var last: float = values[-1]
	draw_string(font, Vector2(plot.end.x - 70, 16), Fmt.number(last, 1) + " " + unit, HORIZONTAL_ALIGNMENT_RIGHT, 70, 13, GameTheme.TEXT)
