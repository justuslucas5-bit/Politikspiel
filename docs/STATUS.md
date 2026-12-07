# Entwicklungsstand

Stand: 6. Dezember 2026 · aktuelle Phase: **Spezifikation Schritt 4 fertig (Politik); als Nächstes Schritt 5 (Handel, Diplomatie, Krieg)**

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

## Phase 4 – Militär

| Bereich | Stand |
| --- | --- |
| 10 Ausrüstungsarten (Handwaffen, LKW, Schützenpanzer, Kampfpanzer, Artillerie, Flugabwehr, Kampf- und Transportflugzeuge, Kriegsschiffe, Munition/Treibstoff/Ersatzteile) | fertig |
| 7 Bataillonsarten (Infanterie, motorisiert, mechanisiert, Panzer, Artillerie, Flugabwehr, Spezialkräfte) | fertig |
| Divisionsvorlagen und Vorlagen-Editor (bis 12 Bataillone, Werte live berechnet) | fertig |
| Divisionswerte: Soldaten, Feuerkraft weich/hart, Abwehr, Durchbruch, Panzerung, Organisation, Moral/Erfahrung, Versorgung, Tempo | fertig |
| Startstreitkräfte aller 12 Länder (vereinfacht nach öffentlichen Daten 2024/25) | fertig |
| Rüstungsproduktion aus dem Verteidigungshaushalt, eigene Industrie, teurer Zukauf, Verdrängung anderer Ausgaben | fertig |
| Personal aus Wehrpflicht-Gesetz und Mobilmachung (3 Stufen mit Wirtschaftskosten) | fertig |
| Bewegung über Land, Meerengen und See (Schiffe nötig), Vormarsch in Feindesland langsamer | fertig |
| Kampf: Feuerkraft gegen Abwehr/Durchbruch, Gelände, Eingraben, Luftüberlegenheit, Generäle, Erfahrung | fertig |
| Rückzug, Durchbruch, Einkesselung (eingekesselte Divisionen ohne Ausweg werden vernichtet) | fertig |
| Versorgung über Straßen und Häfen von der Hauptstadt aus, Munitionsverbrauch, Auffrischung aus dem Lager | fertig |
| Armeen mit Generälen: Front halten, Angreifen (eine Division hält die Stellung), Angriffsziel auf der Karte | fertig |
| Kriegserklärung (kostet Kapital und Zustimmung), Kriegsmüdigkeit, weißer Frieden, Kapitulation mit Gebietsabtretung | fertig |
| KI im Krieg: mobilisiert, bildet Armeen, hält oder greift an, schließt Frieden | fertig |
| Karte: Truppensymbole (NATO-ähnlich), Frontlinie entlang der Grenze, Angriffspfeile, Marschwege, besetzte Gebiete gestreift | fertig |
| Kartenmodus Militär: wir blau, Gegner rot, Rest gedämpft | fertig |
| Militär-Panel (F5): Übersicht, Divisionen, Produktion, Armeen, Krieg; Auswahl-Karte unten links | fertig |
| Tests: 11 Militär-Tests (zusammen 30), 50-Jahre-Lauf weiterhin unter 10 Sekunden | fertig |

### Abnahmekriterien Phase 4

- [x] Produktion hängt am Verteidigungshaushalt; mehr Geld heißt mehr Ausrüstung
- [x] Neue Divisionen brauchen Ausrüstung und Personal und 90 Tage Ausbildung
- [x] Krieg Polen gegen Tschechien endet mit Kapitulation und Gebietsabtretung
- [x] Eingekesselte Divisionen ohne Versorgung werden vernichtet
- [x] Frieden stellt die Kontrolle wieder her; Speichern und Laden mitten im Krieg ist exakt
- [x] Krieg kostet Zustimmung und Wirtschaftsleistung

## Überarbeitung 1 – Realistischere Wirtschaft und Regierungsbildung

| Bereich | Stand |
| --- | --- |
| Kapazitätsgrenze: höchstens etwa 5 % über dem Potenzial, Übernachfrage wird zu Importen und Inflation | fertig |
| Haushalte passen ihren Konsum langsam an (20 % pro Monat), Steuerwirkungen bauen sich über Monate auf | fertig |
| Haushaltsbeschlüsse werden von den Ministerien über mehrere Monate umgesetzt | fertig |
| Änderungsregeln: begrenzter Schritt je Beschluss, eine Änderung pro Quartal, Kosten in politischem Kapital (Minderheit doppelt) | fertig |
| Neue Steuern: Kapitalertragsteuer, Energiesteuer, Verbrauchsteuern (8 Steuerarten inkl. Vermögen und Erbschaft über Gesetze) | fertig |
| Arbeitsangebot reagiert langsam auf die Abgabenlast, stärkerer Risikoaufschlag bei hohen Defiziten, schwache Deflation | fertig |
| Regierungsbildung zu Spielbeginn und nach jeder Wahl: Koalition wählen, Profil und rote Linien sehen | fertig |
| Koalitionspartner blockieren Steuer- und Haushaltsänderungen gegen ihr Programm (Toleranz wächst mit Zustimmung) | fertig |
| Tests: 5 neue Tests (Extremfälle, Wirkungsverzögerung, Regeln, Koalition), zusammen 35 | fertig |

