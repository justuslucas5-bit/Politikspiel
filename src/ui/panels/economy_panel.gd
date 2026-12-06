class_name EconomyPanel
extends SidePanel
## Wirtschafts-Dashboard mit Reitern: Überblick (Kennzahlen, Verlauf, Steuern), Branchen, Arbeitsmarkt,
## Preise und Haushalte, internationaler Vergleich. Alle Werte stammen aus der Simulation.

const TABS := [["overview", "Überblick"], ["sectors", "Branchen"], ["labor", "Arbeit"], ["prices", "Preise"], ["compare", "Vergleich"]]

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
var _tab := "overview"
var _tab_buttons := {}
var _pages := {}
var _sub_chart: LineChart
var _sub_chart_key := ""


func _init() -> void:
	super("Wirtschaft")
	custom_minimum_size = Vector2(660, 0)
	var seg := HBoxContainer.new()
	seg.add_theme_constant_override("separation", 4)
	content.add_child(seg)
	for t in TABS:
		var b := GameTheme.button(t[1], _set_tab.bind(t[0]), "FlatButton")
		b.toggle_mode = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		seg.add_child(b)
		_tab_buttons[t[0]] = b
	var root := content
	for t in TABS:
		var page := VBoxContainer.new()
		page.add_theme_constant_override("separation", 8)
		page.visible = t[0] == "overview"
		root.add_child(page)
		_pages[t[0]] = page
	# Überblick einmal aufbauen (die Hilfsfunktionen der Basisklasse schreiben in "content")
	content = _pages["overview"]
	_build_overview()
	content = root


