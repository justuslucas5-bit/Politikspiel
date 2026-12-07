class_name NewsVoice
extends Node
## Sprachausgabe der Nachrichtensprecherin.
## Auf Mac und Windows: neuronale Frauenstimme „Kerstin“ (frei lizenziert, siehe assets/voice/LIZENZEN.md).
## Das Sprachprogramm sherpa-onnx läuft als eigener Prozess in einem Hintergrund-Thread und schreibt
## eine WAV-Datei, die das Spiel abspielt. Startet das Programm nicht (anderes System, macOS-Sperre),
## liest die deutsche Systemstimme vor.
##
## Im Editor liegt alles unter res://assets/voice. In der fertigen App (Export) kann Godot keine
## Programme aus seiner Paketdatei starten; dort liegt der Ordner „voice“ daher neben dem Spiel:
## Windows: neben Mandat.exe, Mac: in Mandat.app/Contents/Resources (siehe .github/workflows/export.yml).

const VOICE_DIR := "res://assets/voice"
const TEST_TEXT := "Guten Abend. Hier ist Mandat vierundzwanzig mit den Nachrichten."
## Stimmen der Ministerinnen und Minister: Supertonic 3 (assets/voice/ministers/supertonic, geladen von
## tools/voice/fetch_minister_voices.sh). Ein Modell mit 10 Sprechern; das Spiel nutzt 8, je Porträt eine
## feste Stimme (m1–m4 Männer, w1–w4 Frauen). Lucas' Wahl vom 07.12.2026 (Stimmproben „Runde 3“).
## sid = Sprecher im Modell, speed = Sprechtempo (größer = schneller).
const VOICES := {
	"kerstin": {"kind": "piper", "female": true},
	"m1": {"kind": "supertonic", "female": false, "sid": 5, "speed": 1.05},
	"m2": {"kind": "supertonic", "female": false, "sid": 9, "speed": 1.05},
	"m3": {"kind": "supertonic", "female": false, "sid": 8, "speed": 1.05},
	"m4": {"kind": "supertonic", "female": false, "sid": 7, "speed": 1.03},
	"w1": {"kind": "supertonic", "female": true, "sid": 4, "speed": 1.05},
	"w2": {"kind": "supertonic", "female": true, "sid": 0, "speed": 1.05},
	"w3": {"kind": "supertonic", "female": true, "sid": 1, "speed": 1.05},
	"w4": {"kind": "supertonic", "female": true, "sid": 3, "speed": 1.05},
}
## Stimmen aus älteren Spielständen
const OLD_VOICES := {"thorsten": "m1", "karlsson": "m4", "ramona": "w3", "css10": "w2"}
## Längste Pause in einer Ministerrede (ms). Supertonic setzt nach jedem Satz fast eine Sekunde Stille,
## das klang Lucas zu zäh.
const MAX_PAUSE_MS := 280
const EDGE_PAUSE_MS := 80

## cp1252-Zeichen für die Bytes 0x80 bis 0x9F (Windows-Zeichensatz Westeuropa)
const CP1252_80_9F := "€\u0081‚ƒ„…†‡ˆ‰Š‹Œ\u008DŽ\u008F\u0090‘’“”•–—˜™š›œ\u009DžŸ"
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
var _want_voice := "kerstin"
var failed_voices := {}    ## Stimmen, die in dieser Sitzung nicht starten
var _sys_voice := ""
var _sys_searched := false
static var _win_codepage := -1


func _init() -> void:
	if instance == null:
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
	if OS.get_name() != "macOS":
		return
	var out := []
	OS.execute("/usr/bin/xattr", PackedStringArray(["-dr", "com.apple.quarantine", voice_dir()]), out, true)
	OS.execute("/bin/chmod", PackedStringArray(["+x", bin_path(), bin2_path()]), out, true)


func _exit_tree() -> void:
	if _thread and _thread.is_started():
		_thread.wait_to_finish()
	if instance == self:
		instance = null