Gemessen: Alle Steuern auf 0 % (ohne Spielregeln erzwungen) ergeben höchstens etwa 8 % Wachstum, danach Inflation,
höhere Zinsen und eine Schuldenquote von über 180 % nach drei Jahren. Einkommensteuer −3 Prozentpunkte: etwa +1 % BIP nach einem Jahr.

## Überarbeitung 2 – Ressorts mit Unterposten

| Bereich | Stand |
| --- | --- |
| 12 Ressorts, neu: Umwelt und Energie, Wirtschaftsförderung | fertig |
| 40 Unterposten mit eigenen Wirkungen und Verzögerungen (z. B. Schulen, Hochschulen, Kitas, Pflege, Arbeitslosengeld, Steuerfahndung, Erneuerbare) | fertig |
| Umverteilung innerhalb eines Ressorts: höchstens 15 Prozentpunkte je Programm, einmal pro Quartal | fertig |
| Neues Thema "Umwelt und Klima" für Studenten, Beamte, Wohlhabende, Landwirte | fertig |
| Verteidigung aufgeteilt: Personal (mehr Soldaten), Beschaffung (Rüstungsproduktion), Ausbildung (Erholung, Erfahrung), Wehrforschung (Kampfkraft), Logistik (Nachschubreichweite) | fertig |
| Tests: 2 neue Tests (Programmwirkung, Verteidigung wirkt aufs Militär), zusammen 37 | fertig |

## Überarbeitung 3 – Militärische Operationen

| Bereich | Stand |
| --- | --- |
| Neue Armeebefehle: Befestigen (+20 % Eingraben), Reserve (zweite Linie, Gegenangriff), Offensive vorbereiten (bis +25 % Angriff nach 30 Tagen) | fertig |
| Luftunterstützung je Armee (+10 % Angriff, +6 % Verteidigung, kostet Lufthoheit) | fertig |
| Einrücken in unverteidigte Provinzen braucht Marschzeit; einzelne Divisionen verlassen ihren Abschnitt nicht, wenn Gefahr droht | fertig |
| KI bereitet Offensiven vor und greift erst bei deutlicher Überlegenheit an; Kriege dauern länger | fertig |

## Überarbeitung 4 – Volkswirtschaft mit Finanzmärkten und Sozialgesetzen

| Bereich | Stand |
| --- | --- |
| Sozialstaat (F6) mit 7 Stellschrauben: Rentenalter, Rentenniveau, Regelsatz der Grundsicherung (€/Monat), Anspruchsregeln, Arbeitslosengeld (Höhe, Dauer), Kindergeld (€/Monat) | fertig |
| Kosten = Empfänger × Leistung (Rentner, Arbeitslose, Empfänger, Kinder; echte Euro-Werte, geeicht auf echte Haushaltszahlen 2025) | fertig |
| Alterung der Gesellschaft (+0,12 Pp. Anteil 65+ pro Jahr), Euro-Beträge jährlich an die Inflation angepasst | fertig |
| Bonität AAA bis D, Risikoaufschlag, schnelle Herabstufung und langsame Heraufstufung | fertig |
| Verlust des Marktzugangs: Zwangskürzungen (Euro) oder Gelddrucken mit Inflation (eigene Währung), Hilfsprogramm, Staatspleite mit Schuldenschnitt | fertig |
| Keine feste Wachstumsgrenze mehr: Kapazität hängt von freien Arbeitskräften ab, Aufholwachstum durch gute Institutionen | fertig |
| KI spart mit Rentenreform, Mehrwertsteuer, Verwaltung, Verteidigung und überspringt blockierte Maßnahmen | fertig |
| Alte Gesetze Rentenalter, Arbeitslosengeld und Kindergeld durch die neuen Stellschrauben ersetzt | fertig |
| Tests: 7 neue (Rente, Regelsatz, Sperre, Koalition, 0 % Steuern, Gelddrucken, stabile Bonität), zusammen 43 | fertig |

## Bekannte Grenzen (bewusst, kommen später)