func _build_overview() -> void:
	var grid := add_grid()
	for row in [
		["gdp", "BIP (nominal)", "Wert aller Güter und Dienstleistungen eines Jahres in heutigen Preisen"],
		["gdp_real", "BIP (real, Preise 2025)", "Wirtschaftsleistung ohne Preissteigerung"],
		["gdp_pc", "BIP pro Kopf", "Durchschnittlicher Wohlstand je Einwohner"],
		["growth", "Wachstum", "Reales Wachstum gegenüber dem Vorjahresmonat"],
		["inflation", "Inflation", "Preisanstieg gegenüber dem Vorjahresmonat"],
		["unemployment", "Arbeitslosigkeit", "Anteil der Erwerbspersonen ohne Arbeit"],
		["policy_rate", "Leitzins", "Zins der Zentralbank. Sie reagiert auf Inflation und Konjunktur."],
		["bond_yield", "Zins auf Staatsanleihen", "Was der Staat für neue Schulden zahlen muss"],
		["rating", "Bonität", "Wie Ratingagenturen die Kreditwürdigkeit des Staates einschätzen (AAA = beste Note). Hängt ab von Schulden, Defizit, Zinslast, Wachstum, Inflation und Vertrauen. Unter BBB- gilt ein Staat als riskant, unter CCC verliert er den Zugang zu den Finanzmärkten."],
		["access", "Finanzmärkte", "Kann der Staat sich Geld leihen? Ohne Marktzugang müssen Ausgaben zwangsweise gekürzt werden (Euro-Länder) oder die Zentralbank druckt Geld (eigene Währung)."],
		["productivity", "Produktivität", "Wirtschaftsleistung je Erwerbstätigem (Preise 2025) und Veränderung zum Vorjahr"],
		["consumption", "Privater Konsum", "Ausgaben der Haushalte"],
		["government", "Staatskonsum", "Käufe des Staates (Personal, Sachmittel, Investitionen)"],
		["investment", "Investitionen", "Investitionen der Unternehmen (Betrag und Anteil am BIP)"],
		["exports", "Exporte", "Summe der Exporte aller Branchen"],
		["imports", "Importe", ""],
		["trade", "Handelsbilanz", "Exporte minus Importe"],
		["consumer_climate", "Konsumklima", "Stimmung der Verbraucher (100 = normal): Vertrauen, reale Einkommen, Jobsorgen, Inflation"],
		["investment_climate", "Investitionsklima", "Stimmung der Unternehmen (100 = normal): Vertrauen, Gewinnmargen, Zinsen, Unternehmensteuern"],
		["competitiveness", "Wettbewerbsfähigkeit", "100 = wie 2025. Lohnstückkosten und Preise im Vergleich zum Ausland, Energiekosten, Institutionen"],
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

	_on_chart("growth")


func refresh() -> void:
	var c := player()
	if c == null:
		return
	set_title("Wirtschaft · " + c.name)
	for k in _tab_buttons:
		_tab_buttons[k].set_pressed_no_signal(k == _tab)
	match _tab:
		"sectors": _build_sectors(c)
		"labor": _build_labor(c)
		"prices": _build_prices(c)
		"compare": _build_compare(c)
	if _tab != "overview":
		return
	var ind := c.indicators
	_kpi["gdp"].text = Fmt.bn(c.gdp)
	_kpi["gdp_real"].text = Fmt.bn(c.gdp_real)
	_kpi["productivity"].text = "%s €  (%s)" % [Fmt.number(float(ind.get("productivity", 0.0)), 0), Fmt.pct(float(ind.get("productivity_growth", 0.0)))]
	_kpi["consumption"].text = "%s  (%s)" % [Fmt.bn(c.consumption), Fmt.pct(c.consumption / c.gdp * 100.0, 0)]
	_kpi["government"].text = "%s  (%s)" % [Fmt.bn(c.government), Fmt.pct(c.government / c.gdp * 100.0, 0)]
	_kpi["exports"].text = "%s  (%s)" % [Fmt.bn(c.exports), Fmt.pct(c.exports / c.gdp * 100.0, 0)]
	_kpi["imports"].text = "%s  (%s)" % [Fmt.bn(c.imports), Fmt.pct(c.imports / c.gdp * 100.0, 0)]
	for key in ["consumer_climate", "investment_climate", "competitiveness"]:
		var v := float(ind.get(key, 100.0))
		_set_kpi(key, Fmt.number(v, 0), GameTheme.GOOD if v >= 105.0 else (GameTheme.BAD if v <= 90.0 else GameTheme.TEXT), _kpi[key].tooltip_text)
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
	_set_kpi("investment", "%s  (%s)" % [Fmt.bn(c.investment), Fmt.pct(c.investment / c.gdp * 100.0)], GameTheme.TEXT,
		Fmt.causes("Investitionen: Abweichung vom Normalniveau", c.explain.get("investment", []), "Prozent"))
	var trade := c.exports - c.imports
	_set_kpi("trade", Fmt.bn(trade), GameTheme.good_bad(trade),
		"Exporte %s\nImporte %s" % [Fmt.bn(c.exports), Fmt.bn(c.imports)])
	_kpi["confidence"].text = Fmt.number(c.confidence * 100.0, 0)
	_kpi["output_gap"].text = Fmt.pct(c.output_gap() * 100.0 + 100.0, 1)
	_refresh_chart()
	_reset_taxes()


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


func _set_tab(t: String) -> void:
	_tab = t
	for k in _pages:
		_pages[k].visible = k == t
	refresh()


func _clear(page: String) -> VBoxContainer:
	var p: VBoxContainer = _pages[page]
	for ch in p.get_children():
		ch.queue_free()
	return p


func _grid(parent: Control, cols: int) -> GridContainer:
	var g := GridContainer.new()
	g.columns = cols
	g.add_theme_constant_override("h_separation", 14)
	g.add_theme_constant_override("v_separation", 3)
	parent.add_child(g)
	return g


func _cell(g: Control, text: String, color: Color = GameTheme.TEXT, right: bool = true, tip: String = "", size: int = 13) -> Label:
	var l := GameTheme.label(text, size, color)
	if right:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if tip != "":
		l.tooltip_text = tip
		l.mouse_filter = Control.MOUSE_FILTER_PASS
	g.add_child(l)
	return l


func _kv(g: GridContainer, name: String, value: String, tip: String = "", color: Color = GameTheme.TEXT) -> void:
	var n := _cell(g, name, GameTheme.MUTED, false, tip, 14)
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cell(g, value, color, true, tip, 15)


func _heading(p: Control, t: String) -> void:
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 4)
	p.add_child(sp)
	p.add_child(GameTheme.heading(t))


