class_name NewsVoice
extends Node
## Sprachausgabe der Nachrichtensprecherin.
## Auf dem Mac: neuronale Frauenstimme „Kerstin“ (frei lizenziert, siehe assets/voice/LIZENZEN.md).
## Das Sprachprogramm sherpa-onnx läuft als eigener Prozess in einem Hintergrund-Thread und schreibt
## eine WAV-Datei, die das Spiel abspielt. Startet das Programm nicht (anderes System, macOS-Sperre),
## liest die deutsche Systemstimme vor.

const VOICE_DIR := "res://assets/voice"
const BIN := VOICE_DIR + "/bin_macos/sherpa-onnx-offline-tts"
const MODEL := VOICE_DIR + "/kerstin/de_DE-kerstin-low.onnx"
const TOKENS := VOICE_DIR + "/kerstin/tokens.txt"
const DATA := VOICE_DIR + "/kerstin/espeak-ng-data"
const TEST_TEXT := "Guten Abend. Hier ist Mandat vierundzwanzig mit den Nachrichten."

## Bekannte weibliche deutsche Systemstimmen (Ersatz)
const FEMALE_HINTS := ["anna", "petra", "helena", "marlene", "vicki", "hedda", "katja", "female", "frau", "sandy", "shelley", "flo"]
const MALE_HINTS := ["markus", "yannick", "stefan", "hans", "male", "eddy", "reed", "rocko", "grandpa", "ralph"]

static var instance: NewsVoice

signal status_changed(text: String)

var kerstin_failed := false   ## nach einem Fehlschlag in dieser Sitzung die Systemstimme nehmen
var last_error := ""
var _player: AudioStreamPlayer
var _thread: Thread
var _job_id := 0           ## Nummer des Auftrags, der gerade gerechnet wird
var _want_id := 0          ## Nummer der Meldung, die gesprochen werden soll
var _want_text := ""
var _sys_voice := ""
var _sys_searched := false


func _init() -> void:
	instance = self
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_player = AudioStreamPlayer.new()
	_player.volume_db = 2.0
	add_child(_player)
	_prepare()


## Einmal je Spielstart, ohne Klick (Lucas' Wunsch): macOS markiert Dateien aus einem heruntergeladenen
## ZIP als „Quarantäne“ und würde das mitgelieferte Sprachprogramm sonst blockieren. Hier wird diese
## Markierung nur für den Ordner assets/voice entfernt und das Programm ausführbar gemacht.
static var _prepared := false

func _prepare() -> void:
	if _prepared or not kerstin_installed():
		return
	_prepared = true
	var out := []
	OS.execute("/usr/bin/xattr", PackedStringArray(["-dr", "com.apple.quarantine", ProjectSettings.globalize_path(VOICE_DIR)]), out, true)
	OS.execute("/bin/chmod", PackedStringArray(["+x", ProjectSettings.globalize_path(BIN)]), out, true)


func _exit_tree() -> void:
	if _thread and _thread.is_started():
		_thread.wait_to_finish()
	if instance == self:
		instance = null


static func kerstin_installed() -> bool:
	return OS.get_name() == "macOS" and FileAccess.file_exists(ProjectSettings.globalize_path(BIN))


## Liest den Text vor; bricht eine laufende Meldung ab.
func speak(text: String) -> void:
	stop()
	if not Settings.news_voice or text.strip_edges() == "":
		return
	_want_id += 1
	_want_text = text
	if kerstin_installed() and not kerstin_failed:
		_start_job()
	else:
		_system_speak(text)


func stop() -> void:
	_want_id += 1   # laufende Aufträge verfallen
	if _player:
		_player.stop()
	if _sys_voice != "":
		DisplayServer.tts_stop()
	Music.duck = false


func speaking() -> bool:
	if _player and _player.playing:
		return true
	if _thread and _thread.is_started() and _job_id == _want_id:
		return true   # rechnet noch
	return _sys_voice != "" and DisplayServer.tts_is_speaking()


# --- Kerstin (sherpa-onnx) ---------------------------------------------------

