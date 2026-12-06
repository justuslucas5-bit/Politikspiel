# Entwicklungsstand

Stand: 6. Dezember 2026 · aktuelle Phase: **Meilenstein 1 (Phase 1 + 2) umgesetzt, wartet auf Test durch Lucas**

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
- [ ] Test durch Lucas auf dem eigenen Rechner

## Bekannte Grenzen (bewusst, kommen später)

- Wirtschaft wird pro Land gerechnet; Provinzen haben noch keine eigenen Wirtschaftsdaten.
- Keine Wechselkurse; alle Werte in Euro.
- Kartengrenzen sind beim starken Hineinzoomen pixelig (Kartenauflösung etwa 1,4 km pro Pixel).
- Kanaren, Ceuta, Melilla und Überseegebiete fehlen auf der Karte.
- KI ist eine einfache Regel-KI (Phase 5: Nutzen-KI mit Persönlichkeiten).

## Nächste Schritte

1. Rückmeldung von Lucas zu Meilenstein 1 einarbeiten.
2. Phase 3 – Politik: Regierungsformen, Parteien, Parlament, Kabinett, Gesetze, Wahlen, Proteste.

## Änderungsprotokoll

- 2026-12-06: Meilenstein 1: Kern, Karte, Wirtschaft, Bevölkerung, Oberfläche, Speichern, Tests.
