class_name PreviewBox
extends VBoxContainer
## Vorschau auf die Folgen einer geplanten Maßnahme: kurz-, mittel- und langfristig, mit Spannweite.
## Die Rechnung (zwei Simulationsläufe über fünf Jahre) läuft in einem eigenen Thread.
## Wer die Box nutzt, übergibt eine Funktion, die die geplanten Befehle liefert.

var _source: Callable          ## () -> Array von Befehlen (oder {"law": id, "level": n})
var _kind := "tax"
var _btn: Button
var _status: Label
var _grid: GridContainer
var _thread: Thread
var _preview: PolicyPreview
var _key := ""                 ## gesetzt: Rechnung wird geteilt und überlebt das Neuzeichnen der Oberfläche

## Geteilte Rechnungen: Schlüssel -> {"thread": Thread, "result": Array}. Das Fenster zeichnet sich
## jeden Monat neu; so wird eine laufende Rechnung nicht abgebrochen oder doppelt gestartet.
static var _jobs: Dictionary = {}
## Für automatische Oberflächentests abschaltbar
static var auto_enabled := true


func _init(source: Callable, kind: String = "tax") -> void:
	_source = source
	_kind = kind
	add_theme_constant_override("separation", 6)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	add_child(row)
	_btn = GameTheme.button("Folgen abschätzen", _start)
	_btn.tooltip_text = "Rechnet die nächsten fünf Jahre zweimal durch, mit und ohne diese Maßnahme, und vergleicht."
	row.add_child(_btn)
	_status = GameTheme.label("", 12, GameTheme.MUTED)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_status)
	_grid = GridContainer.new()
	_grid.columns = 4
	_grid.add_theme_constant_override("h_separation", 14)
	_grid.add_theme_constant_override("v_separation", 2)
	add_child(_grid)
	set_process(false)


## Geplante Maßnahme hat sich geändert: altes Ergebnis verwerfen
func invalidate(has_changes: bool) -> void:
	if _thread != null:
		return
	for ch in _grid.get_children():
		ch.queue_free()
	_btn.disabled = not has_changes
	_status.text = "" if has_changes else ""
	visible = has_changes


## Startet die Rechnung automatisch, geteilt unter einem Schlüssel (z. B. Vorlage + Monat)
func auto_start(key: String) -> void:
	_key = key
	if not auto_enabled:
		return
	if _jobs.has(key) and _jobs[key]["thread"] == null:
		_show(_jobs[key]["result"])
		return
	_btn.disabled = true
	_status.text = "Berechne die nächsten fünf Jahre …"
	if not _jobs.has(key):
		var cmds: Array = _source.call()
		var c := Game.state.player()
		if cmds.is_empty() or c == null:
			return
		var pv := PolicyPreview.new(Game.defs, Game.state, c.id, cmds, _kind)
		var th := Thread.new()
		th.start(pv.compute)
		_jobs[key] = {"thread": th, "result": [], "preview": pv}
		# alte, fertige Rechnungen aufräumen
		if _jobs.size() > 24:
			for k in _jobs.keys():
				if _jobs[k]["thread"] == null and k != key:
					_jobs.erase(k)
					if _jobs.size() <= 16:
						break
	set_process(true)


func _start() -> void:
	if _key != "":
		if _jobs.has(_key) and _jobs[_key]["thread"] == null:
			_jobs.erase(_key)
		auto_start(_key)
		return
	var cmds: Array = _source.call()
	var c := Game.state.player()
	if cmds.is_empty() or c == null or _thread != null:
		return
	_preview = PolicyPreview.new(Game.defs, Game.state, c.id, cmds, _kind)
	_thread = Thread.new()
	_thread.start(_preview.compute)
	_btn.disabled = true
	_status.text = "Berechne die nächsten fünf Jahre …"
	set_process(true)


func _process(_delta: float) -> void:
	if _key != "":
		if not _jobs.has(_key):
			set_process(false)
			return
		var job: Dictionary = _jobs[_key]
		if job["thread"] != null:
			if (job["thread"] as Thread).is_alive():
				return
			job["result"] = (job["thread"] as Thread).wait_to_finish()
			job["thread"] = null
		set_process(false)
		_btn.disabled = false
		_show(job["result"])
		return
	if _thread == null or _thread.is_alive():
		return
	var res: Array = _thread.wait_to_finish()
	_thread = null
	set_process(false)
	_btn.disabled = false
	_show(res)


func _exit_tree() -> void:
	if _thread != null:
		_thread.wait_to_finish()
		_thread = null


func _show(res: Array) -> void:
	for ch in _grid.get_children():
		ch.queue_free()
	_cell("Wirkung gegenüber „nichts tun“", GameTheme.ACCENT, false)
	for h in PolicyPreview.HORIZONS:
		var l := _cell(h[1], GameTheme.ACCENT, true)
		l.tooltip_text = h[2]
	for k in PolicyPreview.METRICS:
		var m: Array = PolicyPreview.METRICS[k]
		var n := _cell(m[0], GameTheme.MUTED, false)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for i in res.size():
			var d := float(res[i][k][0])
			var u := float(res[i][k][1])
			var dec := 2 if absf(d) < 1.0 else 1
			var txt := "0" if absf(d) < 0.005 else "%s ±%s %s" % [Fmt.signed(d, dec), Fmt.number(u, dec), m[1]]
			var col := GameTheme.TEXT
			if absf(d) >= 0.05:
				col = GameTheme.good_bad(d if m[2] else -d)
			var l := _cell(txt, col, true)
			l.tooltip_text = "Spannweite etwa %s bis %s %s" % [Fmt.signed(d - u, dec), Fmt.signed(d + u, dec), m[1]] if absf(d) >= 0.005 else "Keine messbare Wirkung"
			l.mouse_filter = Control.MOUSE_FILTER_PASS
	_status.text = "Modellrechnung, keine Prognose. Der Wert nach ± ist die geschätzte Unsicherheit; sie wächst mit dem Zeithorizont. Wahlen, Krisen und Entscheidungen anderer Länder können alles verändern."


func _cell(text: String, color: Color, right: bool) -> Label:
	var l := GameTheme.label(text, 13, color)
	if right:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		l.custom_minimum_size = Vector2(118, 0)
	_grid.add_child(l)
	return l