func _chart_in(p: Control, c: CountryState, keys: Array) -> void:
	var bar := HBoxContainer.new()
	p.add_child(bar)
	if _sub_chart_key == "" or not keys.any(func(k): return k[0] == _sub_chart_key):
		_sub_chart_key = keys[0][0]
	var chart := LineChart.new()
	chart.custom_minimum_size = Vector2(520, 160)
	for k in keys:
		var b := GameTheme.button(k[2], func(): _sub_chart_key = k[0]; refresh())
		b.toggle_mode = true
		b.set_pressed_no_signal(k[0] == _sub_chart_key)
		b.add_theme_font_size_override("font_size", 12)
		bar.add_child(b)
		if k[0] == _sub_chart_key:
			chart.set_data(c.history.get(k[0], []), k[1], k[3], Game.state.date.month_index() - 1)
	p.add_child(chart)


# --- Branchen -------------------------------------------------------------

func _build_sectors(c: CountryState) -> void:
	var p := _clear("sectors")
	var hint := GameTheme.label("16 Branchen, verbunden über Lieferketten: Was eine Branche weniger verkauft, fehlt auch ihren Zulieferern. Fahre über eine Zeile für Details.", 13, GameTheme.MUTED)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	p.add_child(hint)
	var g := _grid(p, 6)
	for h in ["Branche", "Anteil BIP", "Wachstum", "Beschäftigte", "Exporte", "Marge"]:
		_cell(g, h, GameTheme.ACCENT, h != "Branche", "", 12)
	var rows := []
	for s in Game.defs.sectors:
		rows.append(s)
	rows.sort_custom(func(a, b): return float(c.sectors[a["id"]]["share"]) > float(c.sectors[b["id"]]["share"]))
	var total_emp := float(c.indicators.get("employed", 1.0))
	for s in rows:
		var r: Dictionary = c.sectors[s["id"]]
		var growth := float(r["growth"])
		var margin := float(r["margin"]) * 100.0
		var m0 := float(r["margin0"]) * 100.0
		var tip := "%s\nWertschöpfung %s, Produktionswert %s\nBeschäftigte %s Mio. (%s aller Erwerbstätigen)\nExporte %s, Importe %s\nGewinne %s (Marge %s, Normalniveau %s)\nInvestitionen %s\nUnternehmen etwa %s, Insolvenzquote %s pro Jahr\nWichtigste Zulieferer: %s" % [
			s["name"], Fmt.bn(float(r["va"])), Fmt.bn(float(r["output"])), Fmt.number(float(r["employment"]), 2),
			Fmt.pct(float(r["employment"]) / total_emp * 100.0), Fmt.bn(float(r["exports"])), Fmt.bn(float(r["imports"])),
			Fmt.bn(float(r["profits"])), Fmt.pct(margin), Fmt.pct(m0), Fmt.bn(float(r["investment"])),
			Fmt.number(float(r.get("firms", 0.0)), 0), Fmt.pct(float(r["insolvency_rate"]), 2), _suppliers(s)]
		var n := _cell(g, s["name"], GameTheme.TEXT, false, tip)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_cell(g, Fmt.pct(float(r["share"])), GameTheme.TEXT, true, tip)
		_cell(g, Fmt.signed(growth) + " %", GameTheme.good_bad(growth) if absf(growth) > 0.5 else GameTheme.TEXT, true, tip)
		_cell(g, Fmt.number(float(r["employment"]), 2) + " Mio.", GameTheme.TEXT, true, tip)
		_cell(g, Fmt.bn(float(r["exports"])), GameTheme.TEXT, true, tip)
		_cell(g, Fmt.pct(margin), GameTheme.BAD if margin < m0 * 0.8 else GameTheme.TEXT, true, tip)
	_heading(p, "Unternehmen")
	var g2 := _grid(p, 2)
	var ind := c.indicators
	_kv(g2, "Unternehmen", Fmt.number(float(ind.get("firms", 0.0)), 0))
	_kv(g2, "Insolvenzen pro Jahr", Fmt.number(float(ind.get("insolvencies", 0.0)), 0),
		"Steigen bei sinkenden Gewinnmargen, plötzlichen Umsatzeinbrüchen und hohen Zinsen")
	_kv(g2, "Gründungen pro Jahr", Fmt.number(float(ind.get("startups", 0.0)), 0), "Folgen dem Investitionsklima und dem Bürokratieaufwand")
	_chart_in(p, c, [["insolvencies", "Insolvenzen pro Jahr", "Insolvenzen", ""], ["investment_climate", "Investitionsklima (100 = normal)", "Investitionsklima", ""]])