- Wirtschaft wird pro Land gerechnet; Provinzen haben noch keine eigenen Wirtschaftsdaten.
- Keine Wechselkurse; alle Werte in Euro.
- Kartengrenzen sind beim starken Hineinzoomen pixelig (Kartenauflösung etwa 1,4 km pro Pixel).
- Kanaren, Ceuta, Melilla und Überseegebiete fehlen auf der Karte.
- Militär: Luftwaffe und Marine wirken als Gesamtstärke (Luftüberlegenheit, Seetransport), ohne einzelne Geschwader oder Flotten.
- Bündnisse und Beistand gibt es (Schritt 5); Friedensverhandlungen sind noch einfach (weißer Frieden oder Kapitulation).
- KI ist eine einfache Regel-KI (Phase 5: Nutzen-KI mit Persönlichkeiten).
- Parteien tragen beschreibende Namen statt echter Parteinamen; Positionen sind vereinfacht (zwei Achsen).
- Frankreich: Präsident und Parlament werden noch gemeinsam behandelt (keine eigene Präsidentschaftswahl).

## Nächste Schritte

1. Phase 5 – Diplomatie und KI: Bündnisse, Verträge, Sanktionen, Nutzen-KI mit Persönlichkeiten.

## Änderungsprotokoll

- 2026-12-06: Überarbeitung 4: Sozialstaat mit konkreten Stellschrauben, Finanzmärkte mit Bonität, Finanzierungskrise und Staatspleite, Aufholwachstum.

- 2026-12-06: Überarbeitung 3: Offensiven planen, Befestigen, Reserve, Luftunterstützung, langsamere Fronten.
- 2026-12-06: Überarbeitung 2: Ressorts mit 40 Unterposten, Verteidigung an das Militär gekoppelt.
- 2026-12-06: Überarbeitung 1: realistischere Wirtschaft, Änderungsregeln, Regierungsbildung mit Koalitionsregeln.
- 2026-12-06: Phase 4 Militär (Simulation, Karte, Panel).
- 2026-12-06: Phase 3 Politik und neues Design.
- 2026-12-06: Meilenstein 1: Kern, Karte, Wirtschaft, Bevölkerung, Oberfläche, Speichern, Tests.


## Spezifikation vom 6.12.2026 – Schritt 1: Wirtschaftliches Fundament

| Bereich | Stand |
| --- | --- |
| 16 Branchen mit Lieferverflechtung (Leontief-Inverse), Startdaten Eurostat 2023 | fertig |
| Branchen: Wertschöpfung, Beschäftigte, Exporte, Importe, Gewinnmargen, Investitionen, Insolvenzen | fertig |
| Haushalte in 5 Einkommensgruppen mit Konsumneigung, Sparquote, eigenem Warenkorb | fertig |
| Preise: Kern, Energie (Weltmarktpreis), Lebensmittel, Mieten; Verbraucherpreisindex | fertig |
| Arbeitsmarkt: Erwerbstätigenquote, Löhne, Reallöhne, Jugendarbeitslosigkeit, Fachkräftemangel | fertig |
| Unternehmen: Anzahl, Insolvenzen, Gründungen; Konsum- und Investitionsklima, Wettbewerbsfähigkeit | fertig |
| Dashboard mit Reitern: Überblick, Branchen, Arbeit, Preise, Vergleich | fertig |
| Tests: Autokrise trifft Zulieferer, Energieschock, Rezession mit automatischen Stabilisatoren (47 Tests) | fertig |

## Spezifikation – Schritt 2: Haushalt

| Bereich | Stand |
| --- | --- |
| Neue Steuern mit eigener Bemessungsgrundlage: Gewerbe (Gewinne), Vermögen (Nettovermögen), Erbschaft (vererbtes Vermögen), Grund (Immobilienwert) | fertig |
| Freibeträge: Grundfreibetrag Einkommensteuer, Freibetrag Vermögen- und Erbschaftsteuer (Pareto-Verteilung der Vermögen) | fertig |
| Startwerte: Einnahmen 2023 nach OECD Revenue Statistics bzw. Destatis, gerundet, Schätzungen markiert (data/economy/tax_bases.json) | fertig |
| Verkehr und Pflege als eigene Ressorts mit Unterposten (aus Infrastruktur und Gesundheit herausgelöst) | fertig |
| Primärsaldo, Neuverschuldung, Durchschnittszins, Zins neuer Anleihen, Laufzeit je Land, Refinanzierungsbedarf | fertig |
| Haushaltsfenster mit Reitern Überblick, Ausgaben, Steuern; Steuern aus dem Wirtschaftsfenster dorthin verschoben | fertig |
| Vermögen- und Erbschaftsteuer sind keine Gesetze mehr, sondern echte Steuern | fertig |
| Tests: Starteinnahmen, Vermögensteuer, Grundfreibetrag, Grundsteuer und Mieten, Refinanzierung, Pflege und Verkehr (53 Tests) | fertig |

