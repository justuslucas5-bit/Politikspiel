# 001 – GDScript und getrennter Simulationskern

Datum: 2026-12-06

## Entscheidung

- Sprache: **GDScript**, durchgehend mit Typangaben. Kein C#.
- Die Simulation (`src/core`, `src/sim`, `src/commands`) kennt keine Grafik und keine Autoloads.
  Sie läuft auch ohne Fenster (Tests, Langzeitläufe).
- Änderungen am Spielzustand nur über **Befehle** (`Command`), für Spieler und KI gleich.
- Die Oberfläche hört auf Signale des `EventBus` und kennt die anderen Panels nicht.
- Daten (Länder, Gruppen, Sektoren, Haushalt) liegen als JSON in `data/` und sind ohne Code änderbar.
- Karte als Farb-ID-Bild plus Shader statt tausender Einzelobjekte.

## Gründe

- GDScript ist in Godot eingebaut, braucht keine Zusatzinstallation, und Änderungen sind sofort sichtbar.
- Gemessen: 50 Spieljahre mit 12 Ländern dauern ohne Grafik etwa 3 Sekunden. Geschwindigkeit ist kein Engpass.
- Sollte später ein Teil zu langsam werden (z. B. Wegfindung mit sehr vielen Einheiten), kann genau dieser Teil
  als C#- oder C++-Modul ausgelagert werden, ohne den Rest zu ändern.
