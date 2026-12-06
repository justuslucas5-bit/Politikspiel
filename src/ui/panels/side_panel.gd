class_name SidePanel
extends PanelContainer
## Grundgerüst für die großen Panels links (Wirtschaft, Haushalt, Bevölkerung):
## Titel, Schließen-Knopf, scrollbarer Inhalt und Hilfen für Kennzahl-Zeilen.

signal closed

var content: VBoxContainer
var _title: Label


func _init(title: String) -> void:
	custom_minimum_size = Vector2(470, 0)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var root := VBoxContainer.new()
	add_child(root)
	var head := HBoxContainer.new()
	root.add_child(head)
	_title = GameTheme.label(title, 20)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title)
	var close := GameTheme.button("✕", func(): hide(); closed.emit())
	close.tooltip_text = "Schließen"
	head.add_child(close)
	root.add_child(HSeparator.new())
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_right", 16)
	scroll.add_child(margin)
	content = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 8)
	margin.add_child(content)


func _ready() -> void:
	EventBus.month_processed.connect(func(_d): if visible: refresh())
	EventBus.state_changed.connect(func(): if visible: refresh())
	visibility_changed.connect(func(): if visible: refresh())


func set_title(t: String) -> void:
	_title.text = t


## Wird beim Öffnen und jeden Monat aufgerufen.
func refresh() -> void:
	pass


## Zweispaltiges Raster für Kennzahlen
func add_grid(columns: int = 2) -> GridContainer:
	var g := GridContainer.new()
	g.columns = columns
	g.add_theme_constant_override("h_separation", 16)
	g.add_theme_constant_override("v_separation", 4)
	content.add_child(g)
	return g


## Eine Zeile "Name ... Wert" in ein Raster. Gibt das Wert-Label zurück (für refresh und Tooltip).
func add_kpi(grid: GridContainer, name: String, hint: String = "") -> Label:
	var n := GameTheme.label(name, 14, GameTheme.MUTED)
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	n.mouse_filter = Control.MOUSE_FILTER_PASS
	n.tooltip_text = hint
	grid.add_child(n)
	var v := GameTheme.label("–", 15)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.mouse_filter = Control.MOUSE_FILTER_PASS
	v.tooltip_text = hint
	grid.add_child(v)
	return v


func add_section(title: String) -> void:
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 6)
	content.add_child(spacer)
	content.add_child(GameTheme.heading(title))


func player() -> CountryState:
	return Game.state.player() if Game.state else null
