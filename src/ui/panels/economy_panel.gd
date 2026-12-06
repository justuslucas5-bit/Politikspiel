class_name EconomyPanel
extends SidePanel
## Wirtschaftspanel: Kennzahlen mit Ursachen, Verlaufsdiagramm, Steuern und Sektoren.

const CHARTS := [
	["growth", "Wachstum (real, zum Vorjahr)", "%"],
	["inflation", "Inflation", "%"],
	["unemployment", "Arbeitslosigkeit", "%"],
	["debt", "Staatsschulden in % des BIP", "%"],
	["bond_yield", "Zins auf Staatsanleihen", "%"],
]

var _kpi := {}
var _chart: LineChart
var _chart_key := "growth"
var _chart_buttons := {}
var _tax_sliders := {}
var _tax_values := {}
var _tax_effect: Label
var _apply_btn: Button
var _sector_rows := {}


func _init() -> void:
	super("Wirtschaft")
	var grid := add_grid()
	for row in [
		["gdp", "Bruttoinlandsprodukt", "Wert aller Güter und Dienstleistungen eines Jahres (nominal)"],
		["gdp_pc", "BIP pro Kopf", "Durchschnittlicher Wohlstand je Einwohner"],
		["growth", "Wachstum", "Reales Wachstum gegenüber dem Vorjahresmonat"],
		["inflation", "Inflation", "Preisanstieg gegenüber dem Vorjahresmonat"],
		["unemployment", "Arbeitslosigkeit", "Anteil der Erwerbspersonen ohne Arbeit"],
		["policy_rate", "Leitzins", "Zins der Zentralbank. Sie reagiert auf Inflation und Konjunktur."],
		["bond_yield", "Zins auf Staatsanleihen", "Was der Staat für neue Schulden zahlen muss"],
		["rating", "Bonität", "Wie Ratingagenturen die Kreditwürdigkeit des Staates einschätzen (AAA = beste Note). Hängt ab von Schulden, Defizit, Zinslast, Wachstum, Inflation und Vertrauen. Unter BBB- gilt ein Staat als riskant, unter CCC verliert er den Zugang zu den Finanzmärkten."],
		["access", "Finanzmärkte", "Kann der Staat sich Geld leihen? Ohne Marktzugang müssen Ausgaben zwangsweise gekürzt werden (Euro-Länder) oder die Zentralbank druckt Geld (eigene Währung)."],
		["investment", "Investitionsquote", "Investitionen der Unternehmen in % des BIP"],
		["trade", "Handelsbilanz", "Exporte minus Importe"],
		["confidence", "Wirtschaftsvertrauen", "Stimmung bei Unternehmen und Verbrauchern (100 = normal)"],
		["output_gap", "Auslastung", "Tatsächliches BIP im Vergleich zum Produktionspotenzial"],
	]:
		_kpi[row[0]] = add_kpi(grid, row[1], row[2])

	add_section("Verlauf")
	var bar := HBoxContainer.new()
	content.add_child(bar)
	for c in CHARTS:
		var b := GameTheme.button(String(c[1]).split(" ")[0], _on_chart.bind(c[0]))
		b.toggle_mode = true
		b.add_theme_font_size_override("font_size", 12)
		_chart_buttons[c[0]] = b
		bar.add_child(b)
	_chart = LineChart.new()
	_chart.custom_minimum_size = Vector2(420, 170)
	content.add_child(_chart)

	add_section("Steuern")
	var tgrid := GridContainer.new()
	tgrid.columns = 3
	tgrid.add_theme_constant_override("h_separation", 10)
	content.add_child(tgrid)
	for tax in Game.defs.taxes:
		var n := GameTheme.label(tax["name"], 14)
		n.custom_minimum_size = Vector2(150, 0)
		n.tooltip_text = tax["hint"]
		n.mouse_filter = Control.MOUSE_FILTER_PASS
		tgrid.add_child(n)
		var s := HSlider.new()
		s.min_value = float(tax["min"]) * 100.0
		s.max_value = float(tax["max"]) * 100.0
		s.step = 0.1
		s.custom_minimum_size = Vector2(190, 20)
		s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		s.value_changed.connect(func(_v): _update_tax_preview())
		tgrid.add_child(s)
		var v := GameTheme.label("", 14)
		v.custom_minimum_size = Vector2(70, 0)
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		tgrid.add_child(v)
		_tax_sliders[tax["id"]] = s
		_tax_values[tax["id"]] = v
	_tax_effect = GameTheme.label("", 13, GameTheme.MUTED)
	_tax_effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(_tax_effect)
	var btns := HBoxContainer.new()
	content.add_child(btns)
	_apply_btn = GameTheme.primary("Steuern beschließen", _apply_taxes)
	btns.add_child(_apply_btn)
	btns.add_child(GameTheme.button("Zurücksetzen", _reset_taxes))

	add_section("Sektoren (Anteil an der Wertschöpfung)")
	var sgrid := add_grid(3)
	for s in Game.defs.sectors:
		var n := GameTheme.label(s["name"], 14, GameTheme.MUTED)
		n.custom_minimum_size = Vector2(150, 0)
		sgrid.add_child(n)
		var pb := ProgressBar.new()
		pb.show_percentage = false
		pb.max_value = 80.0
		pb.custom_minimum_size = Vector2(180, 12)
		pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sgrid.add_child(pb)
		var v := GameTheme.label("", 14)
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		v.custom_minimum_size = Vector2(70, 0)
		sgrid.add_child(v)
		_sector_rows[s["id"]] = [pb, v]
	_on_chart("growth")