## Ordner mit Sprachprogramm und Stimme (echter Pfad auf der Festplatte)
static func voice_dir() -> String:
	if OS.has_feature("editor"):
		return ProjectSettings.globalize_path(VOICE_DIR)
	var exe_dir := OS.get_executable_path().get_base_dir()
	if OS.get_name() == "macOS":
		return exe_dir.path_join("../Resources/voice").simplify_path()
	return exe_dir.path_join("voice")


static func bin_path() -> String:
	match OS.get_name():
		"macOS":
			return voice_dir().path_join("bin_macos/sherpa-onnx-offline-tts")
		"Windows":
			return voice_dir().path_join("bin_windows/sherpa-onnx-offline-tts.exe")
	return ""


## Neueres Sprachprogramm (sherpa-onnx v2.0.3) für die Ministerstimmen (Supertonic). Kerstin braucht das
## ältere (v1.12.20), weil v2 die mitgelieferten eSpeak-Ausspracheregeln nicht mehr nutzt.
static func bin2_path() -> String:
	match OS.get_name():
		"macOS":
			return voice_dir().path_join("bin_macos/sherpa-onnx-tts2")
		"Windows":
			return voice_dir().path_join("bin_windows/sherpa-onnx-tts2.exe")
	return ""


static func kerstin_installed() -> bool:
	var bin := bin_path()
	return bin != "" and FileAccess.file_exists(bin)


## Ist die Stimme (Modell und Sprachprogramm) vorhanden?
static func voice_installed(voice: String) -> bool:
	if not kerstin_installed():
		return false
	if voice == "kerstin":
		return true
	if String(VOICES.get(voice, {}).get("kind", "")) == "supertonic":
		return FileAccess.file_exists(bin2_path()) and FileAccess.file_exists(voice_dir().path_join("ministers/supertonic/voice.bin"))
	return false


## Liest den Text vor; bricht eine laufende Meldung ab. voice: siehe VOICES.
## Fehlt eine Ministerstimme, liest bei Frauen Kerstin, bei Männern die Systemstimme.
func speak(text: String, voice: String = "kerstin") -> void:
	stop()
	if not Settings.news_voice or text.strip_edges() == "":
		return
	_want_id += 1
	_want_text = text
	voice = String(OLD_VOICES.get(voice, voice))
	if not voice_installed(voice) or failed_voices.has(voice):
		voice = "kerstin" if bool(VOICES.get(voice, {}).get("female", true)) else ""
	_want_voice = voice
	if voice != "" and voice_installed(voice) and not kerstin_failed:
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
	_thread.start(_synthesize.bind(_want_text, _job_id, _want_voice))


## Läuft im Hintergrund-Thread
func _synthesize(text: String, id: int, voice: String = "kerstin") -> Dictionary:
	var out := ProjectSettings.globalize_path("user://news_voice_%d.wav" % (id % 4))
	var bin := bin_path()
	var kdir := voice_dir().path_join("kerstin")
	var info: Dictionary = VOICES.get(voice, VOICES["kerstin"])
	var args := PackedStringArray()
	var st := String(info["kind"]) == "supertonic"
	if st:
		bin = bin2_path()
		var dir := voice_dir().path_join("ministers/supertonic")
		args.append_array(PackedStringArray([
			"--supertonic-duration-predictor=" + dir.path_join("duration_predictor.int8.onnx"),
			"--supertonic-text-encoder=" + dir.path_join("text_encoder.int8.onnx"),
			"--supertonic-vector-estimator=" + dir.path_join("vector_estimator.int8.onnx"),
			"--supertonic-vocoder=" + dir.path_join("vocoder.int8.onnx"),
			"--supertonic-tts-json=" + dir.path_join("tts.json"),
			"--supertonic-unicode-indexer=" + dir.path_join("unicode_indexer.bin"),
			"--supertonic-voice-style=" + dir.path_join("voice.bin"),
			"--lang=de", "--num-steps=16", "--tts-max-num-sentences=-1",
			"--sid=%d" % int(info["sid"]), "--speed=%s" % str(info.get("speed", 1.0)),
			"--num-threads=4",
		]))
		# ganze Rede in einem Zug; Zahlen ausgeschrieben, damit sie sicher richtig gelesen werden
		text = NumberWords.spell_out(_plain_text(text))
	else:
		args.append("--vits-model=" + kdir.path_join("de_DE-kerstin-low.onnx"))
		args.append("--vits-tokens=" + kdir.path_join("tokens.txt"))
		args.append("--vits-data-dir=" + kdir.path_join("espeak-ng-data"))
		args.append("--num-threads=2")
	args.append_array(PackedStringArray([
		"--output-filename=" + out,
		windows_arg(text) if OS.get_name() == "Windows" else text,
	]))
	var output := []
	var code := OS.execute(bin, args, output, true)
	var ok := code == 0 and FileAccess.file_exists(out)
	if ok and st:
		tighten_pauses(out, MAX_PAUSE_MS, EDGE_PAUSE_MS)
	return {"id": id, "ok": ok, "path": out, "code": code, "log": "\n".join(output).right(600), "voice": voice}


