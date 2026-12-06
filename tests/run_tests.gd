extends SceneTree
## Kleiner Testläufer ohne Zusatz-Plugin.
## Aufruf:  godot --headless -s res://tests/run_tests.gd
## Führt alle Funktionen test_* in den Dateien unter tests/unit und tests/simulation aus.

const DIRS := ["res://tests/unit", "res://tests/simulation"]

var failures := 0
var passed := 0


func _initialize() -> void:
	var only := OS.get_environment("TEST_FILTER")
	# Zuerst: lässt sich jedes Skript übersetzen? Sonst laufen Tests mit halbem Code "grün".
	for path in _scripts("res://src"):
		var s: Script = load(path)
		if s == null or not s.can_instantiate():
			failures += 1
			print("  FEHLER Skript lässt sich nicht übersetzen: %s" % path)
	for dir_path in DIRS:
		var dir := DirAccess.open(dir_path)
		if dir == null:
			continue
		var files := dir.get_files()
		files.sort()
		for file in files:
			if not file.ends_with(".gd"):
				continue
			var script: GDScript = load(dir_path + "/" + file)
			var obj: Object = script.new()
			for m in script.get_script_method_list():
				var name: String = m["name"]
				if not name.begins_with("test_"):
					continue
				if only != "" and not name.contains(only) and not file.contains(only):
					continue
				var start := Time.get_ticks_msec()
				var err: Variant = obj.call(name)
				var ms := Time.get_ticks_msec() - start
				if err is String and err == "":
					passed += 1
					print("  OK    %s.%s (%d ms)" % [file.get_basename(), name, ms])
				else:
					failures += 1
					var why: String = err if err is String else "Skriptfehler (siehe oben)"
					print("  FEHLER %s.%s: %s" % [file.get_basename(), name, why])
	print("\n%d bestanden, %d fehlgeschlagen" % [passed, failures])
	quit(1 if failures > 0 else 0)


func _scripts(path: String) -> Array:
	var out := []
	var dir := DirAccess.open(path)
	if dir == null:
		return out
	for f in dir.get_files():
		if f.ends_with(".gd"):
			out.append(path + "/" + f)
	for d in dir.get_directories():
		out.append_array(_scripts(path + "/" + d))
	return out