func refresh() -> void:
	var c := player()
	if c == null:
		return
	set_title("Wirtschaft · " + c.name)
	_kpi["gdp"].text = Fmt.bn(c.gdp)
	_kpi["gdp_pc"].text = Fmt.number(c.gdp_per_capita(), 0) + " €"
	_set_kpi("growth", Fmt.pct(c.growth), GameTheme.good_bad(c.growth),
		Fmt.causes("Wachstum %s" % Fmt.pct(c.growth), c.explain.get("growth", []), "Prozentpunkten"))
	_set_kpi("inflation", Fmt.pct(c.inflation), GameTheme.BAD if c.inflation > 4.0 else GameTheme.TEXT,
		Fmt.causes("Inflation %s" % Fmt.pct(c.inflation), c.explain.get("inflation", []), "Prozentpunkten"))
	_set_kpi("unemployment", Fmt.pct(c.unemployment), GameTheme.BAD if c.unemployment > 10.0 else GameTheme.TEXT,
		Fmt.causes("Arbeitslosigkeit %s" % Fmt.pct(c.unemployment), c.explain.get("unemployment", []), "Prozentpunkten"))
	_kpi["policy_rate"].text = Fmt.pct(c.policy_rate, 2)
	_set_kpi("bond_yield", Fmt.pct(c.bond_yield, 2), GameTheme.TEXT,
		Fmt.causes("Zins auf Staatsanleihen %s" % Fmt.pct(c.bond_yield, 2), c.explain.get("bond_yield", []), "Prozentpunkten", 2))
	var f := c.finance
	var score := float(f.get("score", 60.0))
	var rating := FinanceSystem.rating(c)
	_set_kpi("rating", "%s (%d/100)" % [rating, roundi(score)],
		GameTheme.GOOD if score >= 75.0 else (GameTheme.TEXT if score >= 45.0 else (GameTheme.WARN if score >= 20.0 else GameTheme.BAD)),
		"Bonität %s\nDefizit, mit dem Ratingagenturen rechnen: %s des BIP (strukturell %s)\nRisikoaufschlag: %s\n\nHerabstufungen kommen schnell, Heraufstufungen brauchen Jahre." % [
			rating, Fmt.pct(float(f.get("raw_deficit", 0.0))), Fmt.pct(float(f.get("struct_deficit", 0.0))), Fmt.pct(FinanceSystem.spread(score), 2)])
	var access := "Offen"
	var acc_col := GameTheme.GOOD
	var acc_tip := "Der Staat kann neue Anleihen verkaufen."
	if not FinanceSystem.access_open(c):
		acc_col = GameTheme.BAD
		access = "Geschlossen"
		acc_tip = "Niemand kauft mehr Staatsanleihen."
		if int(f.get("default_months", -1)) >= 0 and int(f["default_months"]) < FinanceSystem.EXCLUSION_MONTHS:
			access = "Pleite (Ausschluss)"
			acc_tip += " Nach der Staatspleite bleibt das Land %d Monate ausgeschlossen." % (FinanceSystem.EXCLUSION_MONTHS - int(f["default_months"]))
		elif float(f.get("rescue_pct", 0.0)) > 0.0:
			access = "Hilfsprogramm"
			acc_tip += " Internationale Geldgeber finanzieren noch %s des BIP pro Jahr, die Hilfe läuft aus." % Fmt.pct(float(f["rescue_pct"]))
		if float(f.get("cut", 0.0)) > 0.005:
			acc_tip += "\nZwangskürzung aller Ausgaben: %s" % Fmt.pct(float(f["cut"]) * 100.0, 0)
		if float(f.get("monetized", 0.0)) > 0.05:
			acc_tip += "\nDie Zentralbank druckt Geld: %s des BIP pro Jahr (treibt die Inflation)" % Fmt.pct(float(f["monetized"]))
	elif score < 30.0:
		access = "Unter Druck"
		acc_col = GameTheme.WARN
		acc_tip = "Anleger werden nervös. Fällt die Bonität unter CCC, verliert der Staat den Marktzugang."
	_set_kpi("access", access, acc_col, acc_tip)
	_set_kpi("investment", Fmt.pct(c.investment / c.gdp * 100.0), GameTheme.TEXT,
		Fmt.causes("Investitionen: Abweichung vom Normalniveau", c.explain.get("investment", []), "Prozent"))
	var trade := c.exports - c.imports
	_set_kpi("trade", Fmt.bn(trade), GameTheme.good_bad(trade),
		"Exporte %s\nImporte %s" % [Fmt.bn(c.exports), Fmt.bn(c.imports)])
	_kpi["confidence"].text = Fmt.number(c.confidence * 100.0, 0)
	_kpi["output_gap"].text = Fmt.pct(c.output_gap() * 100.0 + 100.0, 1)
	_refresh_chart()
	_reset_taxes()
	for sid in _sector_rows:
		var v: float = c.sectors.get(sid, 0.0)
		_sector_rows[sid][0].value = v
		_sector_rows[sid][1].text = Fmt.pct(v)


