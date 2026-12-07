extends SceneTree
## Prüft für mehrere Länder: 3 Jahre ohne Eingriff, welche Ministermeldungen und wie viel Krise?
## Aufruf: godot --headless -s res://tools/ui_check/cabinet_scan.gd

func _initialize() -> void:
	var defs := Definitions.load_all()
	for cid in ["FRA", "ITA", "GBR", "POL", "ESP", "USA", "JPN", "GRC"]:
		if not defs.countries.has(cid):
			continue
		var sim := Simulation.new_game(defs, cid)
		var topics := []
		for i in 36:
			sim.advance_days(30)
			var q: Array = sim.state.world.get("cabinet_queue", [])
			for it in q:
				topics.append(String(it["topic"]))
			q.clear()
			if sim.state.world.has("toppled"):
				break
		var st: Dictionary = sim.state.world["cabinet_talk"]
		print("%s: %s | Krise %.0f | gestürzt %s | Leben %.0f->%.0f | Schulden %.0f->%.0f | Defizit %.1f | Zust. %.0f" % [cid, topics, float(st["crisis"]),
			sim.state.world.has("toppled"), float(st["start"]["life"]), float(st["hist"][-1]["life"]),
			float(st["start"]["debt"]), float(st["hist"][-1]["debt"]), float(st["hist"][-1]["deficit"]), float(st["hist"][-1]["appr"])])
	quit()
