class_name SocialPanel
extends SidePanel
## Sozialstaat: Renten, Grundsicherung, Arbeitslosengeld und Kindergeld mit konkreten Stellschrauben.
## Jede Stellschraube wird einzeln beschlossen. Die Vorschau zeigt Mehrkosten, politisches Kapital
## und ob die Koalitionspartner mitmachen.

var _kpi := {}
var _cost := {}
var _rows := {}      ## Hebel-ID -> {slider, value, preview, button, current}
var _social: SocialSystem


func _init() -> void:
	super("Sozialstaat")
	_social = SocialSystem.new(Game.defs)
	var intro := GameTheme.label("Renten und Sozialleistungen ergeben sich aus Gesetzen: Empfänger × Leistung. Mehr Arbeitslose oder Rentner machen den Sozialstaat automatisch teurer.", 13, GameTheme.MUTED)
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(intro)
	var grid := add_grid()
	for row in [
		["pensioners", "Rentner", "Menschen über dem Rentenalter (plus Frührentner). Steigt mit der Alterung der Gesellschaft."],
		["avg_wage", "Durchschnittslohn", "Bruttolohn pro Monat. Renten und Arbeitslosengeld richten sich danach."],
		["basic_people", "Empfänger Grundsicherung", "Steigt mit der Arbeitslosigkeit, einem höheren Regelsatz und lockereren Regeln."],
		["ub_people", "Arbeitslose mit Arbeitslosengeld", "Je länger das Arbeitslosengeld gezahlt wird, desto mehr Arbeitslose haben noch Anspruch."],
		["children", "Kinder unter 18", ""],
	]:
		_kpi[row[0]] = add_kpi(grid, row[1], row[2])

	add_section("Kosten pro Jahr")
	var cgrid := add_grid()
	for row in [
		["cost_pensions", "Gesetzliche Rente"], ["cost_civil", "Beamtenpensionen"], ["cost_ub", "Arbeitslosengeld"],
		["cost_basic", "Grundsicherung"], ["cost_family", "Kindergeld"], ["cost_other", "Pflege, Wohnen, Behinderung, Sonstiges"],
		["total", "Zusammen"],
	]:
		_cost[row[0]] = add_kpi(cgrid, row[1])

	add_section("Gesetze")
	for lv in Game.defs.social_levers:
		_build_lever(lv)


func _build_lever(lv: Dictionary) -> void:
	var id: String = lv["id"]
	var card := PanelContainer.new()
	card.theme_type_variation = "CardPanel"
	content.add_child(card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 3)
	card.add_child(col)
	var head := HBoxContainer.new()
	col.add_child(head)
	var n := GameTheme.label(lv["name"], 15, GameTheme.TEXT, "SemiBold")
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	n.mouse_filter = Control.MOUSE_FILTER_PASS
	n.tooltip_text = lv["desc"]
	head.add_child(n)
	var cur := GameTheme.label("", 13, GameTheme.MUTED)
	head.add_child(cur)
	var desc := GameTheme.label(lv["desc"], 12, GameTheme.MUTED)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(desc)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	col.add_child(row)
	var s := HSlider.new()
	s.step = float(lv.get("slider_step", 1.0))
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.custom_minimum_size = Vector2(150, 20)
	s.value_changed.connect(func(_v): _update_lever(id))
	row.add_child(s)
	var v := GameTheme.label("", 15)
	v.custom_minimum_size = Vector2(120, 0)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(v)
	var foot := HBoxContainer.new()
	col.add_child(foot)
	var prev := GameTheme.label("", 12, GameTheme.MUTED)
	prev.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	prev.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(prev)
	var b := GameTheme.button("Beschließen", _apply.bind(id))
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.add_child(b)
	var bb := GameTheme.button("Vorlage", _as_bill.bind(id))
	bb.tooltip_text = "Als Gesetzesvorlage ins Parlament: Beratung bis zum Folgemonat, Verhandlungen möglich (Politik > Parlament)."
	bb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.add_child(bb)
	var pk := GameTheme.button("Ins Paket", _to_package.bind(id))
	pk.tooltip_text = "In das Reformpaket übernehmen (Politik > Ministerien), zusammen mit Gesetzen und Steuern."
	pk.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.add_child(pk)
	var fc := PreviewBox.new(func() -> Array: return [SetSocialCommand.new(player().id, id, s.value)], "social")
	col.add_child(fc)
	_rows[id] = {"slider": s, "value": v, "preview": prev, "button": b, "current": cur, "forecast": fc, "bill": bb, "pkg": pk}