## Spezifikation – Schritt 3: Maßnahmen mit Vorschau

| Bereich | Stand |
| --- | --- |
| PolicyPreview: rechnet fünf Jahre zweimal (mit und ohne Maßnahme) auf einer Kopie des Spielstands, in einem eigenen Thread | fertig |
| Wirkung nach 6 Monaten, 2 und 5 Jahren auf BIP, Arbeitslosigkeit, Inflation, Investitionen, Defizit, Schulden, Einkommen arm/reich, Zustimmung | fertig |
| Unsicherheit (±) wächst mit dem Horizont und hängt von der Art der Maßnahme ab (Verhaltensreaktionen unsicherer als Ausgaben) | fertig |
| Knopf „Folgen abschätzen“ bei Steuern, Haushalt, Sozialgesetzen und Gesetzen | fertig |
| Tests: Vorschau stimmt mit dem tatsächlichen Verlauf überein, verändert den Spielstand nicht (55 Tests) | fertig |

## Spezifikation – Schritt 4: Politik

| Bereich | Stand |
| --- | --- |
| Sitzverteilung je Land: Sainte-Laguë (Deutschland), Hare (Dänemark), D'Hondt (übrige Verhältniswahl), Mehrheitswahl (Frankreich, Großbritannien); Bundestag ab 2025 mit 630 Sitzen | fertig |
| Wahlbeteiligung je Land (letzte Wahl vor 2025), wirkt auf das politische Kapital | fertig |
| Freie Startkonfiguration: Stimmenanteile und Wahlbeteiligung einstellen, Sitze live berechnet, Regierung frei bilden (auch isolierte Parteien, mit schlechterem Klima) | fertig |
| Koalitionspartner blockieren nicht mehr: Konflikte kosten Koalitionsklima (höchstens 18 Punkte je Entscheidung), Zustimmung und Stabilität; Ausstieg erst nach 6 Monaten unter 15 | fertig |
| Große Reformen (neue Steuer, große Steuersprünge, Nachtragshaushalt ab 0,25 % des BIP, Rentengesetze) brauchen eine Mehrheit; Opposition kann zustimmen; kleine Schritte wirken direkt | fertig |
| 10 Ressorts, nach Sitzen fair verteilt; Spieler ernennt Minister aus allen Koalitionsparteien; zu wenige Ressorts kosten Klima | fertig |
| Tests: Bundestag 2025 exakt nach Sainte-Laguë, freie Startlage, weicher Koalitionsstreit, Reformabstimmungen, Ressortverteilung (60 Tests) | fertig |

## Spezifikation – Schritt 5: Außenhandel, Diplomatie, Krieg

| Bereich | Stand |
| --- | --- |
| DiplomacySystem: Beziehungen (-100 bis +100) aus EU, NATO, Verträgen, Handel, Staatsbesuchen, Sanktionen und Kriegen | fertig |
| Handelsverflechtung: Exportanteile jedes Landes an jedes andere (gerundete Schätzung nach Eurostat Comext / UN Comtrade 2023) | fertig |
| Sanktionen in 3 Stufen (gezielt, umfassend, Embargo); in der EU nur gezielte. Beide Seiten verlieren Exporte, kurzer Preisschub, bis zu 40 % des Handels findet neue Wege | fertig |
| Verträge: Handelsabkommen (+8 % Handel), Militärkooperation, Beistandspakt; Zustimmung hängt von Beziehung und Außenpolitik des Partners ab | fertig |
| Beistand: Beistandspakte und NATO (gegen Angreifer von außen) ziehen Verbündete in den Krieg; Spieler kann jedem Angegriffenen beistehen | fertig |
| KI: sanktioniert Angreifer, Gegensanktionen, gemeinsame EU-Handelspolitik, hebt Sanktionen nach Kriegsende wieder auf | fertig |
| Krieg in der Wirtschaft: Einsatzkosten je Mobilmachungsstufe, Zerstörung von Kapital, teurere Energie, Handel mit dem Gegner bricht ab | fertig |
| Wiederaufbau: 2,5 % der Schäden pro Monat, 40 % zahlt der Staat; Bau bekommt Aufträge (eigene Nachfrageart) | fertig |
| Flüchtlinge: fliehen aus Kriegsländern, kosten Versorgung (14.000 € pro Kopf und Jahr), verteuern Mieten, finden nach und nach Arbeit, kehren nach dem Krieg zurück | fertig |
| Rüstungsbranche: Kriegskosten gehen an die Rüstung, befreundete Länder im Krieg kaufen Waffen | fertig |
| Mobilmachung ruft Reservisten ein; Bau, Logistik, Bergbau und Industrie verlieren überdurchschnittlich viele Arbeitskräfte | fertig |
| Fenster Außenpolitik (F7): Lage, Kriege, Bündnisse, Länderliste, Verträge, Sanktionen mit Folgenabschätzung | fertig |
| Tests: Embargo, Kriegswirtschaft, Flüchtlinge, Mobilmachung, Wiederaufbau, Verträge, Beistandspakt, Speichern (69 Tests) | fertig |

