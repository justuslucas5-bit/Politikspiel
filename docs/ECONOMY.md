# Wirtschaftsmodell (Meilenstein 1)

Gerechnet wird einmal pro Spielmonat, für jedes Land, in `src/sim/economy/economy_system.gd`.
Alle Geldwerte sind Jahresraten in Milliarden Euro.

## Ablauf eines Monats

1. **Zentralbanken** (eine pro Währung, Eurozone gemeinsam) setzen den Leitzins nach der Taylor-Regel:
   höher bei Inflation über 2 % und bei Überauslastung.
2. **Verzögerte Wirkungen**: Jeder Haushaltsposten hat einen „Bestand“, der sich langsam an die
   Ausgaben anpasst (Bildung 8 Jahre, Infrastruktur 6, Forschung 5, Gesundheit 2 Jahre).
3. **Angebot**: Produktionspotenzial = Produktivität × Kapital^0,35 × Arbeitskräfte^0,65.
   Bildung, Forschung und Infrastruktur erhöhen das Produktivitätswachstum, Investitionen den Kapitalstock.
4. **Preise**: Das Preisniveau steigt mit der zugrunde liegenden Inflation und einer verzögert
   weitergegebenen Mehrwertsteueränderung.
5. **Nachfrage**: BIP = Konsum + Investitionen + Staatskäufe + Exporte − Importe.
   Konsum hängt am verfügbaren Einkommen (Löhne minus Steuern plus Renten und Sozialleistungen),
   Exporte an der Nachfrage der Handelspartner, Importe an der eigenen Nachfrage.
   Das Gleichgewicht wird in mehreren Schritten gesucht (Multiplikator).
6. **Investitionen** passen sich langsam an Körperschaftsteuer, Zinsen und Vertrauen an.
7. **Arbeitsmarkt** (Okun): Jeder Prozentpunkt Unterauslastung erhöht die Arbeitslosigkeit um etwa 0,45 Punkte.
8. **Inflation** (Phillips-Kurve): Erwartungen plus Auslastung.
9. **Haushalt**: Einnahmen je Steuer, Ausgaben je Ressort, Zinsen auf den Schuldenstand.
   Der Zins auf neue Schulden steigt mit Schuldenquote und Defizit (Risikoaufschlag).
10. **Vertrauen** und eine langsame Selbstkorrektur von Löhnen und Preisen führen die Wirtschaft
    langfristig zum Potenzial zurück.

## Kalibrierung

Beim Start werden einige Konstanten pro Land so gewählt, dass der erste Monat genau die echten
Startwerte aus `data/countries/*.json` ergibt (BIP, Defizit, Zinslast, Handel, Zustimmung).
Weil das Steuermodell vereinfacht ist, erhält jedes Land einen „Erhebungsfaktor“, der die
modellierten Steuern auf die echten Gesamteinnahmen bringt.

## Wichtige Wechselwirkungen

| Entscheidung | Kurzfristig | Langfristig |
| --- | --- | --- |
| Körperschaftsteuer rauf | mehr Einnahmen | weniger Investitionen, Kapital, Wachstum; Gewinne wandern ab |
| Mehrwertsteuer rauf | mehr Einnahmen, Preise steigen | weniger realer Konsum, Unmut bei Geringverdienern und Rentnern |
| Einkommensteuer rauf | mehr Einnahmen, weniger Konsum | Ausweichverhalten verkleinert die Bemessungsgrundlage |
| Bildung / Forschung rauf | Staatsausgaben, Defizit | höheres Produktivitätswachstum nach Jahren |
| Infrastruktur rauf | Bauwirtschaft, Nachfrage | Produktivität nach Jahren |
| Renten / Soziales rauf | Konsum, Zufriedenheit der Gruppen | Defizit, Schulden, Zinslast |
| Dauerhaftes Defizit | Nachfrage | Schulden, Risikoaufschlag, höhere Zinsen, weniger Investitionen |

## Stellschrauben

Die Konstanten oben in `economy_system.gd` (z. B. `ALPHA`, `DEPRECIATION`, `TERM_PREMIUM`) und die
Elastizitäten in den Formeln sind die Balancing-Hebel. Nach jeder Änderung `tests/run_tests.gd` laufen lassen.