func refresh() -> void:
	var c := player()
	if c == null or c.social.is_empty():
		return
	set_title("Sozialstaat · " + c.name)
	var st: Dictionary = c.social["stats"]
	_kpi["pensioners"].text = "%s Mio." % Fmt.number(float(st["pensioners"]), 1)
	_kpi["avg_wage"].text = "%s €" % Fmt.number(float(st["avg_wage"]), 0)
	_kpi["basic_people"].text = "%s Mio." % Fmt.number(float(st["basic_people"]), 1)
	_kpi["ub_people"].text = "%s Mio." % Fmt.number(float(st["ub_people"]), 2)
	_kpi["children"].text = "%s Mio." % Fmt.number(float(st["children"]), 1)
	var total := 0.0
	var keep := 1.0 - float(c.finance.get("cut", 0.0))
	for k in ["cost_pensions", "cost_civil", "cost_ub", "cost_basic", "cost_family", "cost_other"]:
		var v := float(st.get(k, 0.0)) * keep
		total += v
		_cost[k].text = "%s  (%s)" % [Fmt.bn(v), Fmt.pct(v / c.gdp * 100.0)]
	_cost["total"].text = "%s  (%s des BIP)" % [Fmt.bn(total), Fmt.pct(total / c.gdp * 100.0)]
	if keep < 1.0:
		_cost["total"].text += "  · Zwangskürzung %s" % Fmt.pct((1.0 - keep) * 100.0, 0)
		_cost["total"].add_theme_color_override("font_color", GameTheme.BAD)
	for id in _rows:
		_reset_lever(c, id)


func _reset_lever(c: CountryState, id: String) -> void:
	var r: Dictionary = _rows[id]
	var s: HSlider = r["slider"]
	var law: Dictionary = c.social["law"]
	var cur := float(law[id])
	var rng := _social.lever_range(c, id)
	var wait := FiscalRules.cooldown_left(Game.state, c, "social_" + id)
	s.min_value = rng.x
	s.max_value = rng.y
	s.set_value_no_signal(cur)
	s.editable = wait == 0
	var cur_txt := "gilt: " + _social.format_value(id, cur)
	if id == "retirement_age" and absf(float(c.social["age_eff"]) - cur) > 0.01:
		cur_txt = "heute %s, Ziel %s" % [_social.format_value(id, float(c.social["age_eff"])), _social.format_value(id, cur)]
	var base := float(c.social["base"][id])
	if absf(base - cur) > 0.01:
		cur_txt += " (Start: %s)" % _social.format_value(id, base)
	(r["current"] as Label).text = cur_txt
	_update_lever(id)


