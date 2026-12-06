class_name ProvincePanel
extends PanelContainer
## Infokarte zur angeklickten Provinz und ihrem Land.

var _province_id := -1
var _name: Label
var _country: Label
var _flag: ColorRect
var _grid: GridContainer
var _vals := {}


func _init() -> void:
	custom_minimum_size = Vector2(320, 0)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var col := VBoxContainer.new()
	add_child(col)
	var head := HBoxContainer.new()
	col.add_child(head)
	_name = GameTheme.label("", 19)
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_name)
	head.add_child(GameTheme.button("✕", hide, "FlatButton"))
	var crow := HBoxContainer.new()
	col.add_child(crow)
	_flag = ColorRect.new()
	_flag.custom_minimum_size = Vector2(20, 14)
	_flag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	crow.add_child(_flag)
	_country = GameTheme.label("", 15, GameTheme.MUTED)
	crow.add_child(_country)
	col.add_child(HSeparator.new())
	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.add_theme_constant_override("h_separation", 20)
	col.add_child(_grid)
	for r in [["area", "Fläche"], ["share", "Anteil an der Landesfläche"], ["gdp_pc", "BIP pro Kopf (Land)"],
			["growth", "Wachstum (Land)"], ["unemployment", "Arbeitslosigkeit (Land)"], ["approval", "Zustimmung (Land)"]]:
		var n := GameTheme.label(r[1], 14, GameTheme.MUTED)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_grid.add_child(n)
		var v := GameTheme.label("", 14)
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_grid.add_child(v)
		_vals[r[0]] = v
	hide()


func _ready() -> void:
	EventBus.month_processed.connect(func(_d): if visible: _refresh())


func show_province(id: int) -> void:
	_province_id = id
	if id <= 0:
		hide()
		return
	_refresh()
	show()


func _refresh() -> void:
	var defs: Definitions = Game.defs
	var p: Dictionary = defs.map["provinces"][_province_id - 1]
	var c := Game.state.country(Game.state.province_owner[_province_id])
	_name.text = p["name"]
	_country.text = c.name
	_flag.color = c.color
	var country_area := 0.0
	for q in defs.map["provinces"]:
		if q["country"] == c.id:
			country_area += float(q["area_km2"])
	_vals["area"].text = Fmt.number(float(p["area_km2"]), 0) + " km²"
	_vals["share"].text = Fmt.pct(float(p["area_km2"]) / country_area * 100.0)
	_vals["gdp_pc"].text = Fmt.number(c.gdp_per_capita(), 0) + " €"
	_vals["growth"].text = Fmt.pct(c.growth)
	_vals["unemployment"].text = Fmt.pct(c.unemployment)
	_vals["approval"].text = Fmt.pct(c.approval)
