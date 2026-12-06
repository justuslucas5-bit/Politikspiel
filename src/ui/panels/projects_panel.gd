class_name ProjectsPanel
extends SidePanel
## Bauprojekte: Windparks, Kraftwerke, Netze, Wohnungen, Bahnstrecken, Fabriken, Kliniken ...
## Oben die Lage (Baustellen, Kosten, eigener Strom), dann der Katalog nach Bereichen, unten die Baustellen.

const CATS := ["Alle", "Energie", "Wohnen", "Verkehr", "Digitales", "Industrie", "Gesundheit", "Bildung"]

var _cat := "Energie"
var _ps: ProjectSystem
var _body: VBoxContainer


func _init() -> void:
	super("Bauprojekte")
	_ps = ProjectSystem.new(Game.defs)
	var intro := GameTheme.label("Der Staat baut selbst oder fördert eine Ansiedlung. Die Kosten laufen über die Bauzeit "
		+ "durch den Haushalt, danach kommen laufende Kosten. Die Wirkung setzt erst nach der Fertigstellung ein.", 13, GameTheme.MUTED)
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(intro)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 8)
	content.add_child(_body)


func category() -> String:
	return "Infrastruktur"


func refresh() -> void:
	var c := player()
	if c == null:
		return
	set_title("Bauprojekte · " + c.name)
	ProjectSystem.ensure(c)
	for ch in _body.get_children():
		ch.queue_free()
	_overview(c)
	_active(c)
	_catalog(c)


func _overview(c: CountryState) -> void:
	_body.add_child(GameTheme.heading("Lage"))
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 16)
	g.add_theme_constant_override("v_separation", 4)
	_body.add_child(g)
	var sp := _ps.annual_spending(c)
	var e := _ps.energy(c)
	var demand := float(e["demand"])
	var cap := ProjectSystem.BASE_HEADROOM * demand + float(e["integrate"])
	var world := float(Game.state.world.get("energy_price", 1.0))
	var s := float(e["share"]) * ProjectSystem.ELECTRICITY_SHARE
	var eff := ((1.0 - s) * world + s * float(e["lcoe"])) / maxf(0.01, world) - 1.0
	var mods: Dictionary = _ps.compute_mods(c)
	_kv(g, "Baustellen", str((c.projects["active"] as Array).size()), "")
	_kv(g, "Baukosten pro Jahr", "%s (%s des BIP)" % [Fmt.bn(float(sp["build"])), Fmt.pct(float(sp["build"]) / c.gdp * 100.0, 2)],
		"Läuft als Staatsausgabe durch den Haushalt und gibt der Bauwirtschaft Aufträge.")
	_kv(g, "Betrieb fertiger Anlagen", _money(float(sp["run"])) + " pro Jahr", "")
	_kv(g, "Eigener Strom aus Projekten", "%s TWh (%s des Verbrauchs)" % [Fmt.number(float(e["used_variable"]) + float(e["firm"]), 0), Fmt.pct(float(e["share"]) * 100.0, 1)],
		"Stromverbrauch des Landes etwa %s TWh im Jahr." % Fmt.number(demand, 0))
	var used := float(e["used_variable"])
	_kv(g, "Netz für Wind und Sonne", "%s von %s TWh belegt" % [Fmt.number(used, 0), Fmt.number(cap, 0)],
		"Ohne neue Netze, Speicher und Reservekraftwerke passt nur begrenzt zusätzlicher Wind- und Solarstrom ins Netz. Der Rest wird abgeregelt.",
		GameTheme.BAD if float(e["curtailed"]) > 0.5 else GameTheme.TEXT)
	if float(e["curtailed"]) > 0.5:
		_kv(g, "Abgeregelt (verschenkt)", "%s TWh" % Fmt.number(float(e["curtailed"]), 0), "Baue Netze und Speicher oder Reservekraftwerke.", GameTheme.BAD)
	_kv(g, "Wirkung auf Energiekosten", Fmt.signed(eff * 100.0) + " %", "Gegenüber Energie ganz zum Weltmarktpreis.",
		GameTheme.good_bad(-eff))
	_kv(g, "Wirkung auf Mieten", Fmt.signed(float(mods.get("rent", 0.0)), 2) + " %", "Durch staatlich gebaute Wohnungen.",
		GameTheme.good_bad(-float(mods.get("rent", 0.0))))


