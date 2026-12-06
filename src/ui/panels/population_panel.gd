class_name PopulationPanel
extends SidePanel
## Bevölkerung: Zustimmung zur Regierung, Gruppen mit Zufriedenheit und deren Ursachen.

var _approval: Label
var _kpi := {}
var _rows := {}
var _chart: LineChart


func _init() -> void:
	super("Bevölkerung")
	_approval = GameTheme.label("", 34, GameTheme.ACCENT)
	content.add_child(_approval)
	content.add_child(GameTheme.label("Zustimmung zur Regierung", 13, GameTheme.MUTED))
	var grid := add_grid()
	_kpi["population"] = add_kpi(grid, "Einwohner")
	_kpi["gini"] = add_kpi(grid, "Ungleichheit (Gini)", "0 = alle haben gleich viel, 1 = einer hat alles. Berechnet aus den Gruppeneinkommen.")
	_chart = LineChart.new()
	_chart.custom_minimum_size = Vector2(420, 140)
	content.add_child(_chart)

	add_section("Gesellschaftliche Gruppen")
	var hint := GameTheme.label("Fahre mit der Maus über eine Gruppe, um die Gründe für ihre Stimmung zu sehen.", 13, GameTheme.MUTED)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(hint)
	var g := GridContainer.new()
	g.columns = 4
	g.add_theme_constant_override("h_separation", 10)
	content.add_child(g)
	for h in ["Gruppe", "Anteil", "Zufriedenheit", "Einkommen"]:
		g.add_child(GameTheme.label(h, 12, GameTheme.MUTED))
	for def in Game.defs.groups:
		var name := GameTheme.label(def["name"], 14)
		name.custom_minimum_size = Vector2(140, 0)
		name.mouse_filter = Control.MOUSE_FILTER_PASS
		g.add_child(name)
		var share := GameTheme.label("", 14)
		share.custom_minimum_size = Vector2(60, 0)
		g.add_child(share)
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(150, 14)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.mouse_filter = Control.MOUSE_FILTER_PASS
		g.add_child(bar)
		var income := GameTheme.label("", 14)
		income.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		income.custom_minimum_size = Vector2(70, 0)
		g.add_child(income)
		_rows[def["id"]] = [name, share, bar, income]


func refresh() -> void:
	var c := player()
	if c == null:
		return
	set_title("Bevölkerung · " + c.name)
	_approval.text = Fmt.pct(c.approval)
	_approval.tooltip_text = Fmt.causes("Zustimmung: Beitrag jeder Gruppe (Anteil × Zufriedenheit)", c.explain.get("approval", []), "Prozentpunkten")
	_approval.mouse_filter = Control.MOUSE_FILTER_PASS
	_kpi["population"].text = Fmt.number(c.population, 1) + " Mio."
	_kpi["gini"].text = Fmt.number(c.gini, 3)
	_chart.set_data(c.history.get("approval", []), "Zustimmung", "%", Game.state.date.month_index() - 1)
	for gid in _rows:
		var g: Dictionary = c.groups[gid]
		var row: Array = _rows[gid]
		var sat: float = g["satisfaction"]
		row[1].text = Fmt.pct(g["share"])
		row[2].value = sat
		var sb := StyleBoxFlat.new()
		sb.bg_color = MapModes.gradient(sat / 100.0)
		sb.set_corner_radius_all(3)
		row[2].add_theme_stylebox_override("fill", sb)
		var tip := Fmt.causes("%s: Zufriedenheit %s" % [Game.defs.group_index[gid]["name"], Fmt.number(sat, 0)],
			c.explain.get("group_" + gid, []), "Punkten, Zielwert ohne Verzögerung", 1)
		row[0].tooltip_text = tip
		row[2].tooltip_text = tip
		var inc: float = (float(g["income_index"]) - 1.0) * 100.0
		row[3].text = Fmt.signed(inc, 1) + " %"
		row[3].add_theme_color_override("font_color", GameTheme.good_bad(inc))
		row[3].tooltip_text = "Reales Einkommen der Gruppe im Vergleich zu 2025"
		row[3].mouse_filter = Control.MOUSE_FILTER_PASS


func category() -> String:
	return "Gesellschaft"
