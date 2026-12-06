class_name UiIcon
extends Control
## Einfache, selbst gezeichnete Symbole (keine Bilddateien nötig).
## Arten: economy, budget, population, politics, map, play, pause, menu, laws, vote

var kind: String = "economy":
	set(v):
		kind = v
		queue_redraw()
var color: Color = GameTheme.MUTED:
	set(v):
		color = v
		queue_redraw()


func _init(p_kind: String = "economy", p_size: float = 22.0) -> void:
	kind = p_kind
	custom_minimum_size = Vector2(p_size, p_size)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var s := minf(size.x, size.y)
	var o := (size - Vector2(s, s)) / 2.0
	var w := maxf(1.6, s / 12.0)
	var p := func(x: float, y: float) -> Vector2: return o + Vector2(x, y) * s
	match kind:
		"economy":
			# steigende Balken mit Trendlinie
			for i in 3:
				var x := 0.18 + i * 0.25
				var h := 0.25 + i * 0.18
				draw_rect(Rect2(p.call(x, 0.88 - h), Vector2(0.16, h) * s), color)
			draw_polyline(PackedVector2Array([p.call(0.12, 0.5), p.call(0.4, 0.32), p.call(0.6, 0.38), p.call(0.9, 0.1)]), color, w, true)
		"budget":
			# Münzstapel
			for i in 3:
				var y := 0.78 - i * 0.2
				draw_rect(Rect2(p.call(0.2, y - 0.07), Vector2(0.6, 0.14) * s), color, false, w)
			draw_circle(p.call(0.72, 0.28), s * 0.16, color)
		"population":
			draw_circle(p.call(0.35, 0.32), s * 0.13, color)
			draw_circle(p.call(0.68, 0.36), s * 0.11, Color(color, 0.7))
			draw_rect(Rect2(p.call(0.17, 0.52), Vector2(0.36, 0.34) * s), color)
			draw_rect(Rect2(p.call(0.54, 0.54), Vector2(0.3, 0.3) * s), Color(color, 0.7))
		"politics":
			# Gebäude mit Säulen
			draw_colored_polygon(PackedVector2Array([p.call(0.1, 0.32), p.call(0.5, 0.1), p.call(0.9, 0.32)]), color)
			for i in 4:
				draw_rect(Rect2(p.call(0.18 + i * 0.19, 0.38), Vector2(0.08, 0.38) * s), color)
			draw_rect(Rect2(p.call(0.1, 0.8), Vector2(0.8, 0.09) * s), color)
		"laws":
			draw_rect(Rect2(p.call(0.2, 0.1), Vector2(0.6, 0.8) * s), color, false, w)
			for i in 3:
				draw_line(p.call(0.32, 0.32 + i * 0.16), p.call(0.68, 0.32 + i * 0.16), color, w)
		"vote":
			draw_rect(Rect2(p.call(0.15, 0.45), Vector2(0.7, 0.45) * s), color, false, w)
			draw_rect(Rect2(p.call(0.35, 0.12), Vector2(0.3, 0.42) * s), color)
		"play":
			draw_colored_polygon(PackedVector2Array([p.call(0.3, 0.2), p.call(0.8, 0.5), p.call(0.3, 0.8)]), color)
		"pause":
			draw_rect(Rect2(p.call(0.27, 0.2), Vector2(0.16, 0.6) * s), color)
			draw_rect(Rect2(p.call(0.57, 0.2), Vector2(0.16, 0.6) * s), color)
		"menu":
			for i in 3:
				draw_line(p.call(0.2, 0.3 + i * 0.2), p.call(0.8, 0.3 + i * 0.2), color, w)
		"map":
			draw_polyline(PackedVector2Array([p.call(0.1, 0.25), p.call(0.37, 0.15), p.call(0.63, 0.25), p.call(0.9, 0.15),
				p.call(0.9, 0.75), p.call(0.63, 0.85), p.call(0.37, 0.75), p.call(0.1, 0.85), p.call(0.1, 0.25)]), color, w, true)
		"military":
			# Schild mit Stern
			draw_colored_polygon(PackedVector2Array([p.call(0.15, 0.12), p.call(0.85, 0.12), p.call(0.85, 0.5),
				p.call(0.5, 0.92), p.call(0.15, 0.5)]), Color(color, 0.35))
			draw_polyline(PackedVector2Array([p.call(0.15, 0.12), p.call(0.85, 0.12), p.call(0.85, 0.5),
				p.call(0.5, 0.92), p.call(0.15, 0.5), p.call(0.15, 0.12)]), color, w, true)
			var star := PackedVector2Array()
			for i in 10:
				var r := 0.22 if i % 2 == 0 else 0.09
				var ang := -PI / 2.0 + i * PI / 5.0
				star.append(p.call(0.5 + cos(ang) * r, 0.45 + sin(ang) * r))
			draw_colored_polygon(star, color)
		"social":
			# Herz in einer offenen Hand
			draw_circle(p.call(0.38, 0.3), s * 0.13, color)
			draw_circle(p.call(0.62, 0.3), s * 0.13, color)
			draw_colored_polygon(PackedVector2Array([p.call(0.26, 0.36), p.call(0.74, 0.36), p.call(0.5, 0.62)]), color)
			draw_polyline(PackedVector2Array([p.call(0.1, 0.62), p.call(0.3, 0.78), p.call(0.7, 0.78), p.call(0.9, 0.62)]), color, w, true)
		"diplomacy":
			# Globus mit Längen- und Breitengraden
			var c0: Vector2 = p.call(0.5, 0.5)
			draw_arc(c0, s * 0.38, 0.0, TAU, 32, color, w, true)
			draw_line(p.call(0.12, 0.5), p.call(0.88, 0.5), color, w * 0.8)
			draw_line(p.call(0.18, 0.32), p.call(0.82, 0.32), Color(color, 0.7), w * 0.7)
			draw_line(p.call(0.18, 0.68), p.call(0.82, 0.68), Color(color, 0.7), w * 0.7)
			var pts := PackedVector2Array()
			for i in 17:
				var a := -PI / 2.0 + PI * i / 16.0
				pts.append(c0 + Vector2(cos(a) * 0.17, sin(a) * 0.38) * s)
			draw_polyline(pts, color, w * 0.8, true)
			draw_line(p.call(0.5, 0.12), p.call(0.5, 0.88), color, w * 0.8)
		"build":
			# Baukran mit Last
			draw_line(p.call(0.3, 0.9), p.call(0.3, 0.12), color, w * 1.2)
			draw_line(p.call(0.12, 0.2), p.call(0.9, 0.2), color, w)
			draw_line(p.call(0.3, 0.12), p.call(0.12, 0.2), color, w * 0.8)
			draw_line(p.call(0.3, 0.12), p.call(0.7, 0.2), color, w * 0.8)
			draw_line(p.call(0.78, 0.2), p.call(0.78, 0.5), color, w * 0.7)
			draw_rect(Rect2(p.call(0.66, 0.5), Vector2(0.24, 0.16) * s), color)
			draw_line(p.call(0.12, 0.9), p.call(0.55, 0.9), color, w * 1.2)
		_:
			draw_circle(size / 2.0, s * 0.3, color)