func _process(_delta: float) -> void:
	if _thread and _thread.is_started() and not _thread.is_alive():
		var res: Dictionary = _thread.wait_to_finish()
		_thread = null
		if not bool(res["ok"]) and String(res.get("voice", "kerstin")) != "kerstin":
			# nur diese Ministerstimme klappt nicht: beim nächsten Mal Ersatz nehmen
			failed_voices[String(res["voice"])] = true
			push_warning("[Stimme] %s startet nicht (Code %d)" % [res["voice"], int(res["code"])])
			if int(res["id"]) == _want_id:
				speak(_want_text, String(res["voice"]))
		elif not bool(res["ok"]):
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
		elif _want_text != "" and Settings.news_voice and _want_voice != "":
			_start_job()   # inzwischen wurde eine andere Meldung gewünscht
	if Music.duck and not _player.playing:
		Music.duck = false


## Mac-Sperre für das mitgelieferte Sprachprogramm aufheben (nur auf Knopfdruck des Spielers):
## Dateien aus dem Internet markiert macOS als „Quarantäne“ und blockiert dann den Start.
func unlock_and_test() -> void:
	if not kerstin_installed():
		status_changed.emit("Die Stimme Kerstin fehlt hier. Es liest die Systemstimme vor.")
		return
	_prepared = false
	_prepare()
	kerstin_failed = false
	status_changed.emit("Freigegeben. Testansage läuft …")
	speak(TEST_TEXT)


# --- Pausen kürzen -------------------------------------------------------------

