class_name MilitaryLayer
extends Node2D
## Zeichnet Truppen, Frontlinien, Angriffspfeile und Marschwege auf die Karte und nimmt
## Befehle entgegen: Linksklick auf ein Truppensymbol wählt aus (Umschalt = hinzufügen),
## Rechtsklick auf eine Provinz schickt die ausgewählten Divisionen dorthin (oder greift an).
## Gezeichnet wird in Bildschirmgröße, damit Symbole beim Zoomen gleich groß bleiben.

signal selection_changed(unit_ids: Array)

const BOX := Vector2(40, 24)

var zoom_level := 1.0
var map_mode := "political"
var selected: Array = []          ## ausgewählte Divisions-IDs (nur eigene)
var _stacks := []                 ## [Rect2 in Weltkoordinaten, Land, Provinz, Divisions-IDs]
var _right_press := Vector2.ZERO
var _right_down := false
var _pulse := 0.0


func _ready() -> void:
	EventBus.day_passed.connect(func(_d): queue_redraw())
	EventBus.state_changed.connect(func(): _clean_selection(); queue_redraw())
	EventBus.map_mode_changed.connect(func(m: String): map_mode = m; queue_redraw())


func _process(delta: float) -> void:
	if not selected.is_empty() or _has_battles():
		_pulse = fmod(_pulse + delta * 2.0, TAU)
		queue_redraw()


func _has_battles() -> bool:
	return Game.state != null and not Game.state.wars.is_empty()


func set_zoom_level(z: float) -> void:
	zoom_level = z
	queue_redraw()


func select_units(ids: Array) -> void:
	selected = ids.duplicate()
	selection_changed.emit(selected)
	queue_redraw()


func _clean_selection() -> void:
	var st := Game.state
	if st == null:
		return
	var keep := []
	for id in selected:
		if st.units.has(id):
			keep.append(id)
	if keep.size() != selected.size():
		select_units(keep)


## Welche Länder zeigen wir? Im Militärmodus alle, sonst nur uns und unsere Kriegsgegner.
func _visible_country(cid: String) -> bool:
	var st := Game.state
	return map_mode == "military" or cid == st.player_country or st.at_war(st.player_country, cid)


func _draw() -> void:
	var st := Game.state
	if st == null or st.units.is_empty():
		return
	var defs: Definitions = Game.defs
	var inv := 1.0 / zoom_level
	# Stapel je Provinz und Land
	var stacks := {}
	for u in st.units.values():
		if not _visible_country(u["country"]):
			continue
		var key := "%d|%s" % [int(u["province"]), u["country"]]
		if not stacks.has(key):
			stacks[key] = []
		stacks[key].append(u)
	# Wege und Angriffe der ausgewählten Divisionen
	for id in selected:
		if not st.units.has(id):
			continue
		var u: Dictionary = st.units[id]
		var pts := PackedVector2Array([defs.province_center[int(u["province"])]])
		for p in u["path"]:
			pts.append(defs.province_center[int(p)])
		if pts.size() > 1:
			_dashed(pts, Color(1, 1, 1, 0.8), 2.0 * inv, 8.0 * inv)
	# Angriffspfeile
	var arrows := {}
	for u in st.units.values():
		if int(u["target"]) != -1 and _visible_country(u["country"]):
			arrows["%d>%d|%s" % [int(u["province"]), int(u["target"]), u["country"]]] = [int(u["province"]), int(u["target"]), u["country"]]
	for k in arrows:
		var a: Array = arrows[k]
		var col: Color = GameTheme.ACCENT if a[2] == st.player_country else GameTheme.BAD
		_arrow(defs.province_center[a[0]], defs.province_center[a[1]], col, inv)
	# Symbole
	_stacks.clear()
	var per_prov := {}
	for key in stacks:
		var p := int(key.split("|")[0])
		per_prov[p] = int(per_prov.get(p, 0)) + 1
	var placed := {}
	for key in stacks:
		var parts: PackedStringArray = key.split("|")
		var p := int(parts[0])
		var cid := parts[1]
		var idx := int(placed.get(p, 0))
		placed[p] = idx + 1
		var n := int(per_prov[p])
		var offset := Vector2((idx - (n - 1) / 2.0) * (BOX.x + 4.0), 22.0)
		var centre: Vector2 = defs.province_center[p] + offset * inv
		_draw_stack(st, centre, cid, p, stacks[key], inv)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_stack(st: GameState, centre: Vector2, cid: String, p: int, units: Array, inv: float) -> void:
	var c := st.country(cid)
	var ids := []
	var strength := 0.0
	var org := 0.0
	var armor := false
	var training := 0
	var combat := false
	for u in units:
		ids.append(u["id"])
		strength += float(u["strength"])
		org += float(u["org"])
		if (u["battalions"] as Dictionary).has("armor"):
			armor = true
		if int(u["training"]) > 0:
			training += 1
		if u["combat"]:
			combat = true
	strength /= units.size()
	org /= units.size()
	var is_sel := false
	for id in ids:
		if selected.has(id):
			is_sel = true
	draw_set_transform(centre, 0.0, Vector2(inv, inv))
	var r := Rect2(-BOX / 2.0, BOX)
	_stacks.append([Rect2(centre - BOX / 2.0 * inv, BOX * inv), cid, p, ids])
	# Schatten, Fläche, Rahmen
	draw_rect(Rect2(r.position + Vector2(2, 3), r.size), Color(0, 0, 0, 0.45))
	draw_rect(r, MapModes.country_color(map_mode, c).lightened(0.1) if map_mode == "military" else c.color.darkened(0.15))
	var border := Color.WHITE if is_sel else (GameTheme.BAD if combat else Color(0, 0, 0, 0.8))
	var bw := 2.5 if is_sel else (2.0 if combat else 1.0)
	if is_sel:
		border = border.lerp(GameTheme.ACCENT, 0.5 + 0.5 * sin(_pulse))
	draw_rect(r, border, false, bw)
	# NATO-ähnliches Zeichen: X = Infanterie, Oval = Panzer
	var sym := Rect2(r.position + Vector2(4, 4), Vector2(18, 12))
	draw_rect(sym, Color(1, 1, 1, 0.9), false, 1.2)
	if armor:
		draw_arc(sym.get_center(), 4.5, 0, TAU, 16, Color(1, 1, 1, 0.95), 1.2)
	else:
		draw_line(sym.position, sym.end, Color(1, 1, 1, 0.95), 1.2)
		draw_line(Vector2(sym.position.x, sym.end.y), Vector2(sym.end.x, sym.position.y), Color(1, 1, 1, 0.95), 1.2)
	var font := GameTheme.font("Bold")
	draw_string(font, Vector2(r.position.x + 25, r.position.y + 15), str(units.size()), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)
	# Balken: Stärke (grün) und Organisation (blau)
	var bar_w := BOX.x - 4.0
	draw_rect(Rect2(r.position.x + 2, r.end.y - 6, bar_w, 2), Color(0, 0, 0, 0.6))
	draw_rect(Rect2(r.position.x + 2, r.end.y - 6, bar_w * strength, 2), GameTheme.GOOD)
	draw_rect(Rect2(r.position.x + 2, r.end.y - 3, bar_w, 2), Color(0, 0, 0, 0.6))
	draw_rect(Rect2(r.position.x + 2, r.end.y - 3, bar_w * org, 2), GameTheme.ACCENT)
	if training == units.size():
		draw_rect(r, Color(0, 0, 0, 0.45))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Frontlinien: kurze Striche auf den Grenzen zwischen verfeindeten Provinzen.
