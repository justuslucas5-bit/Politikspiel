class_name MinisterPortrait
extends Control
## Porträt einer Ministerin oder eines Ministers im Büro (eigene Grafik: gemalte Figuren aus
## tools/art/ministers.py, Büro aus Formen). talking = true bewegt den Mund, die Augen blinzeln.

var talking := false
var _id := "m1"
var _flag := Color("3b82f6")
var _tone := "warn"
var _t := 0.0
var _blink := 0.0
var _next_blink := 2.5

const FRAMES := ["base", "mouth1", "mouth2", "blink"]
static var _cache: Dictionary = {}


func _ready() -> void:
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	custom_minimum_size = Vector2(400, 520)


func setup(portrait_id: String, flag: Color, tone: String) -> void:
	_id = portrait_id
	_flag = flag
	_tone = tone
	queue_redraw()


static func frames(id: String) -> Array:
	if _cache.has(id):
		return _cache[id]
	var out := []
	for f in FRAMES:
		var path := "res://assets/images/ministers/%s_%s.png" % [id, f]
		if not ResourceLoader.exists(path):
			path = "res://assets/images/ministers/m1_%s.png" % f
		var tex: Texture2D = load(path)
		var img := tex.get_image()
		if img.is_compressed():
			img.decompress()
		img.generate_mipmaps()
		out.append(ImageTexture.create_from_image(img))
	_cache[id] = out
	return out


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_t += delta
	_next_blink -= delta
	if _next_blink <= 0.0:
		_blink = 0.14
		_next_blink = randf_range(2.0, 5.0)
	_blink = maxf(0.0, _blink - delta)
	queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	# Wand: warmes, dunkles Holz mit Paneelen
	var steps := 20
	for i in steps:
		var a := float(i) / steps
		draw_rect(Rect2(0, h * a, w, h / steps + 1.0), Color("2a1f18").lerp(Color("4a3626"), 1.0 - absf(a - 0.3) * 1.3))
	for i in 4:
		var x := w * (0.04 + i * 0.25)
		draw_rect(Rect2(x, h * 0.06, w * 0.2, h * 0.5), Color(0, 0, 0, 0.12))
		draw_rect(Rect2(x + 3, h * 0.06 + 3, w * 0.2 - 6, 2), Color(1, 1, 1, 0.05))
	# Fenster mit Tageslicht rechts oben
	var win := Rect2(w * 0.62, h * 0.05, w * 0.32, h * 0.34)
	draw_rect(win.grow(5), Color("1a120c"))
	draw_rect(win, Color("9cc4e4"))
	draw_rect(Rect2(win.position.x, win.position.y + win.size.y * 0.55, win.size.x, win.size.y * 0.45), Color("7fa6c4"))
	draw_rect(Rect2(win.position.x + win.size.x / 2 - 2, win.position.y, 4, win.size.y), Color("1a120c"))
	draw_rect(Rect2(win.position.x, win.position.y + win.size.y / 2 - 2, win.size.x, 4), Color("1a120c"))
	# Flagge links: Landesfarbe am Mast
	var mast := Vector2(w * 0.12, h * 0.04)
	draw_rect(Rect2(mast.x - 3, mast.y, 6, h * 0.8), Color("b89a5a"))
	var fl := PackedVector2Array()
	var fl2 := PackedVector2Array()
	for k in 13:
		var y := mast.y + 10 + k * h * 0.045
		var wave := sin(_t * 1.4 + k * 0.6) * 4.0
		fl.append(Vector2(mast.x + 3, y))
		fl2.append(Vector2(mast.x + 3 + w * 0.12 + wave, y))
	var poly := PackedVector2Array(fl)
	for k in range(fl2.size() - 1, -1, -1):
		poly.append(fl2[k])
	draw_colored_polygon(poly, _flag.darkened(0.15))
	# weiches Licht hinter der Person
	var glow := Vector2(w * 0.5, h * 0.42)
	for r in range(8, 0, -1):
		draw_circle(glow, h * 0.06 * r, Color(1.0, 0.9, 0.7, 0.018))
	# Person
	var fr := frames(_id)
	var frame := 0
	if talking:
		var open := absf(sin(_t * 11.0) * sin(_t * 4.3 + 1.0))
		frame = 2 if open > 0.55 else (1 if open > 0.18 else 0)
	if _blink > 0.0 and frame == 0:
		frame = 3
	var tex: Texture2D = fr[frame]
	var scale := h * 0.95 / 600.0
	var sz := Vector2(tex.get_width(), tex.get_height()) * scale
	var sway := sin(_t * 0.9) * 1.5 if talking else 0.0
	draw_texture_rect(tex, Rect2(Vector2(w / 2.0 - sz.x / 2.0 + sway, h - sz.y + 8.0), sz), false)
	# Farbleiste unten je nach Ton
	var col: Color = {"praise": Color("4ade80"), "warn": Color("fbbf24"), "alarm": Color("f87171")}.get(_tone, Color("fbbf24"))
	draw_rect(Rect2(0, h - 6, w, 6), col)
