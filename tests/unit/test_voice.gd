extends RefCounted
## Ministerstimmen: lange Pausen werden gekürzt, Gesichter und Stimmen passen zusammen.


## Testdatei: 0,5 s Ton, 1,2 s Stille, 0,5 s Ton, 0,15 s Stille, 0,5 s Ton (24 kHz, 16 Bit, mono)
func _write_wav(path: String) -> void:
	var sr := 24000
	var pcm := PackedByteArray()
	for part in [[0.5, true], [1.2, false], [0.5, true], [0.15, false], [0.5, true]]:
		var n := int(float(part[0]) * sr)
		var start := pcm.size()
		pcm.resize(start + n * 2)
		for i in n:
			var v := int(8000.0 * sin(TAU * 220.0 * i / sr)) if bool(part[1]) else 0
			pcm.encode_s16(start + i * 2, v)
	var f := FileAccess.open(path, FileAccess.WRITE)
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


func test_long_pauses_are_shortened() -> String:
	var path := ProjectSettings.globalize_path("user://test_pause.wav")
	_write_wav(path)
	if not NewsVoice.tighten_pauses(path, 280, 80):
		return "WAV nicht gelesen"
	var w := AudioStreamWAV.load_from_file(path)
	if w == null:
		return "Ergebnis ist keine gültige WAV-Datei"
	var secs := w.get_length()
	print("    2,85 s -> %.2f s" % secs)
	# erwartet: 1,5 s Ton + 0,28 s + 0,15 s (kurze Pause bleibt)
	if absf(secs - 1.93) > 0.06:
		return "falsche Länge nach dem Kürzen: %.2f s" % secs
	return ""


func test_each_face_has_its_voice() -> String:
	for f in CabinetTalk.PORTRAITS_F + CabinetTalk.PORTRAITS_M:
		if not NewsVoice.VOICES.has(f):
			return "keine Stimme für Porträt " + f
	var sids := {}
	for v in NewsVoice.VOICES:
		if NewsVoice.VOICES[v].has("sid"):
			if sids.has(NewsVoice.VOICES[v]["sid"]):
				return "zwei Porträts mit derselben Stimme"
			sids[NewsVoice.VOICES[v]["sid"]] = true
	return ""
