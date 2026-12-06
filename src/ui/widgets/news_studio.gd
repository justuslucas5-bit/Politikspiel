class_name NewsStudio
extends Control
## Gezeichnetes Fernsehstudio mit Nachrichtensprecherin (eigene Grafik, nur Formen, keine Bilddateien).
## talking = true bewegt den Mund; die Augen blinzeln ab und zu. Unten Bauchbinde und Laufband.

var headline: String = ""
var ticker: String = ""
var country_color: Color = Color("3b82f6")
var talking := false

var _t := 0.0
var _blink := 0.0
var _next_blink := 2.5
var _ticker_x := 0.0

const SKIN := Color("e9b99a")
const SKIN_SHADE := Color("d39f80")
const HAIR := Color("3a2418")
const HAIR_LIGHT := Color("54362a")
const BLAZER := Color("1e3a5f")
const BLAZER_DARK := Color("162c48")
const BLOUSE := Color("f1f5f9")
const LIPS := Color("b4505a")
const DESK := Color("0f1b2d")
const DESK_TOP := Color("27466e")
const CHANNEL := "MANDAT 24"


func _ready() -> void:
	clip_contents = true
	custom_minimum_size = Vector2(760, 428)


func _process(delta: float) -> void:
	_t += delta
	_next_blink -= delta
	if _next_blink <= 0.0:
		_blink = 0.14
		_next_blink = randf_range(2.0, 5.0)
	_blink = maxf(0.0, _blink - delta)
	_ticker_x -= delta * 70.0
	queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	_background(w, h)
	_screen_wall(w, h)
	_anchor(Vector2(w * 0.33, h * 0.18), h * 0.62)
	_desk(w, h)
	_lower_third(w, h)
	_ticker(w, h)


func _background(w: float, h: float) -> void:
	# Studiohintergrund: dunkles Blau mit weichem Licht von oben
	var steps := 24
	for i in steps:
		var a := float(i) / steps
		var col := Color("0b1a33").lerp(Color("123a6b"), 1.0 - absf(a - 0.35) * 1.4)
		draw_rect(Rect2(0, h * a, w, h / steps + 1.0), col)
	# Lichtstreifen und Raster
	for i in 9:
		var x := w * (0.05 + i * 0.115)
		draw_rect(Rect2(x, 0, 2, h * 0.7), Color(1, 1, 1, 0.04))
	for i in 5:
		draw_rect(Rect2(0, h * (0.08 + i * 0.13), w, 1), Color(1, 1, 1, 0.03))
	# stilisierte Weltkugel hinter der Sprecherin
	var c := Vector2(w * 0.33, h * 0.42)
	draw_arc(c, h * 0.34, 0, TAU, 64, Color(0.4, 0.7, 1.0, 0.10), 2.0, true)
	draw_arc(c, h * 0.26, 0, TAU, 64, Color(0.4, 0.7, 1.0, 0.07), 2.0, true)
	for i in 5:
		var rx := h * 0.34 * (0.2 + 0.2 * i)
		var pts := PackedVector2Array()
		for k in 33:
			var a := -PI / 2.0 + PI * k / 32.0
			pts.append(c + Vector2(cos(a) * rx, sin(a) * h * 0.34))
		draw_polyline(pts, Color(0.4, 0.7, 1.0, 0.06), 1.5, true)


func _screen_wall(w: float, h: float) -> void:
	# Bildschirm rechts mit Landesfarbe und Schlagzeilen-Grafik
	var r := Rect2(w * 0.6, h * 0.1, w * 0.34, h * 0.44)
	draw_rect(r.grow(4), Color("0a1222"))
	var steps := 16
	for i in steps:
		var a := float(i) / steps
		draw_rect(Rect2(r.position.x, r.position.y + r.size.y * a, r.size.x, r.size.y / steps + 1), country_color.darkened(0.35 + 0.35 * a))
	# Diagramm-Linie als Symbol
	var pts := PackedVector2Array()
	for k in 9:
		var x := r.position.x + r.size.x * (0.1 + 0.8 * k / 8.0)
		var y := r.position.y + r.size.y * (0.75 - 0.08 * k + 0.07 * sin(k * 1.7 + _t * 0.6))
		pts.append(Vector2(x, y))
	draw_polyline(pts, Color(1, 1, 1, 0.85), 3.0, true)
	for p in pts:
		draw_circle(p, 3.5, Color.WHITE)
	var font := GameTheme.font("Bold")
	draw_string(font, r.position + Vector2(14, 30), CHANNEL, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 1, 1, 0.9))
	draw_rect(Rect2(r.position + Vector2(14, 38), Vector2(60, 3)), Color("ef4444"))