func _start_job() -> void:
	if _thread and _thread.is_started():
		return   # wenn der laufende Auftrag fertig ist, startet _process den gewünschten
	_job_id = _want_id
	_thread = Thread.new()
	_thread.start(_synthesize.bind(_want_text, _job_id))


## Läuft im Hintergrund-Thread
func _synthesize(text: String, id: int) -> Dictionary:
	var out := ProjectSettings.globalize_path("user://news_voice_%d.wav" % (id % 4))
	var bin := ProjectSettings.globalize_path(BIN)
	var args := PackedStringArray([
		"--vits-model=" + ProjectSettings.globalize_path(MODEL),
		"--vits-tokens=" + ProjectSettings.globalize_path(TOKENS),
		"--vits-data-dir=" + ProjectSettings.globalize_path(DATA),
		"--vits-length-scale=1.0",
		"--num-threads=2",
		"--output-filename=" + out,
		text,
	])
	var output := []
	var code := OS.execute(bin, args, output, true)
	var ok := code == 0 and FileAccess.file_exists(out)
	return {"id": id, "ok": ok, "path": out, "code": code, "log": "\n".join(output).right(600)}


func _process(_delta: float) -> void:
	if _thread and _thread.is_started() and not _thread.is_alive():
		var res: Dictionary = _thread.wait_to_finish()
		_thread = null
		if not bool(res["ok"]):
			kerstin_failed = true
			last_error = "Sprachprogramm startet nicht (Code %d). %s" % [int(res["code"]), String(res["log"])]
			push_warning("[Nachrichten] Stimme Kerstin: " + last_error)
			status_changed.emit(last_error)
			if int(res["id"]) == _want_id:
				_system_speak(_want_text)
		elif int(res["id"]) == _want_id:
			var stream := AudioStreamWAV.load_from_file(String(res["path"]))
			if stream:
				_player.stream = stream
				_player.play()
				Music.duck = true
				status_changed.emit("Stimme Kerstin funktioniert.")
		elif _want_text != "" and Settings.news_voice:
			_start_job()   # inzwischen wurde eine andere Meldung gewünscht
	if Music.duck and not _player.playing:
		Music.duck = false


## Mac-Sperre für das mitgelieferte Sprachprogramm aufheben (nur auf Knopfdruck des Spielers):
## Dateien aus dem Internet markiert macOS als „Quarantäne“ und blockiert dann den Start.
func unlock_and_test() -> void:
	if OS.get_name() != "macOS":
		status_changed.emit("Die Stimme Kerstin gibt es nur auf dem Mac. Hier liest die Systemstimme vor.")
		return
	var dir := ProjectSettings.globalize_path(VOICE_DIR)
	var out := []
	OS.execute("/usr/bin/xattr", PackedStringArray(["-dr", "com.apple.quarantine", dir]), out, true)
	OS.execute("/bin/chmod", PackedStringArray(["+x", ProjectSettings.globalize_path(BIN)]), out, true)
	kerstin_failed = false
	status_changed.emit("Freigegeben. Testansage läuft …")
	speak(TEST_TEXT)


# --- Systemstimme (Ersatz) ----------------------------------------------------

func _system_speak(text: String) -> void:
	var id := _system_voice()
	if id == "":
		return
	DisplayServer.tts_stop()
	DisplayServer.tts_speak(text, id, 80, 1.0, 1.0, 0, true)


func _system_voice() -> String:
	if _sys_searched:
		return _sys_voice
	_sys_searched = true
	if not ProjectSettings.get_setting("audio/general/text_to_speech", false):
		return ""
	var best_score := -1
	for v in DisplayServer.tts_get_voices():
		var lang := String(v.get("language", "")).to_lower()
		if not lang.begins_with("de"):
			continue
		var name := String(v.get("name", "")).to_lower()
		var score := 1
		for h in FEMALE_HINTS:
			if name.contains(h):
				score += 10
		for h in MALE_HINTS:
			if name.contains(h):
				score -= 5
		if "premium" in name or "enhanced" in name or "erweitert" in name:
			score += 3
		if score > best_score:
			best_score = score
			_sys_voice = String(v.get("id", ""))
	return _sys_voice
