#!/usr/bin/env bash
# Holt die frei lizenzierten Stimmen der Ministerinnen und Minister (zu groß für das Repository).
# Quelle: sherpa-onnx-Stimmpakete auf GitHub (https://github.com/k2-fsa/sherpa-onnx/releases/tag/tts-models).
# Ablage: assets/voice/ministers/<stimme>/ (model.onnx, tokens.txt, Lizenzhinweis).
# Der automatische App-Build (.github/workflows/export.yml) ruft dieses Skript auf.
# Aufruf: bash tools/voice/fetch_minister_voices.sh
set -euo pipefail
cd "$(dirname "$0")/../.."
BASE=https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models
OUT=assets/voice/ministers
mkdir -p "$OUT"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

# Name im Spiel | Paket | Modelldatei im Paket
VOICES="thorsten|vits-piper-de_DE-thorsten-medium|de_DE-thorsten-medium.onnx
karlsson|vits-piper-de_DE-karlsson-low|de_DE-karlsson-low.onnx
ramona|vits-piper-de_DE-ramona-low|de_DE-ramona-low.onnx
css10|vits-coqui-de-css10|model.onnx"

echo "$VOICES" | while IFS='|' read -r id pkg model; do
  if [ -s "$OUT/$id/model.onnx" ]; then
    echo "$id: schon vorhanden"
    continue
  fi
  echo "$id: lade $pkg"
  curl -sSfL --retry 4 -o "$TMP/$id.tar.bz2" "$BASE/$pkg.tar.bz2"
  tar xjf "$TMP/$id.tar.bz2" -C "$TMP"
  mkdir -p "$OUT/$id"
  cp "$TMP/$pkg/$model" "$OUT/$id/model.onnx"
  cp "$TMP/$pkg/tokens.txt" "$OUT/$id/"
  for f in MODEL_CARD README.md config.json "$model.json"; do
    [ -f "$TMP/$pkg/$f" ] && cp "$TMP/$pkg/$f" "$OUT/$id/" || true
  done
  rm -rf "$TMP/$pkg" "$TMP/$id.tar.bz2"
done
du -sh "$OUT"/*
