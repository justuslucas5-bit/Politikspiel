class_name GameOverDialog
extends Control
## Spielende: Die Regierung wurde per Misstrauensvotum gestürzt (siehe CabinetTalk). Zeigt Gründe und Bilanz.

signal load_requested

var _title: Label
var _sub: Label
var _why: Label
var _stats: GridContainer


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0, 0, 0.78)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", GameTheme.panel_box(GameTheme.PANEL_SOLID, Color("7f1d1d"), 18, 30))
	center.add_child(box)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	col.custom_minimum_size = Vector2(640, 0)
	box.add_child(col)
	var tag := GameTheme.label("MISSTRAUENSVOTUM", 13, GameTheme.BAD, "Bold")
	col.add_child(tag)
	_title = GameTheme.label("", 34, GameTheme.TEXT, "Bold")
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_title)
	_sub = GameTheme.label("", 16, GameTheme.MUTED)
	_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_sub)
	col.add_child(HSeparator.new())
	_why = GameTheme.label("", 17)
	_why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_why)
	_stats = GridContainer.new()
	_stats.columns = 3
	_stats.add_theme_constant_override("h_separation", 28)
	_stats.add_theme_constant_override("v_separation", 6)
	col.add_child(_stats)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 8)
	col.add_child(row)
	row.add_child(GameTheme.button("Hauptmenü", func(): get_tree().change_scene_to_file("res://src/main/main_menu.tscn")))
	row.add_child(GameTheme.primary("Spielstand laden", func(): load_requested.emit()))
	hide()


func poll() -> void:
	if visible or Game.state == null or not Game.state.world.has("toppled"):
		return
	var t: Dictionary = Game.state.world["toppled"]
	Game.set_paused(true)
	var name := String(t.get("name", ""))
	_title.text = "%s, Sie wurden gestürzt." % (String(t["title"]) + ("" if name == "" else " " + name))
	_sub.text = "Am %s haben %d von %d Abgeordneten Ihnen das Vertrauen entzogen, %d davon aus der eigenen Koalition. Nach %s im Amt ist Ihre Regierungszeit vorbei." % [
		t["date"], int(t["against"]), int(t["total"]), int(t["defectors"]), _months(int(t["months"]))]
	_why.text = "Warum? " + String(t.get("why", "Die Widersprüche Ihrer Politik waren zu groß."))
	for ch in _stats.get_children():
		ch.queue_free()
	_stat("", "Amtsantritt", "Ende", true, true)
	_stat("Staatsschulden", Fmt.pct(float(t["debt0"]), 0), Fmt.pct(float(t["debt"]), 0), float(t["debt"]) <= float(t["debt0"]) + 5.0)
	_stat("Lebensqualität", "%s Punkte" % Fmt.number(float(t["life0"]), 0), "%s Punkte" % Fmt.number(float(t["life"]), 0), float(t["life"]) >= float(t["life0"]) - 3.0)
	_stat("Defizit", "", Fmt.pct(float(t["deficit"])), float(t["deficit"]) < 3.0)
	_stat("Zustimmung", "", Fmt.pct(float(t["appr"]), 0), float(t["appr"]) >= 35.0)
	show()


func _stat(name: String, a: String, b: String, good: bool, head: bool = false) -> void:
	var col := GameTheme.MUTED if head else GameTheme.TEXT
	_stats.add_child(GameTheme.label(name, 15, GameTheme.MUTED))
	_stats.add_child(GameTheme.label(a, 15, col))
	_stats.add_child(GameTheme.label(b, 15, col if head else (GameTheme.GOOD if good else GameTheme.BAD), "Regular" if head else "Bold"))


static func _months(m: int) -> String:
	if m < 12:
		return "%d Monaten" % maxi(1, m)
	var y := m / 12
	var r := m % 12
	return ("einem Jahr" if y == 1 else "%d Jahren" % y) + ("" if r == 0 else " und %d Monaten" % r)
