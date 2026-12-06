extends Node
## Spieleinstellungen, gespeichert in user://settings.cfg. (Autoload "Settings")

const PATH := "user://settings.cfg"

var autosave_enabled: bool = true
var pause_on_warnings: bool = true
var ui_scale: float = 1.0


func _ready() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		autosave_enabled = cfg.get_value("game", "autosave", autosave_enabled)
		pause_on_warnings = cfg.get_value("game", "pause_on_warnings", pause_on_warnings)
		ui_scale = cfg.get_value("ui", "scale", ui_scale)


func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("game", "autosave", autosave_enabled)
	cfg.set_value("game", "pause_on_warnings", pause_on_warnings)
	cfg.set_value("ui", "scale", ui_scale)
	cfg.save(PATH)