func _anchor(top: Vector2, height: float) -> void:
	var u := height / 100.0   # Einheit: 1 % der Figurenhöhe
	var cx := top.x
	var head_c := top + Vector2(0, 22 * u)
	# Haare hinten (Bob bis zur Schulter)
	_ellipse(head_c + Vector2(0, 8 * u), Vector2(17 * u, 24 * u), HAIR)
	# Schultern und Blazer
	var sh_y := top.y + 52 * u
	var body := PackedVector2Array([
		Vector2(cx - 12 * u, sh_y - 6 * u), Vector2(cx + 12 * u, sh_y - 6 * u),
		Vector2(cx + 34 * u, sh_y + 4 * u), Vector2(cx + 40 * u, top.y + 100 * u),
		Vector2(cx - 40 * u, top.y + 100 * u), Vector2(cx - 34 * u, sh_y + 4 * u)])
	draw_colored_polygon(body, BLAZER)
	# Bluse im Ausschnitt
	draw_colored_polygon(PackedVector2Array([Vector2(cx - 9 * u, sh_y - 5 * u), Vector2(cx + 9 * u, sh_y - 5 * u),
		Vector2(cx, sh_y + 16 * u)]), BLOUSE)
	# Revers
	draw_colored_polygon(PackedVector2Array([Vector2(cx - 12 * u, sh_y - 6 * u), Vector2(cx - 3 * u, sh_y + 18 * u),
		Vector2(cx - 15 * u, sh_y + 8 * u)]), BLAZER_DARK)
	draw_colored_polygon(PackedVector2Array([Vector2(cx + 12 * u, sh_y - 6 * u), Vector2(cx + 3 * u, sh_y + 18 * u),
		Vector2(cx + 15 * u, sh_y + 8 * u)]), BLAZER_DARK)
	# Anstecker in Landesfarbe
	draw_circle(Vector2(cx - 22 * u, sh_y + 10 * u), 1.6 * u, country_color)
	# Hals
	draw_rect(Rect2(cx - 5 * u, head_c.y + 14 * u, 10 * u, 12 * u), SKIN_SHADE)
	# Kopf
	_ellipse(head_c, Vector2(12.5 * u, 16 * u), SKIN)
	# Ohrringe
	draw_circle(head_c + Vector2(-12.5 * u, 4 * u), 1.4 * u, Color("e3b341"))
	draw_circle(head_c + Vector2(12.5 * u, 4 * u), 1.4 * u, Color("e3b341"))
	# Pony und Scheitel
	var fringe := PackedVector2Array()
	for k in 21:
		var a := PI + PI * k / 20.0
		fringe.append(head_c + Vector2(cos(a) * 13.5 * u, sin(a) * 17 * u - 1 * u))
	fringe.append(head_c + Vector2(13 * u, -2 * u))
	fringe.append(head_c + Vector2(4 * u, -9 * u))
	fringe.append(head_c + Vector2(-6 * u, -6 * u))
	fringe.append(head_c + Vector2(-13 * u, 2 * u))
	draw_colored_polygon(fringe, HAIR)
	draw_line(head_c + Vector2(-2 * u, -16 * u), head_c + Vector2(6 * u, -9 * u), HAIR_LIGHT, 1.2 * u)
	# Augenbrauen
	draw_line(head_c + Vector2(-8 * u, -3.5 * u), head_c + Vector2(-3 * u, -4.2 * u), HAIR, 1.1 * u)
	draw_line(head_c + Vector2(3 * u, -4.2 * u), head_c + Vector2(8 * u, -3.5 * u), HAIR, 1.1 * u)
	# Augen (blinzeln)
	var eye_h := 0.25 * u if _blink > 0.0 else 1.7 * u
	_ellipse(head_c + Vector2(-5.5 * u, 0.5 * u), Vector2(2.4 * u, eye_h), Color.WHITE)
	_ellipse(head_c + Vector2(5.5 * u, 0.5 * u), Vector2(2.4 * u, eye_h), Color.WHITE)
	if _blink <= 0.0:
		draw_circle(head_c + Vector2(-5.3 * u, 0.6 * u), 1.2 * u, Color("3b2a20"))
		draw_circle(head_c + Vector2(5.7 * u, 0.6 * u), 1.2 * u, Color("3b2a20"))
	# Nase
	draw_line(head_c + Vector2(0, 2 * u), head_c + Vector2(-1 * u, 6.5 * u), SKIN_SHADE, 0.8 * u)
	# Mund: bewegt sich beim Sprechen
	var open := 0.4 * u
	if talking:
		open = (0.6 + 1.6 * absf(sin(_t * 11.0) * sin(_t * 4.3 + 1.0))) * u
	_ellipse(head_c + Vector2(0, 10 * u), Vector2(3.6 * u, open), LIPS.darkened(0.35))
	draw_line(head_c + Vector2(-3.6 * u, 10 * u - open), head_c + Vector2(3.6 * u, 10 * u - open), LIPS, 0.9 * u)
	draw_line(head_c + Vector2(-3.2 * u, 10 * u + open), head_c + Vector2(3.2 * u, 10 * u + open), LIPS, 0.9 * u)
	# Wangen
	draw_circle(head_c + Vector2(-8 * u, 6 * u), 2.2 * u, Color(0.95, 0.55, 0.55, 0.18))
	draw_circle(head_c + Vector2(8 * u, 6 * u), 2.2 * u, Color(0.95, 0.55, 0.55, 0.18))
	# Hände mit Papier auf dem Pult
	var desk_y := size.y * 0.78
	draw_rect(Rect2(cx - 20 * u, desk_y - 4 * u, 26 * u, 5 * u), Color("f8fafc"))
	_ellipse(Vector2(cx - 22 * u, desk_y - 2 * u), Vector2(4 * u, 2.5 * u), SKIN)
	_ellipse(Vector2(cx + 8 * u, desk_y - 2 * u), Vector2(4 * u, 2.5 * u), SKIN)