func _update_lever(id: String) -> void:
	var c := player()
	if c == null:
		return
	var r: Dictionary = _rows[id]
	var s: HSlider = r["slider"]
	var v := s.value
	var old := float(c.social["law"][id])
	var lbl: Label = r["value"]
	lbl.text = _social.format_value(id, v)
	var changed := absf(v - old) > 0.0001
	(r["forecast"] as PreviewBox).invalidate(changed and FiscalRules.cooldown_left(Game.state, c, "social_" + id) == 0)
	lbl.add_theme_color_override("font_color", GameTheme.ACCENT if changed else GameTheme.TEXT)
	var prev: Label = r["preview"]
	var btn: Button = r["button"]
	(r["bill"] as Button).disabled = not changed or FiscalRules.cooldown_left(Game.state, c, "social_" + id) > 0
	(r["pkg"] as Button).disabled = (r["bill"] as Button).disabled
	var wait := FiscalRules.cooldown_left(Game.state, c, "social_" + id)
	if wait > 0:
		prev.text = "Gerade geändert: wieder möglich in %d Monat(en)." % wait
		prev.add_theme_color_override("font_color", GameTheme.MUTED)
		btn.disabled = true
		return
	if not changed:
		var rng := _social.lever_range(c, id)
		prev.text = "Pro Beschluss zwischen %s und %s." % [_social.format_value(id, rng.x), _social.format_value(id, rng.y)]
		prev.add_theme_color_override("font_color", GameTheme.MUTED)
		btn.disabled = true
		return
	var delta := _social.cost_delta(c, id, v)
	var cost := FiscalRules.social_cost(c, id, delta, v)
	var txt := "%s %s pro Jahr (%s des BIP)%s. Kosten: %d politisches Kapital." % [
		"Mehrkosten" if delta >= 0.0 else "Einsparung", Fmt.bn(absf(delta)), Fmt.pct(absf(delta) / c.gdp * 100.0, 2),
		", nach voller Einführung" if id == "retirement_age" else "", ceili(cost)]
	var effect := _effect_hint(id, old, v)
	if effect != "":
		txt += "\n" + effect
	var block := Coalition.conflict_text(c, Coalition.social_conflicts(c, _social, id, v))
	if block != "":
		txt += "\n" + block
	if Parliament.is_major_social(id):
		txt += "\n" + Parliament.forecast_text(c, "econ", _social.econ_position(c, id, old), _social.econ_position(c, id, v))
	prev.text = txt
	var bad := cost > FiscalRules.capital(c)
	prev.add_theme_color_override("font_color", GameTheme.BAD if bad else (GameTheme.GOLD if block != "" else GameTheme.MUTED))
	btn.disabled = bad


## Kurzer Hinweis auf die wichtigsten Folgen einer Änderung
func _effect_hint(id: String, old: float, v: float) -> String:
	var up := v > old
	match id:
		"retirement_age":
			return "Arbeitskräfte %s etwa %s %%, Arbeitnehmer und Rentner %s." % [
				"plus" if up else "minus", Fmt.number(absf(v - old) * SocialSystem.LABOR_PER_YEAR, 1), "verärgert" if up else "erfreut"]
		"pension_level":
			return "Rentner %s, Konsum %s." % ["zufriedener" if up else "unzufriedener", "steigt" if up else "sinkt"]
		"basic_rate":
			return "Mehr Empfänger und längere Jobsuche, weniger Armut." if up else "Weniger Empfänger, mehr Arbeitsaufnahme, mehr Armut."
		"basic_rules":
			return "Weniger Empfänger, mehr Arbeitsaufnahme, Arbeitslose und Geringverdiener verärgert." if up \
				else "Mehr Empfänger, längere Jobsuche, Arbeitslose zufriedener."
		"ub_rate", "ub_months":
			return "Strukturelle Arbeitslosigkeit %s, Arbeitslose %s." % ["steigt" if up else "sinkt", "zufriedener" if up else "unzufriedener"]
		"child_benefit":
			return "Familien %s, Geburtenrate %s." % ["zufriedener" if up else "unzufriedener", "etwas höher" if up else "etwas niedriger"]
	return ""


func _apply(id: String) -> void:
	var c := player()
	var v: float = _rows[id]["slider"].value
	if Game.issue(SetSocialCommand.new(c.id, id, v)):
		EventBus.notification.emit(c.id, "%s beschlossen: %s." % [Game.defs.social_lever_index[id]["name"], _social.format_value(id, v)], 0)
	refresh()


func _as_bill(id: String) -> void:
	var c := player()
	var v: float = _rows[id]["slider"].value
	Game.issue(IntroduceBillCommand.new(c.id, [{"type": "social", "key": id, "value": v}]))
	refresh()


func _to_package(id: String) -> void:
	var c := player()
	Legislation.add_to_draft({"type": "social", "key": id, "value": float(_rows[id]["slider"].value)})
	EventBus.notification.emit(c.id, "%s im Reformpaket (Politik > Ministerien)." % Game.defs.social_lever_index[id]["name"], 0)
	refresh()


func category() -> String:
	return "Soziales"
