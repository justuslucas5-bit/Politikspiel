# Stimme der Nachrichtensprecherin

Die Sprecherin liest die Meldungen mit einer frei lizenzierten, neuronalen deutschen Frauenstimme vor.
Ministerinnen und Minister sprechen mit eigenen freien Stimmen (Supertonic 3, je Porträt eine Stimme). Diese liegen nicht im Repository (zu groß):
`bash tools/voice/fetch_minister_voices.sh` lädt sie nach `assets/voice/ministers/`; der App-Build macht das automatisch.
Die Sprache wird während des Spiels auf dem eigenen Computer erzeugt (kein Internet nötig).

| Teil | Datei(en) | Herkunft | Lizenz |
| --- | --- | --- | --- |
| Stimme „Kerstin“ (Piper-Stimmmodell, niedrige Qualitätsstufe, 16 kHz) | `kerstin/de_DE-kerstin-low.onnx`, `tokens.txt`, `*.onnx.json`, `MODEL_CARD` | Piper-Stimme von rhasspy (Michael Hansen), trainiert auf dem Datensatz https://github.com/rhasspy/dataset-voice-kerstin; als sherpa-onnx-Paket `vits-piper-de_DE-kerstin-low` von https://github.com/k2-fsa/sherpa-onnx/releases/tag/tts-models | Datensatz CC0; Piper-Stimmen MIT |
| Ausspracheregeln (nur Deutsch und Grunddaten) | `kerstin/espeak-ng-data/` | eSpeak NG, https://github.com/espeak-ng/espeak-ng | GPL-3.0 (`LICENSE-espeak-ng.txt`); unverändert, Quelltext unter der genannten Adresse |
| Stimmen der Ministerinnen und Minister (Supertonic 3, 10 Sprecher, davon 8 im Spiel, 24 kHz) | `ministers/supertonic/` (`*.int8.onnx`, `tts.json`, `unicode_indexer.bin`, `voice.bin`, `LICENSE`, `README.md`) | Supertonic 3 von Supertone Inc. (https://github.com/supertone-inc/supertonic, Modell https://huggingface.co/Supertone/supertonic-3); als sherpa-onnx-Paket `sherpa-onnx-supertonic-3-tts-int8-2026-05-11` von https://github.com/k2-fsa/sherpa-onnx/releases/tag/tts-models, unverändert | Modell: BigScience OpenRAIL-M (siehe `LICENSE-supertonic-model.txt`), Code: MIT (`ministers/supertonic/LICENSE`) |
| Sprachprogramm (macOS, Intel und Apple Silicon) | `bin_macos/sherpa-onnx-offline-tts` | sherpa-onnx v1.12.20, https://github.com/k2-fsa/sherpa-onnx (Datei `sherpa-onnx-v1.12.20-osx-universal2-static.tar.bz2`), unverändert | Apache-2.0 (`LICENSE-sherpa-onnx.txt`) |
| Sprachprogramm (Windows, 64 Bit) | `bin_windows/sherpa-onnx-offline-tts.exe` | sherpa-onnx v1.12.20, gleiche Quelle (Datei `sherpa-onnx-v1.12.20-win-x64-static.tar.bz2`), unverändert | Apache-2.0 (`LICENSE-sherpa-onnx.txt`) |
| Neueres Sprachprogramm für die Ministerstimmen (macOS) | `bin_macos/sherpa-onnx-tts2` | sherpa-onnx v2.0.3 (Datei `sherpa-onnx-v2.0.3-osx-universal2-static.tar.bz2`, darin `bin/sherpa-onnx-offline-tts`), unverändert, nur umbenannt | Apache-2.0 (`LICENSE-sherpa-onnx.txt`) |
| Neueres Sprachprogramm für die Ministerstimmen (Windows) | `bin_windows/sherpa-onnx-tts2.exe` | sherpa-onnx v2.0.3 (Datei `sherpa-onnx-v2.0.3-win-x64-static-MT-Release.tar.bz2`), unverändert, nur umbenannt | Apache-2.0 (`LICENSE-sherpa-onnx.txt`) |

Das Spiel startet das Sprachprogramm als eigenen Prozess (`src/ui/hud/news_voice.gd`).
Die Datei `.gdignore` sorgt dafür, dass Godot diesen Ordner nicht importiert.

In der fertigen App liegt dieser Ordner als „voice“ neben dem Spiel (Windows: neben `Mandat.exe`,
Mac: in `Mandat.app/Contents/Resources`), weil Godot Programme nicht aus seiner Paketdatei starten kann.

Auf anderen Systemen (z. B. Linux) oder wenn das Programm nicht startet, nimmt das Spiel die
deutsche Systemstimme.