func _set_kpi(key: String, text: String, color: Color, tooltip: String) -> void:
	var l: Label = _kpi[key]
	l.text = text
	l.add_theme_color_override("font_color", color)
	l.tooltip_text = tooltip


func _on_chart(key: String) -> void:
	_chart_key = key
	for k in _chart_buttons:
		_chart_buttons[k].set_pressed_no_signal(k == key)
	_refresh_chart()


func _refresh_chart() -> void:
	var c := player()
	if c == null:
		return
	for ch in CHARTS:
		if ch[0] == _chart_key:
			_chart.set_data(c.history.get(_chart_key, []), ch[1], ch[2], Game.state.date.month_index() - 1)


func _reset_taxes() -> void:
	var c := player()
	if c == null:
		return
	for id in _tax_sliders:
		# Pro Beschluss nur ein begrenzter Schritt; während der Sperrfrist ist die Steuer fest
		var r := FiscalRules.tax_range(Game.defs, c, id)
		var s: HSlider = _tax_sliders[id]
		var wait := FiscalRules.cooldown_left(Game.state, c, "tax_" + id)
		s.editable = wait == 0
		s.min_value = r.x * 100.0
		s.max_value = r.y * 100.0
		s.set_value_no_signal(float(c.taxes[id]) * 100.0)
		s.tooltip_text = ("Gerade geändert: wieder änderbar in %d Monat(en)" % wait) if wait > 0 else \
			"Pro Beschluss höchstens ±%s Prozentpunkte" % Fmt.number(FiscalRules.tax_step(Game.defs, id) * 100.0, 0)
	_update_tax_preview()


