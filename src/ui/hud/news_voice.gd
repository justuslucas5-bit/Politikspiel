class_name NewsVoice
extends RefCounted
## Sprachausgabe für die Nachrichten: nutzt die eingebauten Stimmen des Betriebssystems
## (macOS: z. B. Anna oder Petra, Windows: Hedda oder Katja). Bevorzugt eine weibliche deutsche Stimme.
## Gibt es keine deutsche Stimme, bleibt es still (der Text steht ja auch im Fenster).

## Bekannte weibliche deutsche Systemstimmen (macOS, Windows, Linux/speech-dispatcher)
const FEMALE_HINTS := ["anna", "petra", "helena", "marlene", "vicki", "hedda", "katja", "female", "frau", "sandy", "shelley", "flo", "grandma"]
const MALE_HINTS := ["markus", "yannick", "stefan", "hans", "male", "eddy", "reed", "rocko", "grandpa", "ralph"]

static var _voice_id := ""
static var _searched := false


static func available() -> bool:
	return _pick() != ""


static func _pick() -> String:
	if _searched:
		return _voice_id
	_searched = true
	if not ProjectSettings.get_setting("audio/general/text_to_speech", false):
		return ""
	var voices: Array = DisplayServer.tts_get_voices()
	var best_score := -1
	for v in voices:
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
			score += 3   # hochwertigere Stimmen klingen natürlicher
		if lang == "de-de" or lang == "de_de":
			score += 1
		if score > best_score:
			best_score = score
			_voice_id = String(v.get("id", ""))
	return _voice_id


## Liest den Text vor; bricht eine laufende Meldung ab.
static func speak(text: String) -> void:
	if not Settings.news_voice or text.strip_edges() == "":
		return
	var id := _pick()
	if id == "":
		return
	DisplayServer.tts_stop()
	DisplayServer.tts_speak(text, id, 80, 1.0, 1.0, 0, true)


static func stop() -> void:
	if _voice_id != "" and ProjectSettings.get_setting("audio/general/text_to_speech", false):
		DisplayServer.tts_stop()


static func speaking() -> bool:
	return _voice_id != "" and DisplayServer.tts_is_speaking()