func _active(c: CountryState) -> void:
	var act: Array = c.projects["active"]
	if act.is_empty():
		return
	_body.add_child(_gap())
	_body.add_child(GameTheme.heading("Baustellen"))
	var now := Game.state.date.month_index()
	for a in act:
		var p := _ps.project(String(a["type"]))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 2)
		row.add_child(col)
		col.add_child(GameTheme.label("%s · %s" % [p["name"], p["size"]], 14))
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 6)
		bar.max_value = float(a["months"])
		bar.value = float(a["months"]) - float(a["left"])
		col.add_child(bar)
		var done := now + int(a["left"])
		col.add_child(GameTheme.label("Fertig voraussichtlich %s %d · %s gesamt" % [_month_name(done % 12 + 1), done / 12, Fmt.bn(float(a["cost"]))], 12, GameTheme.MUTED))
		var uid := int(a["uid"])
		var cancel := GameTheme.button("Abbrechen", func():
			Game.issue(CancelProjectCommand.new(c.id, uid))
			refresh(), "FlatButton")
		cancel.tooltip_text = "Bisher ausgegebenes Geld ist verloren."
		cancel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(cancel)
		_body.add_child(row)


func _catalog(c: CountryState) -> void:
	_body.add_child(_gap())
	_body.add_child(GameTheme.heading("Neues Projekt"))
	var seg := HFlowContainer.new()
	seg.add_theme_constant_override("h_separation", 4)
	seg.add_theme_constant_override("v_separation", 4)
	for cat in CATS:
		var b := GameTheme.button(cat, func():
			_cat = cat
			refresh(), "FlatButton")
		b.toggle_mode = true
		b.set_pressed_no_signal(_cat == cat)
		seg.add_child(b)
	_body.add_child(seg)
	for p in Game.defs.projects["projects"]:
		if _cat != "Alle" and p["cat"] != _cat:
			continue
		if not _ps.allowed(c, p):
			continue
		_body.add_child(_card(c, p))


func _card(c: CountryState, p: Dictionary) -> Control:
	var card := PanelContainer.new()
	card.theme_type_variation = "CardPanel"
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 3)
	card.add_child(col)
	var head := HBoxContainer.new()
	col.add_child(head)
	var n := GameTheme.label(String(p["name"]), 15, GameTheme.TEXT, "SemiBold")
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(n)
	var built := int(c.projects["built"].get(p["id"], 0))
	var building := 0
	for a in c.projects["active"]:
		if a["type"] == p["id"]:
			building += 1
	var cnt := []
	if built > 0:
		cnt.append("%d gebaut" % built)
	if building > 0:
		cnt.append("%d im Bau" % building)
	head.add_child(GameTheme.label(" · ".join(cnt), 12, GameTheme.ACCENT))
	col.add_child(GameTheme.label(String(p["size"]), 12, GameTheme.MUTED))
	var d := GameTheme.label(String(p["desc"]), 12, GameTheme.MUTED)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(d)
	var years := float(p["months"]) / 12.0
	var facts := "%s · Bauzeit %s · Betrieb %s pro Jahr" % [Fmt.bn(_ps.cost_now(c, p)),
		("%d Monate" % int(p["months"])) if int(p["months"]) < 24 else ("%s Jahre" % Fmt.number(years, 1 if fmod(years, 1.0) > 0.01 else 0)),
		_money(float(p.get("opex", 0.0)) * c.price_level)]
	col.add_child(GameTheme.label(facts, 13))
	var eff := GameTheme.label("Wirkung: " + "; ".join(_effects(c, p)), 12, GameTheme.GOOD)
	eff.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(eff)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	col.add_child(row)
	var err := _ps.can_build(Game.state, c, String(p["id"]))
	var id := String(p["id"])
	var b := GameTheme.primary("Bauen", func():
		Game.issue(BuildProjectCommand.new(c.id, id))
		refresh())
	b.disabled = err != ""
	b.tooltip_text = err if err != "" else "Kostet %d politisches Kapital." % int(ProjectSystem.CAPITAL_COST)
	row.add_child(b)
	return card


