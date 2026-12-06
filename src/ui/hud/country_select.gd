class_name CountrySelect
extends Control
## Landauswahl zu Beginn: Klick auf ein Land, Kennzahlen ansehen, bestätigen.

signal confirmed(country_id: String)

var _card: PanelContainer
var _title: Label
var _flag: ColorRect
var _info: Label
var _play: Button
var _chosen := ""


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var banner := PanelContainer.new()
	banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	banner.position.y = 20
	banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	add_child(banner)
	var bcol := VBoxContainer.new()
	banner.add_child(bcol)
	var t := GameTheme.label("Wähle dein Land", 24, GameTheme.ACCENT)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bcol.add_child(t)
	var s := GameTheme.label("Klicke auf ein Land der Karte. Mausrad zoomt, rechte Maustaste verschiebt.", 14, GameTheme.MUTED)
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bcol.add_child(s)

	_card = PanelContainer.new()
	_card.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_card.position.y -= 30
	_card.custom_minimum_size = Vector2(520, 0)
	add_child(_card)
	var col := VBoxContainer.new()
	_card.add_child(col)
	var head := HBoxContainer.new()
	col.add_child(head)
	_flag = ColorRect.new()
	_flag.custom_minimum_size = Vector2(30, 20)
	_flag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_flag)
	_title = GameTheme.label("", 24)
	head.add_child(_title)
	_info = GameTheme.label("", 15)
	col.add_child(_info)
	_play = GameTheme.primary("Spielen", func(): confirmed.emit(_chosen))
	_play.add_theme_font_size_override("font_size", 18)
	col.add_child(_play)
	_card.hide()


func choose(country_id: String) -> void:
	if country_id == "":
		return
	_chosen = country_id
	var c := Game.state.country(country_id)
	_flag.color = c.color
	_title.text = c.name
	var lines := [
		"Einwohner: %s Mio.    BIP: %s" % [Fmt.number(c.population, 1), Fmt.bn(c.gdp)],
		"BIP pro Kopf: %s €    Wachstum: %s" % [Fmt.number(c.gdp_per_capita(), 0), Fmt.pct(c.growth)],
		"Arbeitslosigkeit: %s    Inflation: %s" % [Fmt.pct(c.unemployment), Fmt.pct(c.inflation)],
		"Staatsschulden: %s des BIP    Defizit: %s" % [Fmt.pct(c.debt_ratio() * 100.0, 0), Fmt.pct(c.deficit_pct())],
		"Zustimmung zur Regierung: %s" % Fmt.pct(c.approval),
	]
	_info.text = "\n".join(lines)
	_play.text = "Mit %s spielen" % c.name
	_card.show()
