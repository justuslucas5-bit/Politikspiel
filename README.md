# Mandat

Grand-Strategy- und Politiksimulation in Godot 4 (GDScript). Du führst ein Land ab dem 1. Januar 2025:
Steuern, Haushalt, Wirtschaft und Gesellschaft, später Politik, Militär und Diplomatie.

**Stand:** Phase 4 – spielbare Europakarte mit 12 Ländern, Wirtschaft, Bevölkerung, Politik (Parteien,
Wahlen, Gesetze) und Militär (Divisionen, Produktion, Fronten, Krieg und Frieden). Details und Aufgabenliste: [docs/STATUS.md](docs/STATUS.md).

![Landauswahl](docs/bilder/landauswahl.png)
![Wirtschaftspanel](docs/bilder/wirtschaft.png)
![Politik: Regierung und Kabinett](docs/bilder/politik_regierung.png)
![Politik: Parlament](docs/bilder/politik_parlament.png)
![Politik: Gesetze mit Wirkung und Abstimmungsprognose](docs/bilder/politik_gesetze.png)
![Militär: Front, Truppen und Angriffe](docs/bilder/militaer_karte.png)
![Militär: Divisionen und Vorlagen-Editor](docs/bilder/militaer_divisionen.png)
![Regierungsbildung mit Koalitionsregeln](docs/bilder/regierungsbildung.png)
![Haushalt mit Unterposten](docs/bilder/haushalt_unterposten.png)
![Sozialstaat mit konkreten Stellschrauben](docs/bilder/sozialstaat.png)
![Finanzkrise nach 0 % Steuern: Bonität D, Staatspleite](docs/bilder/finanzkrise.png)

## Spiel herunterladen (fertige App, ohne Godot)

- **Windows:** [Mandat-Windows.zip](https://github.com/justuslucas5-bit/Politikspiel/releases/latest/download/Mandat-Windows.zip) – entpacken, `Mandat.exe` doppelklicken. Bei „Der Computer wurde durch Windows geschützt“: *Weitere Informationen → Trotzdem ausführen*.
- **Mac:** [Mandat-Mac.zip](https://github.com/justuslucas5-bit/Politikspiel/releases/latest/download/Mandat-Mac.zip) – entpacken, beim ersten Mal Rechtsklick auf `Mandat.app` → *Öffnen*.

Die Apps baut GitHub automatisch bei jeder Änderung auf `main` (`.github/workflows/export.yml`).

## Spiel im Editor starten

1. **Godot 4.7 (Standard-Version, nicht .NET)** von <https://godotengine.org/download> herunterladen und entpacken.
2. Dieses Repository herunterladen: auf GitHub **Code → Download ZIP** und entpacken
   (oder mit Git: `git clone https://github.com/justuslucas5-bit/Politikspiel.git`).
3. Godot starten, **Importieren** wählen und die Datei `project.godot` in diesem Ordner öffnen.
   Beim ersten Öffnen bereitet Godot die Dateien vor, das dauert einige Sekunden.
4. Oben rechts auf **▶ (Projekt starten)** klicken oder **F5** drücken.

## Bedienung

| Was | Wie |
| --- | --- |
| Karte verschieben | Rechte oder mittlere Maustaste ziehen, oder WASD / Pfeiltasten |
| Zoomen | Mausrad |
| Provinz ansehen | Linksklick |
| Zeit starten / anhalten | Leertaste oder ▶ oben |
| Geschwindigkeit | Tasten 1 bis 5, oder + und − |
| Wirtschaft / Haushalt / Bevölkerung / Politik / Militär / Sozialstaat / Außenpolitik | Leiste links, oder F1 bis F7 |
| Musik an/aus | M |
| Truppen auswählen | Linksklick auf ein Truppensymbol (mit Umschalt mehrere) |
| Truppen bewegen / angreifen | Rechtsklick auf eine Provinz |
| Spielmenü (Speichern, Laden) | Esc oder „Menü“ oben rechts |

Fahre mit der Maus über Kennzahlen: Die Tooltips zeigen, **woraus** ein Wert entsteht.

## Projektaufbau

```
data/        Spieldaten als JSON (Länder, Gruppen, Sektoren, Haushalt) und die Karte
src/core/    Spielzustand, Zeit, Befehle, Speichern (ohne Grafik)
src/sim/     Simulationssysteme: Wirtschaft, Bevölkerung, KI
src/commands Befehle, über die Spieler und KI das Spiel verändern
src/map/     Kartendarstellung, Kamera, Kartenmodi
src/ui/      Oberfläche: Leiste oben, Panels, Meldungen, Theme
src/main/    Hauptmenü und Spielszene
tests/       Automatische Tests
tools/       Hilfsskripte (Karte erzeugen, Oberflächen-Bildschirmfotos)
docs/        Stand, Wirtschaftsmodell, Entscheidungen
```

Mehr zur Architektur: [Design-Dokument](https://claude.ai/artifact/PE4BpTC2hA1Nzg3kaXnmMx) und
[docs/ECONOMY.md](docs/ECONOMY.md).

## Tests

```
godot --headless --import
godot --headless -s res://tests/run_tests.gd
```

Die Tests prüfen unter anderem 50 Spieljahre ohne Absturz und mit plausiblen Werten, die Wirkung von
Steueränderungen und dass ein geladener Spielstand exakt gleich weiterläuft.

## Datenquellen

- Karte: [Natural Earth](https://www.naturalearthdata.com/) 1:10m Admin 1, gemeinfrei. Erzeugt mit `tools/build_map.py`.
- Wirtschaftsdaten 2025: gerundete Näherungswerte nach öffentlichen Statistiken (Stand etwa 2024).