## Nachträge vom 6.12.2026: Volkswirtschaft, Regierungsausrichtung, Tempo, Musik

| Bereich | Stand |
| --- | --- |
| Recherche: Staatsausgaben-Multiplikator im Euroraum etwa 1 (IWF), flache Phillips-Kurve (EZB); Prüfung mit `tools/econ/multiplier_probe.gd` | fertig |
| Konjunktur dämpfen: Reaktionen verlaufen buckelförmig statt wellenförmig (Dämpfung über die Änderung der Auslastung) | fertig |
| Geldpolitik wirkt auch direkt über Wechselkurs und Erwartungen auf die Inflation | fertig |
| Lohngesetze mit Wechselspiel: Mindestlohn (Kaufkraft unten, Lohnkosten, Preise, Gewinne, Investitionen, Einstiegsjobs), Gewerkschaften, Arbeitszeit; Mietendeckel senkt Mieten und Wohnungsbau | fertig |
| Investitionen hängen jetzt auch von der Ertragslage der Unternehmen ab | fertig |
| Regierungsprogramm zum Start | wieder entfernt (Lucas will die Regierung selbst zusammenstellen, siehe unten) |
| Spieltempo: 0,5 / 1,5 / 3 / 6 / 12 Tage pro Sekunde (07.12. verlangsamt; vorher 1 bis 20) | fertig |
| Musik mit Stimmungen (Menü, Frieden, Krise, Krieg), gemeinfrei (FreePD), Lautstärke im Spielmenü, Taste M | fertig |
| Titelbild „Europa bei Nacht“, aus den gemeinfreien Kartendaten gezeichnet | fertig |
| Tests: Mindestlohn, Mietendeckel (72 Tests) | fertig |

## Nachtrag 3 vom 6.12.2026: Regierung selbst zusammenstellen, 29 neue Gesetze, harte Folgen

| Bereich | Stand |
| --- | --- |
| Keine vorgefertigte Ausrichtung mehr. Beim Start öffnet sich „Schritt 1: Wahlergebnis festlegen“ mit Reglern für alle Parteien; danach Koalition frei wählen (z. B. Union und Liberale) | fertig |
| Neue Gesetze Arbeit: Zeitarbeit und Befristung, Urlaubsanspruch, Lohnfortzahlung bei Krankheit, Elterngeld, Feiertage | fertig |
| Neue Gesetze Soziales: Frührente nach langer Beitragszeit, Ehegattensplitting, Pendlerpauschale | fertig |
| Neue Gesetze Wirtschaft: Ladenöffnung, Wettbewerbsrecht, Industriestrompreis, Agrarsubventionen, E-Auto-Prämie, Rüstungsexporte, Lieferkettengesetz | fertig |
| Neue Gesetze Umwelt/Verkehr: Fracking, ÖPNV-Ticket; Tempolimit wirkt jetzt auf die Umweltbewertung | fertig |
| Neue Gesetze Gesundheit, Bildung, Gesellschaft, Sicherheit, Migration: Zuckersteuer, Organspende, Sterbehilfe, Ganztagsschulen, Schulferien, Prostitution, Wahlalter, Lobbyregister, Strafrecht, Todesstrafe, Fachkräfteeinwanderung, Rückkehrhilfe | fertig |
| Gesetze können einzelne Branchen treffen (Schlüssel `sector` in laws.json: Exportnachfrage, mit `_cap` die Kapazität) | fertig |
| Startstände je Land, wo bekannt (z. B. Ehegattensplitting, Widerspruchslösung, Frührente, Sonntagsöffnung, Deutschlandticket) | fertig |
| Harte Folgen (`PoliticsSystem.consequences`): Abwanderung von Fachkräften (hohe Abgaben auf Arbeit, Arbeitslosigkeit, Unruhe), Kapitalflucht (Unternehmens-, Kapital-, Vermögensteuern), Unruhe durch steigende Ungleichheit und hohe Inflation; Meldung an den Spieler | fertig |
| Prüfung mit `tools/econ/law_probe2.gd`; Tests: Frührente, Branchengesetz, harte Folgen (74 Tests) | fertig |