func _desk(w: float, h: float) -> void:
	var y := h * 0.78
	draw_colored_polygon(PackedVector2Array([Vector2(w * 0.04, y), Vector2(w * 0.62, y), Vector2(w * 0.66, h), Vector2(0, h)]), DESK)
	draw_rect(Rect2(w * 0.04, y - 3, w * 0.58, 5), DESK_TOP)
	var font := GameTheme.font("Bold")
	draw_string(font, Vector2(w * 0.24, y + 34), CHANNEL, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 1, 1, 0.55))


func _lower_third(w: float, h: float) -> void:
	if headline == "":
		return
	var y := h * 0.70
	var font := GameTheme.font("Bold")
	var fs := 21
	var tw := minf(w * 0.92, font.get_string_size(headline, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 40.0)
	draw_rect(Rect2(w * 0.04, y, 96, 30), Color("ef4444"))
	draw_string(font, Vector2(w * 0.04 + 12, y + 21), "LIVE", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)
	draw_rect(Rect2(w * 0.04 + 96, y, tw, 30), Color(0.96, 0.97, 0.99, 0.96))
	draw_string(font, Vector2(w * 0.04 + 112, y + 22), headline, HORIZONTAL_ALIGNMENT_LEFT, tw - 24, fs, Color("0f172a"))


func _ticker(w: float, h: float) -> void:
	var y := h - 30
	draw_rect(Rect2(0, y, w, 30), Color("0f172a"))
	draw_rect(Rect2(0, y, 120, 30), Color("1d4ed8"))
	var font := GameTheme.font("Medium")
	draw_string(font, Vector2(12, y + 20), CHANNEL, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)
	if ticker == "":
		return
	var tw := font.get_string_size(ticker, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 80.0
	if _ticker_x < -tw:
		_ticker_x = 0.0
	var x := 130.0 + _ticker_x
	while x < w:
		draw_string(font, Vector2(x, y + 20), ticker, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("cbd5e1"))
		x += tw
	draw_rect(Rect2(0, y, 120, 30), Color("1d4ed8"))
	draw_string(font, Vector2(12, y + 20), CHANNEL, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)


func _ellipse(c: Vector2, r: Vector2, col: Color) -> void:
	var pts := PackedVector2Array()
	for k in 28:
		var a := TAU * k / 28.0
		pts.append(c + Vector2(cos(a) * r.x, sin(a) * r.y))
	draw_colored_polygon(pts, col)
