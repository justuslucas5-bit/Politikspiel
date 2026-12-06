class_name TaxEditor
extends VBoxContainer
## Steuern und Freibeträge einstellen (im Haushaltsfenster). Zeigt je Steuer die Einnahmen und bei
## einer geplanten Änderung eine grobe Schätzung der Mehr- oder Mindereinnahmen im ersten Jahr.

var _sliders := {}       ## "t:<id>" oder "a:<id>" -> HSlider
var _values := {}
var _effect: Label
var _apply_btn: Button
var _bill_btn: Button
var _pkg_btn: Button
var _grid: GridContainer
var _preview: PreviewBox


func _init() -> void:
	add_theme_constant_override("separation", 8)
	var hint := GameTheme.label("Jede Steuer hat eine eigene Bemessungsgrundlage: Löhne, Gewinne, Konsum, Vermögen, Erbschaften oder Immobilien. Fahre über einen Namen für Details. Pro Quartal ist je Steuer eine Änderung in kleinen Schritten möglich; das kostet politisches Kapital.", 13, GameTheme.MUTED)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(hint)
	_grid = GridContainer.new()
	_grid.columns = 4
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 4)
	add_child(_grid)
	for h in ["Steuer", "", "Satz", "Einnahmen/Jahr"]:
		var l := GameTheme.label(h, 12, GameTheme.ACCENT)
		if h != "Steuer":
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_grid.add_child(l)
	for tax in Game.defs.taxes:
		_row("t:" + String(tax["id"]), tax["name"], tax["hint"], float(tax["min"]) * 100.0, float(tax["max"]) * 100.0)
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 6)
	add_child(sp)
	add_child(GameTheme.heading("Freibeträge"))
	_grid = GridContainer.new()
	_grid.columns = 4
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 4)
	add_child(_grid)
	for a in Game.defs.allowances:
		_row("a:" + String(a["id"]), a["name"], a["hint"], float(a["min"]), float(a["max"]))
	_effect = GameTheme.label("", 13, GameTheme.MUTED)
	_effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_effect)
	_preview = PreviewBox.new(_planned, "tax")
	add_child(_preview)
	var btns := HBoxContainer.new()
	add_child(btns)
	_apply_btn = GameTheme.primary("Steuern beschließen", _apply)
	_apply_btn.tooltip_text = "Kleine Schritte setzt die Regierung direkt um; große Reformen (neue Steuer, großer Sprung) stimmt das Parlament sofort ab."
	btns.add_child(_apply_btn)
	_bill_btn = GameTheme.button("Als Vorlage ins Parlament", _as_bill)
	_bill_btn.tooltip_text = "Steuersätze als Gesetzesvorlage einbringen: Beratung bis zum Folgemonat, Verhandlungen und Zugeständnisse möglich (Politik > Parlament)."
	btns.add_child(_bill_btn)
	_pkg_btn = GameTheme.button("Zum Reformpaket", _to_package)
	_pkg_btn.tooltip_text = "Steuersätze in das Reformpaket übernehmen (Politik > Ministerien), zusammen mit Gesetzen und Sozialleistungen."
	btns.add_child(_pkg_btn)
	btns.add_child(GameTheme.button("Zurücksetzen", reset))


func _row(key: String, name: String, hint: String, lo: float, hi: float) -> void:
	var n := GameTheme.label(name, 14)
	n.custom_minimum_size = Vector2(210, 0)
	n.tooltip_text = hint
	n.mouse_filter = Control.MOUSE_FILTER_PASS
	_grid.add_child(n)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = 0.0
	s.custom_minimum_size = Vector2(150, 20)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.value_changed.connect(func(_v): _update())
	_grid.add_child(s)
	var v := GameTheme.label("", 14)
	v.custom_minimum_size = Vector2(95, 0)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_grid.add_child(v)
	var r := GameTheme.label("", 14, GameTheme.MUTED)
	r.custom_minimum_size = Vector2(110, 0)
	r.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_grid.add_child(r)
	_sliders[key] = s
	_values[key] = [v, r]


func _player() -> CountryState:
	return Game.state.player() if Game.state != null else null


## Gesetzter Wert (Satz als Anteil bzw. Freibetrag in €)
func _current(c: CountryState, key: String) -> float:
	var id := key.substr(2)
	return float(c.taxes.get(id, 0.0)) if key.begins_with("t:") else float(c.allowances.get(id, 0.0))


func _slider_value(key: String) -> float:
	var v: float = _sliders[key].value
	return v / 100.0 if key.begins_with("t:") else v


