class_name Hemicycle
extends Control
## Sitzverteilung als Halbkreis. Parteien von links nach rechts nach ihrer Wirtschaftsposition.
## Regierungsparteien sind voll gefüllt, die Opposition etwas blasser.

var _seats: Array = []   ## [Farbe, in_regierung] je Sitz, in Reihenfolge links -> rechts
var _total: int = 0
var _gov_seats: int = 0


func _init() -> void:
	custom_minimum_size = Vector2(380, 210)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_parliament(c: CountryState) -> void:
	var p := c.politics
	var parties: Dictionary = p["parties"]
	var order: Array = parties.keys()
	order.sort_custom(func(a, b):
		return float(parties[a]["econ"]) + 0.3 * float(parties[a]["social"]) < float(parties[b]["econ"]) + 0.3 * float(parties[b]["social"]))
	_seats.clear()
	_gov_seats = 0
	for pid in order:
		var gov: bool = pid in p["government"]
		for i in int(parties[pid]["seats"]):
			_seats.append([Color.html(String(parties[pid]["color"])), gov])
		if gov:
			_gov_seats += int(parties[pid]["seats"])
	_total = _seats.size()
	queue_redraw()


func _draw() -> void:
	if _total == 0:
		return
	var outer := minf(size.x / 2.0 - 6.0, size.y - 34.0)
	var inner := outer * 0.36
	var centre := Vector2(size.x / 2.0, outer + 6.0)
	# So viele Reihen, dass die Sitze in jeder Reihe etwa so weit auseinander liegen wie die Reihen
	var rows := 3
	while rows < 30:
		var gap := (outer - inner) / rows
		var cap := 0.0
		for i in rows:
			cap += PI * (inner + (outer - inner) * float(i) / maxf(1.0, rows - 1)) / gap
		if cap >= _total:
			break
		rows += 1
	var radii := []
	var rsum := 0.0
	for i in rows:
		var r := inner + (outer - inner) * (float(i) / maxf(1.0, rows - 1))
		radii.append(r)
		rsum += r
	var counts := []
	var used := 0
	for i in rows:
		var n := int(round(_total * radii[i] / rsum))
		counts.append(n)
		used += n
	counts[rows - 1] += _total - used
	var spots := []
	for i in rows:
		var n: int = counts[i]
		for j in n:
			var t := float(j) / maxf(1.0, n - 1)
			var ang := PI - PI * t
			spots.append([ang, centre + Vector2(cos(ang), -sin(ang)) * radii[i]])
	spots.sort_custom(func(a, b): return a[0] > b[0])
	var dot := clampf((outer - inner) / rows * 0.42, 1.5, 8.0)
	for k in mini(spots.size(), _seats.size()):
		var col: Color = _seats[k][0]
		if not _seats[k][1]:
			col = col.darkened(0.35)
		draw_circle(spots[k][1], dot, col, true, -1.0, true)
	# Mehrheitslinie
	draw_line(centre + Vector2(0, -inner * 0.6), centre + Vector2(0, -outer - 4), Color(1, 1, 1, 0.25), 1.0)
	var font := GameTheme.font("Bold")
	var txt := "%d" % _total
	var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	draw_string(font, centre + Vector2(-w / 2.0, -6), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, GameTheme.TEXT)
	var sub := "Sitze · Mehrheit ab %d" % (_total / 2 + 1)
	var f2 := GameTheme.font("Regular")
	var w2 := f2.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	draw_string(f2, centre + Vector2(-w2 / 2.0, 12), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, GameTheme.MUTED)
