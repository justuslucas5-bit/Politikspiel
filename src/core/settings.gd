extends Node
## Spieleinstellungen, gespeichert in user://settings.cfg. (Autoload "Settings")

const PATH := "user://settings.cfg"

var autosave_enabled: bool = true
var pause_on_warnings: bool = true
var ui_scale: float = 1.0
var music_volume: float = 0.6
var music_muted: bool = false
## Empfindlichkeit beim Scrollen (Mausrad, Trackpad) für Karte und Listen. 1 = Godot-Standard.
var scroll_sensitivity: float = 0.5
## Fernsehnachrichten bei wichtigen Ereignissen
const NEWS_VERSION := 2
var news_enabled: bool = true
var news_voice: bool = true   ## Sprecherin liest die Meldungen vor (Sprachausgabe des Systems)
var cabinet_enabled: bool = true   ## Minister melden sich mit Lob und Kritik
## zuletzt eingegebener Name und Anrede (Vorschlag für das nächste Spiel)
var player_name: String = ""
var player_gender: String = "m"


func _ready() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		autosave_enabled = cfg.get_value("game", "autosave", autosave_enabled)
		pause_on_warnings = cfg.get_value("game", "pause_on_warnings", pause_on_warnings)
		ui_scale = cfg.get_value("ui", "scale", ui_scale)
		music_volume = cfg.get_value("audio", "music_volume", music_volume)
		music_muted = cfg.get_value("audio", "music_muted", music_muted)
		scroll_sensitivity = cfg.get_value("input", "scroll_sensitivity", scroll_sensitivity)
		news_enabled = cfg.get_value("game", "news", news_enabled)
		news_voice = cfg.get_value("game", "news_voice", news_voice)
		cabinet_enabled = cfg.get_value("game", "cabinet", cabinet_enabled)
		# Neue Fassung der Nachrichten: einmal wieder einschalten, falls sie früher abgeschaltet wurden
		if cfg.get_value("game", "news_version", 0) < NEWS_VERSION:
			news_enabled = true
			news_voice = true
		player_name = cfg.get_value("player", "name", player_name)
		player_gender = cfg.get_value("player", "gender", player_gender)


func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("game", "autosave", autosave_enabled)
	cfg.set_value("game", "pause_on_warnings", pause_on_warnings)
	cfg.set_value("ui", "scale", ui_scale)
	cfg.set_value("audio", "music_volume", music_volume)
	cfg.set_value("audio", "music_muted", music_muted)
	cfg.set_value("input", "scroll_sensitivity", scroll_sensitivity)
	cfg.set_value("game", "news", news_enabled)
	cfg.set_value("game", "news_voice", news_voice)
	cfg.set_value("game", "cabinet", cabinet_enabled)
	cfg.set_value("game", "news_version", NEWS_VERSION)
	cfg.set_value("player", "name", player_name)
	cfg.set_value("player", "gender", player_gender)
	cfg.save(PATH)


## Dämpft Scrollen, bevor Karte und Listen das Ereignis bekommen. Gerade Trackpads (Mac) schicken
## sehr viele, schnelle Scroll-Ereignisse. Karte und Listen lesen den angepassten Wert.
func _input(event: InputEvent) -> void:
	if is_equal_approx(scroll_sensitivity, 1.0):
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT]:
			mb.factor = (mb.factor if mb.factor > 0.0 else 1.0) * scroll_sensitivity
	elif event is InputEventPanGesture:
		var pg := event as InputEventPanGesture
		pg.delta *= scroll_sensitivity
	elif event is InputEventMagnifyGesture:
		var mg := event as InputEventMagnifyGesture
		mg.factor = pow(mg.factor, scroll_sensitivity)