func _changed_taxes() -> Dictionary:
	var c := player()
	var changed := {}
	for id in _tax_sliders:
		var v: float = _tax_sliders[id].value / 100.0
		if absf(v - float(c.taxes[id])) > 0.0001:
			changed[id] = v
	return changed


func _update_tax_preview() -> void:
	var c := player()
	if c == null:
		return
	for id in _tax_sliders:
		var v: float = _tax_sliders[id].value
		var old: float = float(c.taxes[id]) * 100.0
		var lbl: Label = _tax_values[id]
		lbl.text = Fmt.pct(v)
		lbl.tooltip_text = "Einnahmen: %s pro Jahr" % Fmt.bn(c.revenue.get(id, 0.0))
		lbl.mouse_filter = Control.MOUSE_FILTER_PASS
		lbl.add_theme_color_override("font_color", GameTheme.ACCENT if absf(v - old) > 0.01 else GameTheme.TEXT)
	var changed := _changed_taxes()
	_apply_btn.disabled = changed.is_empty()
	if changed.is_empty():
		var sum := 0.0
		for id in _tax_sliders:
			sum += float(c.revenue.get(id, 0.0))
		_tax_effect.text = "Einnahmen aus diesen Steuern: %s pro Jahr. Jede Steuer kann pro Quartal einmal und nur in kleinen Schritten geändert werden; das kostet politisches Kapital. Vermögen- und Erbschaftsteuer sind Gesetze (Politik, F4)." % Fmt.bn(sum)
		_tax_effect.add_theme_color_override("font_color", GameTheme.MUTED)
	else:
		var notes := []
		if changed.has("corporate") and changed["corporate"] > c.taxes["corporate"]:
			notes.append("Höhere Unternehmenssteuern senken über die Jahre die Investitionen.")
		if changed.has("vat") and changed["vat"] > c.taxes["vat"]:
			notes.append("Eine höhere Mehrwertsteuer erhöht die Preise in den nächsten Monaten.")
		if changed.has("income") and changed["income"] > c.taxes["income"]:
			notes.append("Weniger Nettoeinkommen dämpft den Konsum.")
		if notes.is_empty():
			notes.append("Niedrigere Steuern stützen die Wirtschaft, erhöhen aber das Defizit.")
		var cost := 0.0
		var blocks := []
		for id in changed:
			cost += FiscalRules.tax_cost(c, id, changed[id])
			var b := Coalition.check_tax(c, id, changed[id])
			if b != "":
				blocks.append(Game.defs.tax_name(id) + ": " + b)
		var cap := FiscalRules.capital(c)
		_tax_effect.text = "Geplante Änderung. " + " ".join(notes) + "\nKosten: %d politisches Kapital (vorhanden: %d)." % [ceili(cost), int(cap)]
		if not blocks.is_empty():
			_tax_effect.text += "\n" + "\n".join(blocks)
		_tax_effect.add_theme_color_override("font_color", GameTheme.BAD if not blocks.is_empty() or cost > cap else GameTheme.MUTED)
		_apply_btn.disabled = not blocks.is_empty() or cost > cap


func _apply_taxes() -> void:
	var c := player()
	var ok := 0
	for id in _changed_taxes():
		if Game.issue(SetTaxCommand.new(c.id, id, _tax_sliders[id].value / 100.0)):
			ok += 1
	if ok > 0:
		EventBus.notification.emit(c.id, "Steueränderung beschlossen. Die Wirkung auf Konsum und Investitionen baut sich über Monate auf.", 0)
	refresh()


func category() -> String:
	return "Wirtschaft"