## Gesetzgebungssystem (Vorgabe vom 6.12.2026)

| Bereich | Stand |
| --- | --- |
| Absturz im Politikfenster (Haushaltsbeschlüsse unter „Letzte Abstimmungen“) behoben; Klicktest `tools/ui_check/panel_fuzz.tscn` | fertig |
| Fenster „Ministerien“: jedes der 10 Ressorts als eigener Abschnitt mit Minister, Unterthemen und Gesetzen | fertig |
| 148 Gesetze, viele mit mehr Stufen (Mindestlohn 7 Stufen in % vom Medianlohn, mit Betrag in €; Arbeitszeit, Kündigungsschutz, Wohnen, CO₂-Preis, Schuldenbremse, Wehrdienst …) | fertig |
| Gesetzesvorlage (`Legislation`): gilt heute/neu, betroffene Gruppen, Wirkungskette, Prognose kurz/mittel/lang (Haushalt, BIP, Beliebtheit), Verbände, erwartete Abstimmung | fertig |
| Parlament: Beratung bis zum Folgemonat (Pakete mit mehr als zwei Gesetzen zwei Monate), Zurückziehen, Zugeständnisse an Parteien, Reformpakete (15 % weniger Kapital) | fertig |
| 12 Verbände (`data/politics/interest_groups.json`): Reaktion aus den Wirkungen, Einfluss auf nahestehende Parteien, Proteste und Streiks nach dem Beschluss | fertig |
| Lageabhängige Wirkung (`cond` in laws.json, `PoliticsSystem.condition`): mehr Arbeitskräfte wirken weniger bei hoher Arbeitslosigkeit, Rentenalter hängt an Gesundheit, Mindestlohn kostet bei dünnen Margen mehr Jobs, Investitionsanreize hängen am Wirtschaftsklima | fertig |
| Neue Gesetze Arbeit/Rente/Soziales/Steuern/Wirtschaft: Überstunden, Teilzeit, Tarifbindung, Gründungsförderung, Mindestrente, Kopplung an Lebenserwartung, Rentenbesteuerung, Rentenfonds, Erwerbsminderungsrente, Vermittlung, Weiterbildungsbudget, Kinderbonus, Erwerbstätigenzuschuss, Progression, Investitionsprämie, Digitalsteuer, Branchenförderung (Auto, Maschinenbau, Chips, Pharma), Investitionsfonds, Exportförderung, Krisenhilfen | fertig |
| Steuersätze und Sozialleistungen als Vorlagen: Knöpfe „Als Vorlage ins Parlament“ und „Zum Reformpaket“ im Steuer- und Sozialfenster | fertig |
| Weitere Bereiche: Bildung (Vorschuljahr, Schulessen, Lehrerbesoldung, KI, Ausbildungsgarantie), Gesundheit (Bürgerversicherung, Pflegelöhne, Telemedizin, private Heime, Pflegevollversicherung), Wohnen im Ressort Verkehr (Grunderwerbsteuer, Baugenehmigungen, Leerstandsabgabe, Baukindergeld, Wohnungsbauförderung), Energie/Umwelt (Solardächer, Umweltauflagen, Klimafonds, Wasserstoff), Migration (Familiennachzug, Asylverfahren, Sprachkurse, Arbeitserlaubnis), Justiz (Datenschutz, Gerichte, Prävention, Wirtschaftskriminalität), Staat (digitale Verwaltung, Sperrklausel, Wahlperiode, Wahlpflicht, Rechnungshof, Kontrollrechte) | fertig |
| Wahlrechtsgesetze (`politics_set` in laws.json) gelten ab der nächsten Wahl | fertig |
| Reformpakete schnüren: 11 fertige Vorschläge (`data/politics/packages.json`: Steuerentlastung, Unternehmenssteuer, Steuergerechtigkeit, Rente, Arbeitsmarkt, Familie, Klima, Wohnungsbau, Sparpaket, Sozialoffensive, Modernisierung) laden Gesetze, Steuern und Sozialleistungen ins Paket; anpassbar, eine Abstimmung | fertig |
| Scrollen gedämpft (Mausrad, Trackpad, Karte und Listen), Regler „Scrollen“ im Menü (`Settings.scroll_sensitivity`) | fertig |

## Bauprojekte (Wunsch vom 6.12.2026)