func _arrow(from: Vector2, to: Vector2, col: Color, inv: float) -> void:
	var dir := (to - from).normalized()
	var start := from + dir * 14.0 * inv
	var end := to - dir * 18.0 * inv
	var normal := Vector2(-dir.y, dir.x)
	var ctrl := (start + end) / 2.0 + normal * start.distance_to(end) * 0.15
	var pts := PackedVector2Array()
	for i in 13:
		var t := i / 12.0
		pts.append(start.lerp(ctrl, t).lerp(ctrl.lerp(end, t), t))
	draw_polyline(pts, Color(0, 0, 0, 0.5), 8.0 * inv, true)
	draw_polyline(pts, col, 4.5 * inv, true)
	var tip := pts[pts.size() - 1]
	var back := (pts[pts.size() - 1] - pts[pts.size() - 3]).normalized()
	var n2 := Vector2(-back.y, back.x)
	draw_colored_polygon(PackedVector2Array([tip + back * 10.0 * inv, tip + n2 * 9.0 * inv, tip - n2 * 9.0 * inv]), col)


func _dashed(pts: PackedVector2Array, col: Color, w: float, dash: float) -> void:
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		var len := a.distance_to(b)
		var t := 0.0
		while t < len:
			var e := minf(t + dash, len)
			draw_line(a.lerp(b, t / len), a.lerp(b, e / len), col, w)
			t += dash * 2.0
		draw_circle(b, w * 1.6, col)


# ---------------------------------------------------------------------------
# Eingaben
# ---------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	var st := Game.state
	if st == null or st.player_country == "":
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		var pos := get_global_mouse_position()
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			var hit := _stack_at(pos)
			if not hit.is_empty() and hit[1] == st.player_country:
				var ids: Array = hit[3]
				if mb.shift_pressed:
					var merged := selected.duplicate()
					for id in ids:
						if not merged.has(id):
							merged.append(id)
					select_units(merged)
				else:
					select_units(ids)
				get_viewport().set_input_as_handled()
			elif not selected.is_empty() and not mb.shift_pressed:
				select_units([])
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			if mb.pressed:
				_right_press = mb.position
				_right_down = true
			elif _right_down:
				_right_down = false
				if mb.position.distance_to(_right_press) < 6.0 and not selected.is_empty():
					var map: MapView = get_parent().get_node_or_null("MapView")
					var p := map.province_at(pos) if map else 0
					if p > 0 and p <= Game.defs.province_count():
						Game.issue(MoveCommand.new(st.player_country, selected, p))
						get_viewport().set_input_as_handled()


func _stack_at(pos: Vector2) -> Array:
	for i in range(_stacks.size() - 1, -1, -1):
		if (_stacks[i][0] as Rect2).has_point(pos):
			return _stacks[i]
	return []
