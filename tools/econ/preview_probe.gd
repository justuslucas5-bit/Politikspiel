extends SceneTree
## Dauer und Ergebnis der Maßnahmen-Vorschau. Aufruf: godot --headless -s res://tools/econ/preview_probe.gd

func _init() -> void:
	var defs := Definitions.load_all()
	var sim := Simulation.new_game(defs, "DEU")
	sim.advance_days(40)
	var c := sim.state.country("DEU")
	var t0 := Time.get_ticks_msec()
	var p := PolicyPreview.new(defs, sim.state, "DEU", [SetTaxCommand.new("DEU", "vat", c.taxes["vat"] + 0.03)], "tax")
	var res := p.compute()
	print("Dauer %d ms" % (Time.get_ticks_msec() - t0))
	for i in res.size():
		var line: String = String(PolicyPreview.HORIZONS[i][1]) + ": "
		for k in res[i]:
			line += "%s %+.2f±%.2f  " % [k, res[i][k][0], res[i][k][1]]
		print(line)
	quit()
