extends Node
## Spieleinstellungen, gespeichert in user://settings.cfg. (Autoload "Settings")

const PATH := "user://settings.cfg"

var autosave_enabled: bool = true
var pause_on_warnings: bool = true
var ui_scale: float = 1.0
var music_volume: float = 0.6
var music_muted: bool = false


func _ready() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		autosave_enabled = cfg.get_value("game", "autosave", autosave_enabled)
		pause_on_warnings = cfg.get_value("game", "pause_on_warnings", pause_on_warnings)
		ui_scale = cfg.get_value("ui", "scale", ui_scale)
		music_volume = cfg.get_value("audio", "music_volume", music_volume)
		music_muted = cfg.get_value("audio", "music_muted", music_muted)


func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("game", "autosave", autosave_enabled)
	cfg.set_value("game", "pause_on_warnings", pause_on_warnings)
	cfg.set_value("ui", "scale", ui_scale)
	cfg.set_value("audio", "music_volume", music_volume)
	cfg.set_value("audio", "music_muted", music_muted)
	cfg.save(PATH)
