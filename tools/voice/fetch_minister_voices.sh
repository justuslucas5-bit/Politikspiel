#!/usr/bin/env bash
# Holt die frei lizenzierte Stimme der Ministerinnen und Minister (zu groß für das Repository).
# Modell: Supertonic 3 von Supertone (Modell OpenRAIL-M, Code MIT), 31 Sprachen, 10 Sprecher.
# Das Spiel nutzt 8 davon (4 Frauen, 4 Männer), je Porträt eine Stimme (siehe src/ui/hud/news_voice.gd).
# Quelle: sherpa-onnx-Stimmpaket auf GitHub (https://github.com/k2-fsa/sherpa-onnx/releases/tag/tts-models).
# Ablage: assets/voice/ministers/supertonic/
# Der automatische App-Build (.github/workflows/export.yml) ruft dieses Skript auf.
# Aufruf: bash tools/voice/fetch_minister_voices.sh
set -euo pipefail
cd "$(dirname "$0")/../.."
BASE=https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models
PKG=sherpa-onnx-supertonic-3-tts-int8-2026-05-11
OUT=assets/voice/ministers
rm -rf "$OUT/thorsten" "$OUT/karlsson" "$OUT/ramona" "$OUT/css10"   # alte Stimmen (bis 07.12.2026)
mkdir -p "$OUT"
if [ -s "$OUT/supertonic/voice.bin" ]; then
  echo "supertonic: schon vorhanden"
else
  TMP=$(mktemp -d)
  trap 'rm -rf "$TMP"' EXIT
  echo "supertonic: lade $PKG"
  curl -sSfL --retry 4 -o "$TMP/st.tar.bz2" "$BASE/$PKG.tar.bz2"
  tar xjf "$TMP/st.tar.bz2" -C "$TMP"
  mkdir -p "$OUT/supertonic"
  for f in duration_predictor.int8.onnx text_encoder.int8.onnx vector_estimator.int8.onnx vocoder.int8.onnx \
      tts.json unicode_indexer.bin voice.bin LICENSE README.md; do
    cp "$TMP/$PKG/$f" "$OUT/supertonic/"
  done
fi
du -sh "$OUT"/*