| Bereich | Stand |
| --- | --- |
| 18 Projekte in `data/economy/projects.json`: Windpark an Land/auf See, Solarpark, Atomkraftwerk, Gaskraftwerk, Netze und Speicher, Wohnungsbau, Wohnheime, Schnellfahrstrecke, Autobahn, Hafen, Glasfaser, Chip-, Batterie- und Munitionsfabrik, Großklinik, Schulbau, Forschungszentrum | fertig |
| `ProjectSystem`: Baukosten über die Bauzeit als Staatsausgabe (Haushaltsposten „projects“), danach Betriebskosten; Abbrechen möglich | fertig |
| Strom: eigener Strom ersetzt Energie zum Weltmarktpreis (`IndicatorSystem.energy_rel`); Wind und Sonne brauchen Netzkapazität, sonst Abregelung | fertig |
| Wohnungen senken Mieten, Infrastruktur und Forschung heben die Produktivität (über drei Jahre), Fabriken und Häfen stärken Branchen, Kliniken und Schulen wirken auf Themen und Gruppen | fertig |
| Fenster „Bauen“ (F8): Lage, Baustellen mit Fortschritt, Katalog nach Bereichen mit Kosten, Bauzeit und Wirkung für das eigene Land | fertig |
| KI-Länder bauen noch nicht selbst | offen |

## Fernsehnachrichten (Wunsch vom 6.12.2026)

| Bereich | Stand |
| --- | --- |
| Name und Anrede bei der Landauswahl; Amtsbezeichnung je Land (Bundeskanzler/in, Premierminister/in …) | fertig |
| `News` (src/sim/news.gd): Meldungen bei Amtsantritt (Koalition, Erwartungen, Ausgangslage), Beschluss oder Scheitern von Vorlagen (mit Verbänden), direkten Steuer- und Sozialänderungen, Wahl, Krieg und Frieden, Ramschstatus, Staatspleite, Eröffnung großer Bauprojekte | fertig |
| Nicht zu häufig: wichtige Meldungen immer, kleinere frühestens 45 Tage nach der letzten Sendung, höchstens 3 in der Warteschlange | fertig |
| Sprecherin als gemaltes Porträt (`tools/art/news_anchor.py`, eigene Grafik): glatte Kanten, Schattierung, Mund in drei Stellungen, Blinzeln | fertig |
| Sprachausgabe (`NewsVoice`): neuronale Frauenstimme „Kerstin“ (Piper-Stimme, Datensatz CC0) über sherpa-onnx (Apache-2.0) als eigener Prozess im Hintergrund, Wiedergabe als WAV, Musik wird dabei leiser. Dateien und Lizenzen in `assets/voice/` (`LIZENZEN.md`). macOS-Quarantäne für assets/voice wird beim Spielstart automatisch aufgehoben (kein Klick nötig); „Stimme testen“ im Spielmenü. Ersatz: deutsche Systemstimme. Ein/Aus im Spielmenü | fertig, auf dem Mac noch ungetestet |
| TV-Fenster: Leertaste schließt die Sendung nicht mehr sofort; „Letzte Nachrichten ansehen“ im Spielmenü (Archiv der letzten 5 Meldungen) | fertig |
| `NewsDialog`: TV-Fenster mit Sprecherin (`NewsStudio`), Bauchbinde, Laufband mit Kennzahlen, Text läuft mit, Spiel pausiert; Weiter, Alle schließen, Nachrichten ausschalten (auch im Spielmenü) | fertig |

## Minister melden sich, Regierungssturz (Wunsch vom 7.12.2026)

