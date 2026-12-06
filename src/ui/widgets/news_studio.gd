class_name NewsStudio
extends Control
## Gezeichnetes Fernsehstudio mit Nachrichtensprecherin (eigene Grafik: gemaltes Porträt aus
## tools/art/news_anchor.py, Studio aus Formen).
## talking = true bewegt den Mund; die Augen blinzeln ab und zu. Unten Bauchbinde und Laufband.

var headline: String = ""
var ticker: String = ""
var country_color: Color = Color("3b82f6")
var talking := false

var _t := 0.0
var _blink := 0.0
var _next_blink := 2.5
var _ticker_x := 0.0

const DESK := Color("0f1b2d")
const DESK_TOP := Color("27466e")
const CHANNEL := "MANDAT 24"


func _ready() -> void:
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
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
	_anchor(Vector2(w * 0.33, h * 0.10), h * 0.75)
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


## Gemaltes Porträt (tools/art/news_anchor.py): Grundbild, zwei Mundstellungen, Augen zu.
const ANCHOR_FRAMES := ["anchor_base", "anchor_mouth1", "anchor_mouth2", "anchor_blink"]
static var _frames: Array = []


static func _load_frames() -> void:
	if not _frames.is_empty():
		return
	for n in ANCHOR_FRAMES:
		var tex: Texture2D = load("res://assets/images/news/%s.png" % n)
		var img := tex.get_image()
		if img.is_compressed():
			img.decompress()
		img.generate_mipmaps()   # sauber verkleinert, auch auf kleinen Fenstern
		_frames.append(ImageTexture.create_from_image(img))


func _anchor(top: Vector2, height: float) -> void:
	_load_frames()
	var frame := 0
	if talking:
		var open := absf(sin(_t * 11.0) * sin(_t * 4.3 + 1.0))
		frame = 2 if open > 0.55 else (1 if open > 0.18 else 0)
	elif _blink > 0.0:
		frame = 3
	if _blink > 0.0 and frame == 0:
		frame = 3
	var tex: Texture2D = _frames[frame]
	# Bildmaßstab: Haaransatz (y 110 im Bild) bei top, Figur so hoch wie height
	var scale := height / 600.0
	var sz := Vector2(tex.get_width(), tex.get_height()) * scale
	# leichte Bewegung beim Sprechen
	var sway := sin(_t * 0.9) * 1.2 if talking else 0.0
	var pos := Vector2(top.x - sz.x / 2.0 + sway, top.y - 110.0 * scale)
	draw_texture_rect(tex, Rect2(pos, sz), false)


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