## Wirkung in Worten, auf dieses Land bezogen
func _effects(c: CountryState, p: Dictionary) -> Array:
	var out := []
	var e := _ps.energy(c)
	var demand := maxf(1.0, float(e["demand"]))
	if float(p.get("twh", 0.0)) > 0.0:
		var t := float(p["twh"])
		out.append("%s TWh Strom pro Jahr (%s des Verbrauchs) zu %d %% des Marktpreises%s" % [Fmt.number(t, 1),
			Fmt.pct(t / demand * 100.0, 1), roundi(float(p["lcoe"]) * 100.0),
			", braucht Netzkapazität" if p.get("kind", "") == "variable" else ", rund um die Uhr"])
	if float(p.get("integrate", 0.0)) > 0.0:
		out.append("Platz für %s TWh mehr Wind- und Solarstrom" % Fmt.number(float(p["integrate"]), 0))
	if float(p.get("homes", 0.0)) > 0.0:
		var dw := c.population * 1e6 * ProjectSystem.DWELLINGS_PER_PERSON
		out.append("Mieten %s %%" % Fmt.signed(-ProjectSystem.RENT_ELASTICITY * float(p["homes"]) / dw * 100.0, 2))
	if float(p.get("tfp_return", 0.0)) > 0.0:
		var lvl := float(p["tfp_return"]) * float(p["cost"]) / maxf(1.0, c.gdp_real) * 100.0
		out.append("Produktivität +%s %% in drei Jahren" % Fmt.number(lvl, 3 if lvl < 0.01 else 2))
	var sec: Dictionary = p.get("sector", {})
	for sid in sec:
		var row: Dictionary = c.sectors.get(sid, {})
		var base := maxf(1.0, float(row.get("exp0", 0.0)))
		out.append("%s +%s %%" % [_sector_name(sid), Fmt.number(float(sec[sid]) / base * 100.0, 1)])
	var scale := ProjectSystem.REF_POP / maxf(1.0, c.population)
	var iss: Dictionary = p.get("issues", {})
	var names := {"environment": "Umwelt", "health": "Gesundheit", "education": "Bildung", "security": "Sicherheit"}
	for k in iss:
		out.append("%s %s" % [names.get(k, k), "besser" if float(iss[k]) > 0.0 else "schlechter"])
	var grp: Dictionary = p.get("groups", {})
	for gid in grp:
		var gname := String(Game.defs.group_index[gid]["name"]) if Game.defs.group_index.has(gid) else String(gid)
		out.append("%s %s" % [gname, "zufriedener" if float(grp[gid]) * scale > 0.0 else "verärgert"])
	if out.is_empty():
		out.append("–")
	return out


## Kleine Beträge in Mio. €, große in Mrd. €
func _money(bn: float) -> String:
	if absf(bn) < 0.095:
		return "%s Mio. €" % Fmt.number(bn * 1000.0, 0)
	return Fmt.bn(bn)


func _sector_name(sid: String) -> String:
	for s in Game.defs.sectors:
		if s["id"] == sid:
			return String(s["name"])
	return sid


func _kv(g: GridContainer, k: String, v: String, hint: String, col: Color = GameTheme.TEXT) -> void:
	var a := GameTheme.label(k, 14, GameTheme.MUTED)
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	a.tooltip_text = hint
	a.mouse_filter = Control.MOUSE_FILTER_PASS
	g.add_child(a)
	var b := GameTheme.label(v, 14, col)
	b.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	b.tooltip_text = hint
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	g.add_child(b)


func _gap() -> Control:
	var s := Control.new()
	s.custom_minimum_size = Vector2(0, 6)
	return s


func _month_name(m: int) -> String:
	return ["Januar", "Februar", "März", "April", "Mai", "Juni", "Juli", "August", "September", "Oktober",
		"November", "Dezember"][m - 1]