func _suppliers(s: Dictionary) -> String:
	var inp: Dictionary = s["inputs"]
	var keys := inp.keys()
	keys.sort_custom(func(a, b): return float(inp[a]) > float(inp[b]))
	var names := []
	for k in keys.slice(0, 3):
		for d in Game.defs.sectors:
			if d["id"] == k:
				names.append(d["name"])
	return ", ".join(names)


# --- Arbeitsmarkt ---------------------------------------------------------

func _build_labor(c: CountryState) -> void:
	var p := _clear("labor")
	var ind := c.indicators
	var g := _grid(p, 2)
	_kv(g, "Arbeitslosenquote", Fmt.pct(c.unemployment), "davon strukturell %s, konjunkturell %s" % [Fmt.pct(c.natural_unemployment), Fmt.pct(c.unemployment - c.natural_unemployment)],
		GameTheme.BAD if c.unemployment > 10.0 else GameTheme.TEXT)
	_kv(g, "Erwerbstätigenquote (15–64)", Fmt.pct(float(ind.get("employment_rate", 0.0))))
	_kv(g, "Erwerbstätige", Fmt.number(float(ind.get("employed", 0.0)), 1) + " Mio.")
	_kv(g, "Durchschnittslohn (brutto)", Fmt.number(float(ind.get("avg_wage", 0.0)), 0) + " €/Monat")
	var rw := float(ind.get("real_wage_growth", 0.0))
	_kv(g, "Reallöhne zum Vorjahr", Fmt.signed(rw) + " %", "Löhne je Beschäftigtem abzüglich Verbraucherpreise", GameTheme.good_bad(rw))
	_kv(g, "Jugendarbeitslosigkeit (15–24)", Fmt.pct(float(ind.get("youth_unemployment", 0.0))))
	var sh := float(ind.get("shortage", 50.0))
	_kv(g, "Fachkräftemangel", "%s / 100" % Fmt.number(sh, 0), "50 = wie 2025. Steigt bei engem Arbeitsmarkt und Übernachfrage, sinkt mit besserer Bildung und Zuwanderung von Fachkräften. Hoher Mangel bremst das Wachstum.",
		GameTheme.BAD if sh > 70.0 else GameTheme.TEXT)
	_kv(g, "Produktivität je Erwerbstätigem", Fmt.number(float(ind.get("productivity", 0.0)), 0) + " €")
	_chart_in(p, c, [["unemployment", "Arbeitslosenquote", "Arbeitslosigkeit", "%"], ["employment_rate", "Erwerbstätigenquote", "Erwerbsquote", "%"],
		["youth_unemployment", "Jugendarbeitslosigkeit", "Jugend", "%"], ["real_wage_growth", "Reallöhne zum Vorjahr", "Reallöhne", "%"]])


# --- Preise und Haushalte -------------------------------------------------

