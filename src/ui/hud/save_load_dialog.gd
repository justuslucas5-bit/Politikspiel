class_name SaveLoadDialog
extends PanelContainer
## Fenster zum Speichern oder Laden. Wird im Spiel und im Hauptmenü benutzt.

signal finished(loaded: bool)

var save_mode := true
var _title: Label
var _list: ItemList
var _name_edit: LineEdit
var _action: Button
var _saves: Array = []


func _init() -> void:
	custom_minimum_size = Vector2(520, 460)
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	var col := VBoxContainer.new()
	add_child(col)
	_title = GameTheme.label("", 22)
	col.add_child(_title)
	_list = ItemList.new()
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.item_selected.connect(_on_selected)
	_list.item_activated.connect(func(_i): _on_action())
	col.add_child(_list)
	_name_edit = LineEdit.new()
	_name_edit.placeholder_text = "Name des Spielstands"
	_name_edit.text_submitted.connect(func(_t): _on_action())
	col.add_child(_name_edit)
	var row := HBoxContainer.new()
	col.add_child(row)
	_action = GameTheme.button("", _on_action)
	row.add_child(_action)
	row.add_child(GameTheme.button("Löschen", _on_delete))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	row.add_child(GameTheme.button("Abbrechen", func(): hide(); finished.emit(false)))
	hide()


func open(p_save_mode: bool) -> void:
	save_mode = p_save_mode
	_title.text = "Spiel speichern" if save_mode else "Spiel laden"
	_action.text = "Speichern" if save_mode else "Laden"
	_name_edit.visible = save_mode
	if save_mode and Game.state and Game.state.player():
		_name_edit.text = "%s %s" % [Game.state.player().name, Game.state.date.format_month()]
	_refresh()
	show()
	if save_mode:
		_name_edit.grab_focus()


func _refresh() -> void:
	_list.clear()
	_saves = SaveSystem.list_saves()
	for s in _saves:
		_list.add_item("%s   ·   %s, %s" % [s["name"], s["country"], s["date"]])
	_action.disabled = not save_mode and _saves.is_empty()


func _on_selected(i: int) -> void:
	if save_mode:
		_name_edit.text = _saves[i]["name"]


func _on_action() -> void:
	if save_mode:
		var n := _name_edit.text.strip_edges()
		if n == "":
			return
		if Game.save_game(n):
			EventBus.notification.emit("", "Spiel gespeichert: " + n, 0)
		hide()
		finished.emit(false)
	else:
		var sel := _list.get_selected_items()
		if sel.is_empty():
			return
		hide()
		var ok := Game.load_game(_saves[sel[0]]["name"])
		finished.emit(ok)


func _on_delete() -> void:
	var sel := _list.get_selected_items()
	if sel.is_empty():
		return
	SaveSystem.delete(_saves[sel[0]]["name"])
	_refresh()
