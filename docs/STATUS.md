# Entwicklungsstand

Stand: 6. Dezember 2026 · aktuelle Phase: **Phase 3 (Politik) umgesetzt, wartet auf Test durch Lucas**

## Meilenstein 1 – „Die Welt läuft“

| Bereich | Stand |
| --- | --- |
| Projektgerüst, Autoloads, Theme | fertig |
| Karte: 12 Länder, 166 Provinzen, Natural Earth | fertig |
| Kartenmodi: Politisch, Wohlstand, Wachstum, Arbeitslosigkeit, Inflation, Zustimmung | fertig |
| Zeit: Pause + 5 Geschwindigkeiten, Start 1.1.2025 | fertig |
| Wirtschaft: BIP, Potenzial, Inflation, Arbeitslosigkeit, Zinsen, Zentralbanken, Handel, 7 Sektoren | fertig |
| Steuern: Einkommen, Sozialabgaben, Körperschaft, Mehrwertsteuer | fertig |
| Haushalt: 10 Ressorts + Zinsen, Defizit, Schulden | fertig |
| Bevölkerung: 9 Gruppen, Zufriedenheit mit Ursachen, Zustimmung, Gini | fertig |
| KI-Länder: einfache Regel-KI über Befehle | fertig |
| Hauptmenü, Landauswahl, Top-Leiste, Panels, Meldungen | fertig |
| Speichern, Laden, monatlicher Autosave (3 Plätze) | fertig |
| Tests: 10 automatische Tests, 50-Jahre-Lauf in etwa 3 Sekunden | fertig |

### Abnahmekriterien

- [x] Neues Spiel startet in unter 10 Sekunden
- [x] 50 Spieljahre ohne Absturz in unter 5 Minuten (gemessen: etwa 3 Sekunden ohne Grafik)
- [x] Ohne Eingriff bleiben Inflation, Arbeitslosigkeit und Wachstum in plausiblen Bereichen
- [x] Körperschaftsteuer 30 % → 50 %: Einnahmen steigen zuerst, nach 3 Jahren deutlich weniger Investitionen und BIP
- [x] Dauerhaftes Defizit erhöht Schulden und Zinslast
- [x] Speichern, Laden, Weiterspielen ergibt exakt dieselben Werte
- [x] Kennzahlen haben Tooltips mit Ursachen
- [x] Test durch Lucas auf dem eigenen Rechner

## Neues Design

| Bereich | Stand |
| --- | --- |
| Schrift Inter (OFL-Lizenz), neue Farbpalette, runde Glas-Panels | fertig |
| Seitenleiste mit gezeichneten Symbolen (F1 bis F4) | fertig |
| Top-Leiste: Länder-Abzeichen, Zeit-Pille, Kennzahl-Chips mit Trendpfeil | fertig |
| Hauptmenü: großer Titel, langsam schwenkende Karte, Vignette | fertig |

## Phase 3 – Politik

| Bereich | Stand |
| --- | --- |
| 12 Länder mit Parteien, Sitzen, Umfragen (Januar 2025) und echter Startregierung | fertig |
| 4 Regierungsformen: parlamentarisch, semipräsidentiell (Dekret), Westminster, Konkordanz | fertig |
| Wahlrecht: Verhältniswahl mit Sperrklausel (D'Hondt), Mehrheitswahl (verstärkt große Parteien) | fertig |
| Umfragen: unzufriedene Gruppen wandern zu Parteien, die ihnen nahestehen | fertig |
| Koalitionsbildung nach Wahlen (kleinste passende Mehrheit, isolierte Parteien ausgeschlossen) | fertig |
| Kabinett: 6 Ministerien, Minister mit Kompetenz, Loyalität, Skandalrisiko; Ersetzen per Befehl | fertig |
| Politisches Kapital: wächst mit Zustimmung und Mehrheit, kostet bei Gesetzen und Wechseln | fertig |
| 48 Gesetze in 9 Bereichen mit Wirkungen auf Wirtschaft, Haushalt und Gruppen | fertig |
| Abstimmungen im Parlament (Vorhersage im Panel), Sperrfrist 6 Monate, Dekret in Frankreich | fertig |
| Wahlen zum echten Termin (Deutschland Februar 2025), vorgezogene Neuwahl, Misstrauen | fertig |
| Unruhe, Proteste und Streiks (Streik kostet Wirtschaftsleistung) | fertig |
| Regierungswechsel-Dialog: weiterregieren oder Hauptmenü | fertig |
| KI-Länder ändern Gesetze nach ihrer Parteilinie | fertig |
| Tests: 9 neue Politik-Tests (zusammen 19) | fertig |

### Abnahmekriterien Phase 3

- [x] Zum Spielstart verschieben Gesetze nichts (Wirkungen zählen relativ zur Startstufe)
- [x] Mehrheitsregierung bringt Gesetze durch, Minderheitsregierung scheitert an der Opposition
- [x] Höheres Rentenalter: mehr Produktionspotenzial, niedrigeres Defizit, unzufriedenere Rentner
- [x] Bundestagswahl Februar 2025 ergibt eine Mehrheitsregierung ohne isolierte Parteien
- [x] 30 Jahre: jede Regierung bleibt handlungsfähig, mindestens 4 Wahlen je Land
- [x] Umfragen und Wahlen sind mit gleichem Startwert reproduzierbar, Speichern und Laden exakt

## Bekannte Grenzen (bewusst, kommen später)

- Wirtschaft wird pro Land gerechnet; Provinzen haben noch keine eigenen Wirtschaftsdaten.
- Keine Wechselkurse; alle Werte in Euro.
- Kartengrenzen sind beim starken Hineinzoomen pixelig (Kartenauflösung etwa 1,4 km pro Pixel).
- Kanaren, Ceuta, Melilla und Überseegebiete fehlen auf der Karte.
- KI ist eine einfache Regel-KI (Phase 5: Nutzen-KI mit Persönlichkeiten).
- Parteien tragen beschreibende Namen statt echter Parteinamen; Positionen sind vereinfacht (zwei Achsen).
- Frankreich: Präsident und Parlament werden noch gemeinsam behandelt (keine eigene Präsidentschaftswahl).

## Nächste Schritte

1. Rückmeldung von Lucas zu Phase 3 und zum neuen Design einarbeiten.
2. Phase 4 – Militär: Einheiten, Divisionen, Ausrüstung, Produktion, Fronten, Kampf, Versorgung.

## Änderungsprotokoll

- 2026-12-06: Phase 3 Politik und neues Design.
- 2026-12-06: Meilenstein 1: Kern, Karte, Wirtschaft, Bevölkerung, Oberfläche, Speichern, Tests.