func _build_prices(c: CountryState) -> void:
	var p := _clear("prices")
	var inf: Dictionary = c.prices.get("inflation", {})
	var g := _grid(p, 2)
	_kv(g, "Verbraucherpreise (Inflation)", Fmt.pct(c.inflation), "Warenkorb: Energie 10 %, Lebensmittel 12 %, Wohnen 22 %, übrige Güter 56 %",
		GameTheme.BAD if c.inflation > 4.0 else GameTheme.TEXT)
	_kv(g, "Kerninflation", Fmt.pct(float(inf.get("core", 0.0))), "Ohne Energie, Lebensmittel und Mieten")
	_kv(g, "Energiepreise", Fmt.signed(float(inf.get("energy", 0.0))) + " %", "Weltmarktpreis (Index %s) und Energiesteuer" % Fmt.number(float(Game.state.world.get("energy_price", 1.0)) * 100.0, 0))
	_kv(g, "Lebensmittelpreise", Fmt.signed(float(inf.get("food", 0.0))) + " %")
	_kv(g, "Mieten", Fmt.signed(float(inf.get("rent", 0.0))) + " %", "Steigen, wenn reale Einkommen schneller wachsen als gebaut wird")
	_kv(g, "Verbraucherpreisindex (2025 = 100)", Fmt.number(float(c.prices.get("cpi", 1.0)) * 100.0, 1))
	_chart_in(p, c, [["inflation", "Inflation", "Inflation", "%"], ["core_inflation", "Kerninflation", "Kern", "%"],
		["energy_inflation", "Energiepreise zum Vorjahr", "Energie", "%"], ["rent_inflation", "Mieten zum Vorjahr", "Mieten", "%"]])
	_heading(p, "Haushalte nach Einkommen")
	var hh: Array = c.indicators.get("households", [])
	var t := _grid(p, 4)
	for h in ["Gruppe (je 20 %)", "Netto je Haushalt", "Sparquote", "eigene Inflation"]:
		_cell(t, h, GameTheme.ACCENT, h != "Gruppe (je 20 %)", "", 12)
	for row in hh:
		var n := _cell(t, row["name"], GameTheme.TEXT, false)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_cell(t, Fmt.number(float(row["income_month"]), 0) + " €/Monat")
		_cell(t, Fmt.pct(float(row["saving_rate"])))
		_cell(t, Fmt.pct(float(row["inflation"])), GameTheme.BAD if float(row["inflation"]) > c.inflation + 0.5 else GameTheme.TEXT)
	var g2 := _grid(p, 2)
	_kv(g2, "Sparquote insgesamt", Fmt.pct(float(c.indicators.get("saving_rate", 0.0))))
	_kv(g2, "Einkommen oberste / unterste 20 %", Fmt.number(float(c.indicators.get("s80s20", 0.0)), 1) + "-fach")
	_kv(g2, "Gini-Koeffizient (Bevölkerungsgruppen)", Fmt.number(c.gini, 2))


# --- Internationaler Vergleich --------------------------------------------

func _build_compare(c: CountryState) -> void:
	var p := _clear("compare")
	var g := _grid(p, 8)
	for h in ["Land", "BIP/Kopf", "Wachstum", "Inflation", "Arbeitslos", "Schulden", "Bonität", "Wettbew."]:
		_cell(g, h, GameTheme.ACCENT, h != "Land", "", 12)
	var ids := Game.state.countries.keys()
	ids.sort_custom(func(a, b): return Game.state.country(a).gdp_per_capita() > Game.state.country(b).gdp_per_capita())
	for id in ids:
		var o := Game.state.country(id)
		var col := GameTheme.ACCENT if id == c.id else GameTheme.TEXT
		var n := _cell(g, o.name, col, false)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_cell(g, Fmt.number(o.gdp_per_capita(), 0) + " €", col)
		_cell(g, Fmt.pct(o.growth), col)
		_cell(g, Fmt.pct(o.inflation), col)
		_cell(g, Fmt.pct(o.unemployment), col)
		_cell(g, Fmt.pct(o.debt_ratio() * 100.0, 0), col)
		_cell(g, FinanceSystem.rating(o), col)
		_cell(g, Fmt.number(float(o.indicators.get("competitiveness", 100.0)), 0), col)
