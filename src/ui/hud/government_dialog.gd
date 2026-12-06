class_name GovernmentDialog
extends Control
## Erscheint, wenn nach einer Wahl die Regierung des Spielerlandes wechselt.
## Der Spieler kann mit der neuen Regierung weiterspielen oder ins Hauptmenü gehen.

var _text: Label


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", GameTheme.panel_box(GameTheme.PANEL_SOLID, GameTheme.BORDER, 16, 24))
	box.custom_minimum_size = Vector2(520, 0)
	center.add_child(box)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	box.add_child(col)
	col.add_child(GameTheme.heading("Wahlergebnis"))
	col.add_child(GameTheme.title("Die Macht wechselt", 28))
	_text = GameTheme.label("", 15)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_text)
	var hint := GameTheme.label("Du kannst das Land mit der neuen Regierung weiterführen. Ihre Parteien haben eigene Ziele, "
		+ "und das Parlament stimmt künftig anders ab.", 13, GameTheme.MUTED)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(hint)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 10)
	col.add_child(row)
	row.add_child(GameTheme.button("Zum Hauptmenü", func(): get_tree().change_scene_to_file("res://src/main/main_menu.tscn")))
	row.add_child(GameTheme.primary("Weiterregieren", hide))


func open(text: String) -> void:
	_text.text = text
	show()