func reset() -> void:
	var c := _player()
	if c == null:
		return
	for key in _sliders:
		var id: String = key.substr(2)
		var s: HSlider = _sliders[key]
		if key.begins_with("t:"):
			var r := FiscalRules.tax_range(Game.defs, c, id)
			var wait := FiscalRules.cooldown_left(Game.state, c, "tax_" + id)
			s.editable = wait == 0
			s.min_value = r.x * 100.0
			s.max_value = r.y * 100.0
			s.step = FiscalRules.tax_step(Game.defs, id) * 100.0 / 10.0
			s.set_value_no_signal(float(c.taxes[id]) * 100.0)
			s.tooltip_text = ("Gerade geändert: wieder änderbar in %d Monat(en)" % wait) if wait > 0 else \
				"Pro Beschluss höchstens ±%s Prozentpunkte" % Fmt.number(FiscalRules.tax_step(Game.defs, id) * 100.0, int(Game.defs.tax_index[id].get("decimals", 0)) + 1)
		else:
			var a: Dictionary = Game.defs.allowance_index[id]
			var r := FiscalRules.allowance_range(Game.defs, c, id)
			var wait := FiscalRules.cooldown_left(Game.state, c, "allow_" + id)
			s.editable = wait == 0
			s.min_value = r.x
			s.max_value = r.y
			s.step = float(a["step"])
			s.set_value_no_signal(float(c.allowances.get(id, 0.0)))
			s.tooltip_text = ("Gerade geändert: wieder änderbar in %d Monat(en)" % wait) if wait > 0 else \
				"Pro Beschluss höchstens ±%s €" % Fmt.number(float(a["step"]) * 3.0, 0)
	_update()


func _changed() -> Dictionary:
	var c := _player()
	var out := {}
	for key in _sliders:
		var v := _slider_value(key)
		var cur := _current(c, key)
		if absf(v - cur) > (0.5 if key.begins_with("a:") else 0.00001):
			out[key] = v
	return out


## Grobe Schätzung der Einnahmen bei neuem Wert (ohne Folgewirkungen auf Wachstum und Konsum)
func _estimate(c: CountryState, key: String, v: float) -> float:
	var id := key.substr(2)
	if key.begins_with("a:"):
		var old := float(c.allowances.get(id, 0.0))
		c.allowances[id] = v
		var after := TaxBases.revenues(c, c.gdp)
		var relief := TaxBases.income_relief(c)
		c.allowances[id] = old
		var before := TaxBases.revenues(c, c.gdp)
		if id == "income":
			return -(relief - TaxBases.income_relief(c))
		return float(after[id]) - float(before[id])
	if id in TaxBases.IDS:
		var old := float(c.taxes[id])
		var before := float(TaxBases.revenues(c, c.gdp)[id])
		c.taxes[id] = v
		var after := float(TaxBases.revenues(c, c.gdp)[id])
		c.taxes[id] = old
		if old <= 0.0 and v > 0.0 and after <= 0.0:
			return 0.0
		return after - before
	var old := float(c.taxes[id])
	var rev := float(c.revenue.get(id, 0.0))
	if old <= 0.0:
		return 0.0
	return rev * (v / old - 1.0)


func _fmt(key: String, v: float) -> String:
	if key.begins_with("a:"):
		return Fmt.number(v, 0) + " €"
	return Fmt.pct(v * 100.0, int(Game.defs.tax_index[key.substr(2)].get("decimals", 0)))


