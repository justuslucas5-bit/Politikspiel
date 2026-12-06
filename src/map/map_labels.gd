class_name MapLabels
extends Node2D
## Beschriftet die Karte: Ländernamen beim Herauszoomen, Provinznamen beim Hineinzoomen.
## Schrift wird in Bildschirmgröße gezeichnet und dann passend skaliert, damit sie scharf bleibt.

const COUNTRY_SIZE := 17
const PROVINCE_SIZE := 13
const PROVINCE_MIN_ZOOM := 1.6
## Provinzen nur beschriften, wenn sie auf dem Bildschirm groß genug sind
const MIN_SCREEN_AREA := 6000.0

var zoom_level: float = 1.0


func _draw() -> void:
	var state: GameState = Game.state
	if state == null:
		return
	var font := ThemeDB.fallback_font
	var defs: Definitions = Game.defs
	var km_per_px: float = defs.map.get("km_per_pixel", 1.4)
	if zoom_level >= PROVINCE_MIN_ZOOM:
		for p in defs.map["provinces"]:
			var screen_area := float(p["area_km2"]) / (km_per_px * km_per_px) * zoom_level * zoom_level
			if screen_area < MIN_SCREEN_AREA:
				continue
			var pos := Vector2(p["label"][0], p["label"][1])
			_text(font, String(p["name"]), pos, PROVINCE_SIZE, Color(1, 1, 1, 0.85))
	else:
		for id in state.country_ids:
			var info: Dictionary = defs.map["countries"][id]
			var pos := Vector2(info["label"][0], info["label"][1])
			_text(font, state.country(id).name.to_upper(), pos, COUNTRY_SIZE, Color(1, 1, 1, 0.92))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _text(font: Font, text: String, center: Vector2, size: int, col: Color) -> void:
	var inv := 1.0 / zoom_level
	draw_set_transform(center, 0.0, Vector2(inv, inv))
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var pos := Vector2(-w / 2.0, size * 0.35)
	draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, Color(0, 0, 0, 0.75))
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