| Bereich | Stand |
| --- | --- |
| `CabinetTalk` (src/sim/cabinet_talk.gd): Ministerinnen und Minister des eigenen Kabinetts sprechen den Regierungschef an („Herr Bundeskanzler, …“) und loben oder kritisieren konkrete Entscheidungen mit echten Zahlen: Finanzen (Defizit mit Ursache: Mehrausgaben, Steuerausfälle; Schulden, Zinsen, Rating; Lob bei Konsolidierung), Wohnen (Lob für Wohnungsbau-Beschlüsse, Warnung bei stark steigenden Mieten), Umwelt (Lob für Wind, Sonne, Netze; Warnung bei Rückschritt), Arbeit, Wirtschaft (Rezession, Inflation, Aufschwung), Gesundheit, Bildung, Inneres (Unruhen), Lebensqualität | fertig |
| Nicht zu oft: in den ersten 3 Monaten nichts, sonst frühestens alle 70 Tage, dasselbe Thema frühestens nach 6–18 Monaten und nur, wenn es deutlich schlimmer wurde; Kritik nur im kritischen Bereich und gemessen am Startwert des Landes (keine Fehlalarme für Länder, die schon mit hohem Defizit starten). Warnung und Lob können zusammen kommen (Finanzminister warnt, Bauministerin lobt) | fertig |
| Lebensqualität (0–100): Preise, Arbeit, Renten, Soziales, Gesundheit, Bildung, Sicherheit, Umwelt, Mieten und reales Einkommen seit Spielbeginn | fertig |
| Regierungskrise: Druck aus Schulden, Defizit, Staatspleite, sinkender Lebensqualität, Zustimmung und Unruhen. Erst „Unruhe in der Koalition“, dann „Letzte Warnung: Misstrauensvotum“, dann Sturz mit Spielende (Bilanz, Spielstand laden, Hauptmenü). Beispiel: alle großen Steuern auf 0 % → Sturz nach gut 2 Jahren | fertig |
| `CabinetDialog`: großes Fenster mit Porträt im Büro (Flagge, Fenster), Abzeichen Lob/Warnung/Letzte Warnung, Name, Partei, Amt, Text läuft mit, Mund bewegt sich; ausschaltbar im Spielmenü (Sturz-Warnungen kommen immer) | fertig |
| 8 gemalte Porträts (4 Frauen, 4 Männer: Frisuren, Brille, Bart, Krawatte), eigene Grafik aus `tools/art/ministers.py` | fertig |
| Stimmen (frei lizenziert, siehe `assets/voice/LIZENZEN.md`): Thorsten (Mann, CC0), Karlsson (Mann), Ramona (Frau), CSS10 (Frau, BSD-3). Zu groß für das Repository: `tools/voice/fetch_minister_voices.sh` lädt sie, der App-Build legt sie automatisch bei. Fehlt eine Stimme, liest Kerstin bzw. die Systemstimme | fertig, auf Windows/Mac noch ungetestet |

## Ganze Welt (Wunsch vom 6.12.2026)

| Bereich | Stand |
| --- | --- |
| Weltkarte `data/map/provinces.json` + `provinces.png` (8192 × 3558, Equal-Earth-Projektion, 4,2 km je Pixel), 192 Länder, 1083 Provinzen aus Natural Earth 10m (Provinzen größerer Länder zusammengefasst; Kolonien und Außengebiete gehören zum Mutterland). Erzeugt mit `tools/build_world_map.py` | fertig |
| Afrika auf der Karte und vereinfacht simuliert (gleiches Modell, Daten überwiegend Schätzung) | fertig |
| Daten für alle Länder: `tools/data_gen/world.py`. Bevölkerung, BIP, Inflation 2024: Weltbank (`tools/data_gen/world_bank_2024.json`; Nordkorea, Westsahara geschätzt; Taiwan: DGBAS). Schulden, Defizit, Arbeitslosigkeit, Leitzins, Steuern: rund 65 große Länder Näherungswerte nach IMF WEO Okt. 2024, übrige Schätzung nach Einkommensgruppe (im Länderfeld `note` vermerkt). Zinslast und Erbschaftsteuer der neuen Länder: Schätzung. Exporte von Drehscheiben (Luxemburg, Singapur, Malta, Irland, VAE) als inländischer Anteil auf 90 % des BIP gedeckelt | fertig |
| Parteien je Land nach Regierungsform (parlamentarisch, semipräsidentiell, Westminster, präsidentiell, autoritär), beschreibende Namen; Diplomatie-Persönlichkeit, Handelsanteile nach Schwerkraftmodell (Schätzung), EU- und NATO-Mitglieder, Streitkräfte, Hauptstädte | fertig |
| Weltwirtschaft: Wechselkurse je Währung folgen dem Preisniveau (Kaufkraftparität, `EconomySystem.FX_SPEED`), Weltmarktpreis mit festen Startgewichten; neutraler Leitzins auf −1,5 … 3,5 % begrenzt; Vertrauen und Finanzmärkte messen Schulden, Inflation, Defizit am Startwert; Risikoaufschlag ärmerer Länder gedämpft (günstige Kredite von IWF/Weltbank) | fertig |
| Tempo: Diplomatie nur aktive Länderpaare, Militär mit Einheiten-Index, Notenbanken in einem Durchgang, kleinere Länder mit weniger Rechenschritten; Vorschau rechnet nur eigenes Land, Partner, große Mächte und Kriegsparteien | fertig |
| Karte: Zoom bis ganze Welt, Ländernamen nach Platz auf dem Bildschirm, Suche in Landauswahl, Außenpolitik und Kriegserklärung; Fenster zeigen zuerst wichtige Länder | fertig |
| Meldungen anderer Länder nur aus großen Volkswirtschaften und Europa oder von Kriegsgegnern | fertig |
| Parteien und Gesetzesstand der neuen Länder sind generisch; wichtige Länder (USA, China, Japan …) später von Hand verfeinern | offen |
