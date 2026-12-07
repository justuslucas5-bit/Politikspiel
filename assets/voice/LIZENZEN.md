# Stimme der Nachrichtensprecherin

Die Sprecherin liest die Meldungen mit einer frei lizenzierten, neuronalen deutschen Frauenstimme vor.
Ministerinnen und Minister sprechen mit eigenen freien Stimmen. Diese liegen nicht im Repository (zu groß):
`bash tools/voice/fetch_minister_voices.sh` lädt sie nach `assets/voice/ministers/`; der App-Build macht das automatisch.
Die Sprache wird während des Spiels auf dem eigenen Computer erzeugt (kein Internet nötig).

| Teil | Datei(en) | Herkunft | Lizenz |
| --- | --- | --- | --- |
| Stimme „Kerstin“ (Piper-Stimmmodell, niedrige Qualitätsstufe, 16 kHz) | `kerstin/de_DE-kerstin-low.onnx`, `tokens.txt`, `*.onnx.json`, `MODEL_CARD` | Piper-Stimme von rhasspy (Michael Hansen), trainiert auf dem Datensatz https://github.com/rhasspy/dataset-voice-kerstin; als sherpa-onnx-Paket `vits-piper-de_DE-kerstin-low` von https://github.com/k2-fsa/sherpa-onnx/releases/tag/tts-models | Datensatz CC0; Piper-Stimmen MIT |
| Ausspracheregeln (nur Deutsch und Grunddaten) | `kerstin/espeak-ng-data/` | eSpeak NG, https://github.com/espeak-ng/espeak-ng | GPL-3.0 (`LICENSE-espeak-ng.txt`); unverändert, Quelltext unter der genannten Adresse |
| Ministerstimme „thorsten“ (Mann, Piper, mittlere Qualität, 22 kHz) | `ministers/thorsten/` | Piper-Stimme von rhasspy, Datensatz Thorsten-Voice von Thorsten Müller (https://github.com/thorstenMueller/Thorsten-Voice); Paket `vits-piper-de_DE-thorsten-medium` von https://github.com/k2-fsa/sherpa-onnx/releases/tag/tts-models | Datensatz CC0; Piper-Stimmen MIT |
| Ministerstimme „karlsson“ (Mann, Piper, 16 kHz) | `ministers/karlsson/` | Piper-Stimme von rhasspy, Datensatz M-AILABS (https://www.caito.de/2019/01/03/the-m-ailabs-speech-dataset/); Paket `vits-piper-de_DE-karlsson-low` (gleiche Quelle) | M-AILABS-Lizenz (freie Nutzung mit Namensnennung, BSD-ähnlich); Piper MIT |
| Ministerstimme „ramona“ (Frau, Piper, 16 kHz) | `ministers/ramona/` | wie „karlsson“, Paket `vits-piper-de_DE-ramona-low` | M-AILABS-Lizenz; Piper MIT |
| Ministerstimme „css10“ (Frau, Coqui VITS, 22 kHz) | `ministers/css10/` | Coqui-TTS-Modell `tts_models/de/css10/vits-neon` von NeonGecko, Datensatz CSS10 Deutsch (https://github.com/Kyubyong/css10, Hörbücher von LibriVox); Paket `vits-coqui-de-css10` (gleiche Quelle) | Modell BSD-3-Clause; Datensatz Apache-2.0, Aufnahmen gemeinfrei |
| Sprachprogramm (macOS, Intel und Apple Silicon) | `bin_macos/sherpa-onnx-offline-tts` | sherpa-onnx v1.12.20, https://github.com/k2-fsa/sherpa-onnx (Datei `sherpa-onnx-v1.12.20-osx-universal2-static.tar.bz2`), unverändert | Apache-2.0 (`LICENSE-sherpa-onnx.txt`) |
| Sprachprogramm (Windows, 64 Bit) | `bin_windows/sherpa-onnx-offline-tts.exe` | sherpa-onnx v1.12.20, gleiche Quelle (Datei `sherpa-onnx-v1.12.20-win-x64-static.tar.bz2`), unverändert | Apache-2.0 (`LICENSE-sherpa-onnx.txt`) |

Das Spiel startet das Sprachprogramm als eigenen Prozess (`src/ui/hud/news_voice.gd`).
Die Datei `.gdignore` sorgt dafür, dass Godot diesen Ordner nicht importiert.

In der fertigen App liegt dieser Ordner als „voice“ neben dem Spiel (Windows: neben `Mandat.exe`,
Mac: in `Mandat.app/Contents/Resources`), weil Godot Programme nicht aus seiner Paketdatei starten kann.

Auf anderen Systemen (z. B. Linux) oder wenn das Programm nicht startet, nimmt das Spiel die
deutsche Systemstimme.