func _update() -> void:
	var c := _player()
	if c == null:
		return
	for key in _sliders:
		var v := _slider_value(key)
		var cur := _current(c, key)
		var lbl: Label = _values[key][0]
		lbl.text = _fmt(key, v)
		lbl.add_theme_color_override("font_color", GameTheme.ACCENT if absf(v - cur) > (0.5 if key.begins_with("a:") else 0.00001) else GameTheme.TEXT)
		var rl: Label = _values[key][1]
		if key.begins_with("t:"):
			rl.text = Fmt.bn(float(c.revenue.get(key.substr(2), 0.0)))
		elif key == "a:income":
			rl.text = "−" + Fmt.bn(maxf(0.0, TaxBases.income_relief(c))) if TaxBases.income_relief(c) > 0.5 else ""
		else:
			rl.text = ""
	var changed := _changed()
	_apply_btn.disabled = changed.is_empty()
	var tax_changed := false
	for k in changed:
		if String(k).begins_with("t:"):
			tax_changed = true
	if _bill_btn != null:
		_bill_btn.disabled = not tax_changed
		_pkg_btn.disabled = not tax_changed
	_preview.invalidate(not changed.is_empty())
	if changed.is_empty():
		_effect.text = "Steuereinnahmen gesamt: %s pro Jahr (%s des BIP)." % [Fmt.bn(c.total_revenue), Fmt.pct(c.total_revenue / c.gdp * 100.0)]
		_effect.add_theme_color_override("font_color", GameTheme.MUTED)
		return
	var delta := 0.0
	var cost := 0.0
	var blocks := []
	var notes := []
	for key in changed:
		var id: String = key.substr(2)
		var v: float = changed[key]
		delta += _estimate(c, key, v)
		if key.begins_with("t:"):
			cost += FiscalRules.tax_cost(c, id, v, Game.defs)
			var ct := Coalition.conflict_text(c, Coalition.tax_conflicts(c, id, v))
			if ct != "":
				blocks.append(Game.defs.tax_name(id) + ": " + ct)
			var vt := Parliament.tax_forecast(Game.defs, c, id, v)
			if vt != "":
				blocks.append(Game.defs.tax_name(id) + ": " + vt)
			var up := v > float(c.taxes[id])
			match id:
				"corporate", "trade":
					if up: notes.append("Höhere Unternehmenssteuern senken über die Jahre die Investitionen.")
				"vat":
					if up: notes.append("Eine höhere Mehrwertsteuer erhöht die Preise in den nächsten Monaten.")
				"income":
					if up: notes.append("Weniger Nettoeinkommen dämpft den Konsum.")
				"wealth":
					if up: notes.append("Die Vermögensteuer trifft fast nur die reichsten 20 %; ein Teil des Kapitals weicht aus, Investitionen sinken.")
				"property":
					if up: notes.append("Die Grundsteuer wird zur Hälfte über die Mieten weitergegeben.")
		else:
			cost += FiscalRules.allowance_cost(Game.defs, c, id, v)
			if id == "income" and v > float(c.allowances[id]):
				notes.append("Ein höherer Grundfreibetrag entlastet kleine und mittlere Einkommen am stärksten.")
	var cap := FiscalRules.capital(c)
	_effect.text = "Geplante Änderung: etwa %s%s pro Jahr an Einnahmen (Schätzung ohne Folgewirkungen). %s\nKosten: %d politisches Kapital (vorhanden: %d)." % [
		"+" if delta >= 0.0 else "−", Fmt.bn(absf(delta)), " ".join(notes), ceili(cost), int(cap)]
	if not blocks.is_empty():
		_effect.text += "\n" + "\n".join(blocks)
	_effect.add_theme_color_override("font_color", GameTheme.BAD if cost > cap else (GameTheme.GOLD if not blocks.is_empty() else GameTheme.MUTED))
	_apply_btn.disabled = cost > cap


## Geplante Änderungen als Befehle (für die Vorschau)
func _planned() -> Array:
	var c := _player()
	var out := []
	for key in _changed():
		var id: String = key.substr(2)
		var v := _slider_value(key)
		out.append(SetTaxCommand.new(c.id, id, v) if key.begins_with("t:") else SetAllowanceCommand.new(c.id, id, v))
	return out


func _apply() -> void:
	var c := _player()
	var ok := 0
	for key in _changed():
		var id: String = key.substr(2)
		var v := _slider_value(key)
		var cmd: Command = SetTaxCommand.new(c.id, id, v) if key.begins_with("t:") else SetAllowanceCommand.new(c.id, id, v)
		if Game.issue(cmd):
			ok += 1
	if ok > 0:
		EventBus.notification.emit(c.id, "Steueränderung beschlossen. Die Wirkung auf Konsum und Investitionen baut sich über Monate auf.", 0)
	reset()


## Geänderte Steuersätze als Vorlagen-Änderungen
func _tax_items() -> Array:
	var out := []
	for key in _changed():
		if String(key).begins_with("t:"):
			out.append({"type": "tax", "tax": String(key).substr(2), "value": _slider_value(key)})
	return out


func _as_bill() -> void:
	var c := _player()
	var items := _tax_items()
	if items.is_empty():
		return
	var title := "Steuerreform" if items.size() > 1 else ""
	if Game.issue(IntroduceBillCommand.new(c.id, items, title)):
		reset()


func _to_package() -> void:
	for it in _tax_items():
		Legislation.add_to_draft(it)
	EventBus.notification.emit(_player().id, "Steuersätze im Reformpaket (Politik > Ministerien).", 0)
	reset()