## Kürzt in einer WAV-Datei (16 Bit, mono) jede Stille auf höchstens max_ms (am Anfang und Ende auf edge_ms).
## Gemessen wird die Lautstärke in 10-ms-Stücken; aus langen Pausen wird die Mitte herausgeschnitten.
static func tighten_pauses(path: String, max_ms: int, edge_ms: int, threshold: int = 150) -> bool:
	var b := FileAccess.get_file_as_bytes(path)
	if b.size() < 44 or b.slice(0, 4).get_string_from_ascii() != "RIFF":
		return false
	var channels := b.decode_u16(22)
	var sr := b.decode_u32(24)
	var bits := b.decode_u16(34)
	if channels != 1 or bits != 16 or sr == 0:
		return false
	# Datenblock suchen
	var pos := 12
	var data_start := -1
	var data_len := 0
	while pos + 8 <= b.size():
		var id := b.slice(pos, pos + 4).get_string_from_ascii()
		var ln := b.decode_u32(pos + 4)
		if id == "data":
			data_start = pos + 8
			data_len = mini(ln, b.size() - data_start)
			break
		pos += 8 + ln + (ln % 2)
	if data_start < 0:
		return false
	var hop := sr / 100                     # 10 ms
	var n := data_len / 2 / hop
	var quiet := PackedByteArray()
	quiet.resize(n)
	var thr2 := threshold * threshold
	for w in n:
		var acc := 0
		var cnt := 0
		var off := data_start + w * hop * 2
		for i in range(0, hop, 3):
			var v := b.decode_s16(off + i * 2)
			acc += v * v
			cnt += 1
		quiet[w] = 1 if acc < thr2 * cnt else 0
	var keep := PackedByteArray()
	keep.resize(n)
	keep.fill(1)
	var k := 0
	while k < n:
		if quiet[k] == 1:
			var j := k
			while j < n and quiet[j] == 1:
				j += 1
			var lim := (edge_ms if (k == 0 or j == n) else max_ms) / 10
			if j - k > lim:
				var a := k + lim / 2
				var e := j - (lim - lim / 2)
				for x in range(a, e):
					keep[x] = 0
			k = j
		else:
			k += 1
	var pcm := PackedByteArray()
	var run_start := -1
	for x in n + 1:
		var on := x < n and keep[x] == 1
		if on and run_start < 0:
			run_start = x
		elif not on and run_start >= 0:
			pcm.append_array(b.slice(data_start + run_start * hop * 2, data_start + x * hop * 2))
			run_start = -1
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_buffer("RIFF".to_ascii_buffer())
	f.store_32(36 + pcm.size())
	f.store_buffer("WAVEfmt ".to_ascii_buffer())
	f.store_32(16)
	f.store_16(1)
	f.store_16(1)
	f.store_32(sr)
	f.store_32(sr * 2)
	f.store_16(2)
	f.store_16(16)
	f.store_buffer("data".to_ascii_buffer())
	f.store_32(pcm.size())
	f.store_buffer(pcm)
	f.close()
	return true


# --- Windows: Umlaute heil zum Sprachprogramm bringen ---------------------------

## Windows reicht Befehlszeilen an sherpa-onnx im alten Zeichensatz des Systems (meist cp1252) weiter,
## sherpa-onnx erwartet aber UTF-8. Sonst würden ä, ö, ü und ß verstümmelt. Darum wird der Text so
## verpackt, dass nach der Umwandlung durch Windows genau die UTF-8-Bytes ankommen.
static func windows_arg(text: String) -> String:
	text = _plain_text(text)
	var cp := _windows_codepage()
	if cp == 65001:
		return text   # System nutzt schon UTF-8
	if cp == 1252:
		return utf8_as_cp1252(text)
	# unbekannter Zeichensatz: Umlaute umschreiben, damit wenigstens nichts verstümmelt wird
	for pair in [["ä", "ae"], ["ö", "oe"], ["ü", "ue"], ["Ä", "Ae"], ["Ö", "Oe"], ["Ü", "Ue"], ["ß", "ss"]]:
		text = text.replace(pair[0], pair[1])
	return text


## Typografische Zeichen durch einfache ersetzen
static func _plain_text(text: String) -> String:
	for pair in [["„", "\""], ["“", "\""], ["”", "\""], ["‚", "'"], ["‘", "'"], ["’", "'"],
			["–", "-"], ["—", "-"], ["…", "..."], [" €", " Euro"], ["€", " Euro"], ["\u00A0", " "]]:
		text = text.replace(pair[0], pair[1])
	return text


## Jedes UTF-8-Byte als das cp1252-Zeichen mit demselben Wert
static func utf8_as_cp1252(text: String) -> String:
	var out := ""
	for b in text.to_utf8_buffer():
		if b >= 0x80 and b <= 0x9F:
			out += CP1252_80_9F[b - 0x80]
		else:
			out += String.chr(b)
	return out


static func _windows_codepage() -> int:
	if _win_codepage != -1:
		return _win_codepage
	_win_codepage = 1252
	var out := []
	var code := OS.execute("reg", PackedStringArray(["query", "HKLM\\SYSTEM\\CurrentControlSet\\Control\\Nls\\CodePage", "/v", "ACP"]), out, true)
	if code == 0 and out.size() > 0:
		var parts := String(out[0]).strip_edges().split(" ", false)
		if parts.size() > 0 and parts[-1].is_valid_int():
			_win_codepage = parts[-1].to_int()
	return _win_codepage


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
