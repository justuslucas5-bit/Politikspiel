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
| Rentenalter rauf | weniger Rentner, unbeliebt | mehr Arbeitskräfte, höheres Potenzial, kleineres Defizit |
| Regelsatz / Arbeitslosengeld rauf | Konsum, weniger Armut | mehr Empfänger, höhere strukturelle Arbeitslosigkeit, Defizit |
| Dauerhaftes Defizit | Nachfrage | Schulden, Risikoaufschlag, höhere Zinsen, weniger Investitionen |

## Sozialstaat (src/sim/economy/social_system.gd)

Renten und Soziales sind keine Schieberegler mehr. Jeden Monat gilt: Ausgaben = Empfänger × Leistung.
Rentner hängen vom Rentenalter und der Alterung ab, Empfänger der Grundsicherung von Arbeitslosigkeit,
Regelsatz, Anspruchsregeln und der Dauer des Arbeitslosengeldes. Euro-Beträge sind echte Werte; beim
Start wird so geeicht, dass die echten Ausgaben 2025 herauskommen. Was das Modell nicht einzeln abbildet
(Pflege, Wohnkosten, Behinderung), bleibt ein fester Anteil am BIP.

## Finanzmärkte (src/sim/economy/finance_system.gd)

Bonität 0 bis 100 (AAA bis D) aus Schulden, Defizit (vor allem strukturell), Zinslast, Wachstum,
Inflation und Vertrauen, plus ein Länder-Ruf, der beim Start so gesetzt wird, dass die echte Note
herauskommt. Risikoaufschlag = 0,15 × (e^((90 − Punkte)/18) − 1). Unter 12 Punkten ist der Marktzugang weg:
Euro-Länder müssen kürzen (Hilfsprogramm bis 6 % des BIP, abnehmend über 3 Jahre), Länder mit eigener
Währung drucken Geld (bis 15 % des BIP, treibt Inflation und löst die Erwartungen). Reicht das nicht:
Staatspleite mit 50 % Schuldenschnitt und 2 Jahren Ausschluss.

## Wachstum

Keine feste Obergrenze. Kurzfristig kann die Wirtschaft so weit über ihr Potenzial, wie es freie
Arbeitskräfte gibt (plus 1,5 % Überstunden). Dauerhaft wächst nur das Potenzial: Kapital, Arbeitskräfte,
Produktivität. Länder hinter dem Produktivitätsführer holen schneller auf, wenn ihre Institutionen
(Bildung, Forschung, Infrastruktur, Verwaltung, Justiz) besser werden.

## Stellschrauben

Die Konstanten oben in `economy_system.gd` (z. B. `ALPHA`, `DEPRECIATION`, `TERM_PREMIUM`) und die
Elastizitäten in den Formeln sind die Balancing-Hebel. Nach jeder Änderung `tests/run_tests.gd` laufen lassen.


## Branchen, Haushalte, Preise (Schritt 1)

- **Branchen** (`sector_system.gd`, `data/economy/sectors.json`): 16 Branchen. Endnachfrage (Konsum, Investitionen, Staat, Verteidigung, Exporte) wird über die Leontief-Inverse der Vorleistungsmatrix auf Produktionswerte umgelegt. Fällt eine Branche aus, sinkt die Nachfrage bei ihren Zulieferern. Startanteile aus Eurostat nama_10_a64 (2023), `data/economy/structure.json`; Schätzungen sind dort markiert.
- **Exporte** je Branche hängen von Auslandsnachfrage, relativen Preisen und Energiekosten ab; ihre Summe ersetzt die alte Exportformel.
- **Haushalte** (`household_model.gd`): 5 Einkommensgruppen mit Anteilen an Löhnen, Kapitaleinkommen, Transfers und Steuern, eigener Konsumneigung und eigenem Warenkorb. Der private Konsum folgt den verfügbaren Einkommen.
- **Preise** (`indicator_system.gd`): VPI = Kern × (0,56 + 0,10·Energie + 0,12·Lebensmittel + 0,22·Mieten). Energie folgt dem Weltmarktpreis (`state.world.energy_price`) und der Energiesteuer.
- **Kennzahlen**: Erwerbstätigenquote, Löhne, Reallöhne, Jugendarbeitslosigkeit, Fachkräftemangel, Insolvenzen, Gründungen, Konsum- und Investitionsklima, Wettbewerbsfähigkeit, S80/S20.

## Steuern mit eigener Bemessungsgrundlage (Schritt 2, `tax_bases.gd`)

- **Gewerbesteuer:** Satz × steuerpflichtige Gewinne (12 % des BIP) × Ausweichreaktion. Bremst Investitionen ähnlich wie die Körperschaftsteuer.
- **Vermögensteuer:** Satz × Nettovermögen der Haushalte (Vermögen/BIP je Land) × steuerpflichtiger Anteil über dem Freibetrag. Der Anteil folgt einer Pareto-Verteilung (alpha 1,5). Starke Ausweichreaktion, Investitionen sinken mit dem betroffenen Vermögensanteil.
- **Erbschaftsteuer:** Satz × jährlich vererbtes Vermögen (2 % des Vermögens) × Anteil über dem Freibetrag je Erbe.
- **Grundsteuer:** Satz × Immobilienwert (etwa 2,2 × BIP). Die Hälfte wird über die Nebenkosten innerhalb etwa eines Jahres auf die Mieten umgelegt.
- **Grundfreibetrag:** Jeder Euro mehr kostet 20 % je Steuerpflichtigem (Erwerbstätige und Rentner). Die Entlastung verteilt sich gleichmäßiger als die Steuer selbst.
- **Kalibrierung:** Ein Erhebungsfaktor je Steuer und Land sorgt dafür, dass die echten Einnahmen 2023 herauskommen. Diese Einnahmen steckten vorher in den sonstigen Einnahmen.
- **Refinanzierung:** Pro Monat wird der Anteil (Schulden / Laufzeit + Neuverschuldung) / Schulden zum aktuellen Anleihezins neu finanziert. Die Laufzeit je Land steht in budget.json (debt_maturity).

## Außenhandel, Sanktionen und Krieg (Schritt 5, `src/sim/diplomacy/diplomacy_system.gd`)

- **Handel:** Jedes Land exportiert einen festen Anteil an jedes andere Spielland (`data/diplomacy/diplomacy.json`, `trade_shares`).
  - Ausfall = Summe über Partner (Anteil × Sperre). Die Sperre ist 1 bei Krieg, 0,25 / 0,6 / 0,95 je Sanktionsstufe, −0,08 bei einem Handelsabkommen.
  - Mit der Zeit finden bis zu 40 % des Ausfalls neue Abnehmer.
  - Der Ausfall senkt die Exporte (Mod `trade`) und die Lieferfähigkeit importabhängiger Branchen.
  - Der Unterschied zwischen schnellem und langsamem Ausfall treibt kurzzeitig die Inflation (Lieferengpässe).
- **Krieg:**
  - Einsatzkosten 0,6 / 2 / 5 % des Potenzial-BIP je Mobilmachungsstufe. Sie gehen in die Nachfrage der Rüstungsbranche.
  - Monatlich werden 0,08 % des Kapitals zerstört, dazu 0,8 % × besetzter Anteil.
  - Kriege treiben den Energie-Weltmarktpreis, abhängig vom BIP-Anteil der kriegführenden Länder.
- **Wiederaufbau:** 2,5 % der Schäden pro Monat (im Krieg 40 % davon). Der Staat zahlt 40 % (Posten `rebuild`, Nachfrage vor allem Bau), den Rest tragen die Unternehmensinvestitionen.
- **Flüchtlinge:**
  - Abfluss 0,03 % der Bevölkerung pro Monat im Krieg plus 1,5 % × besetzter Anteil.
  - 55 % bleiben in Spielländern, verteilt nach Bevölkerung, Handelsnähe und EU.
  - Kosten 14.000 € pro Kopf und Jahr. Die Mieten steigen um 1,5 % je 1 % der Bevölkerung.
  - 3 % pro Monat finden Arbeit; nach dem Krieg kehren 2,5 % pro Monat zurück.
- **Mobilmachung:** Reservisten = Wehrpflicht-Anteil × (Stufenfaktor − 1) × 35 %. Sie fehlen am Arbeitsmarkt, Bau, Logistik, Bergbau und Industrie überdurchschnittlich (`DRAFT_WEIGHT`).

## Abgleich mit der Literatur (Dezember 2026)

Geprüft mit `tools/econ/multiplier_probe.gd`. Gezeigt wird die Abweichung zur Basis im 1. / 3. / 5. Jahr; das Land steuert der Spieler, die KI greift nicht ein.

| Maßnahme | Modell (Deutschland) | Literatur |
| --- | --- | --- |
| Investitionen +1 % des BIP | BIP +0,5 / +0,4 / +0,6 % | Multiplikator im Euroraum etwa 1 über 3 Jahre (IWF WP 19/141), offene Volkswirtschaften eher 0,5 bis 0,8 im 1. Jahr |
| Mehrwertsteuer +2 Punkte | Inflation +1,3 Pp. einmalig, BIP −0,4 % im 1. Jahr | Weitergabe an die Preise 70 bis 90 %, Multiplikator 0,3 bis 0,7 |
| Leitzins +1 Punkt | BIP −0,5 % nach 1 Jahr, Inflation −0,1 bis −0,2 Pp. | EZB-Modelle: BIP −0,3 bis −0,7 %, Inflation −0,2 bis −0,4 Pp. nach 2 Jahren |
| Phillips-Kurve | 0,3 Pp. Inflation je 1 % Produktionslücke | flach (EZB-Forschungsbulletin 2026) |

Was übernommen und was angepasst wurde:

- **Dämpfung:** Die Rückkehr zum Potenzial hat jetzt ein Dämpfungsglied, nämlich die Änderung der Produktionslücke. Vorher schoss die Wirtschaft nach Schocks über das Ziel hinaus.
- **Geldpolitik:** Sie wirkt zusätzlich direkt auf die Inflation, mit −0,25 Pp. je Punkt realem Leitzins über dem Ausgangswert. Das bildet den Wechselkurs- und den Erwartungskanal ab.
- **Lohngesetze:** Neue Wirkungen `low_wage` und `labor_cost`.
  - Der Lohnzuschlag geht beim Mindestlohn an die unteren Einkommensgruppen, bei Tarif- und Arbeitszeitgesetzen an alle.
  - 70 % davon tragen die Gewinne, etwa 30 % werden über die Preise weitergegeben.
  - Weniger Gewinn bedeutet weniger Investitionen (Faktor 0,8 auf die Gewinnquote).
  - Beschäftigungsverluste wirken über die strukturelle Arbeitslosigkeit, und arbeitsintensive Branchen (Handel, Gastgewerbe) bekommen mehr Insolvenzen.
- **Mietendeckel:** Die Mieten folgen langsam dem gesetzlichen Ziel. Weil die Investitionen fallen, wird weniger gebaut.

## Harte Folgen falscher Politik (`PoliticsSystem.consequences`)

Eigene Faustformeln, monatlich zu 10 % eingeblendet, wirken über `CountryState.mod()` (Ablage `politics.fx`):

- Abgabendruck Arbeit A = max(0, 5·ΔEinkommensteuer + 4·ΔSozialbeiträge + 2·ΔErbschaftsteuer + 25·ΔVermögensteuer) (Δ gegenüber Start, als Anteil).
- Abwanderung E = 0,5·A + 0,6·max(0, ALQ − 7)/10 + 0,5·max(0, Unruhe − 12)/40, höchstens 1,5.
  Folgen: Bevölkerungswachstum −0,35·E Pp./Jahr, Arbeitskräfte −1,5·E %, Produktivität −0,04·E Pp.
- Kapitalflucht K = max(0, 4·ΔKörperschaftsteuer + 1,5·ΔKapitalertragsteuer + 40·ΔVermögensteuer + 3·ΔGewerbesteuer) + 0,5·Unruheanteil.
  Folgen: Investitionen −4·K %, Vertrauen −0,012·K, Produktivität −0,03·K Pp.
- Unruhe zusätzlich +150·(Gini − Gini zum Start) und +0,8 je Prozentpunkt Inflation über 4 %.

Beispiel Deutschland, Einkommen- und Körperschaftsteuer je +12 Pp.: nach 2 Jahren Abwanderung 0,5, Kapitalflucht 0,7, Bevölkerung −0,17 %, Investitionen −25 %.

## Neue Gesetze, Prüfwerte (Deutschland, nach 3 Jahren, `tools/econ/law_probe2.gd`)

| Gesetz | BIP | Sonstiges |
| --- | --- | --- |
| Frührente abschaffen | +0,8 % | Defizit −0,6 % des BIP, Unruhe +11 |
| Lohnfortzahlung streichen | +0,4 % | Investitionen +1,4 %, Konsum −0,3 %, Unruhe +11 |
| Zwei Feiertage weniger | +0,5 % | Unruhe +5 |
| Agrarsubventionen streichen | −0,2 % | Inflation im 1. Jahr +0,6 Pp., Exporte −0,3 % |
| Industriestrompreis | +0,1 % | Exporte +0,5 %, Defizit +0,2 % des BIP |
| Schwaches Kartellrecht | −0,2 % | Inflation im 1. Jahr +0,4 Pp. |
| Fachkräfteeinwanderung erleichtern | +0,65 % | Bevölkerung +0,15 % |
| 30 Tage Urlaub | −0,9 % | Investitionen −1,6 % |

## Überarbeitung Realismus (09.12.2026)

Geprüft mit `tools/econ/reform_probe.gd` (Deutschland, 10 Jahre, Abweichung zur Basis) und `tests/simulation/test_realism.gd`.

| Baustein | Umsetzung | Quelle |
| --- | --- | --- |
| Lohnbildung | Lohnquote reagiert: −0,35 Pp. reales Lohnwachstum je Pp. Arbeitslosigkeit über dem Gleichgewicht, 60 % einer Inflationsüberraschung werden nachgeholt, Rückkehr zur normalen Lohnquote mit 15 % pro Jahr, höchstens ±8 Punkte. Steigende Lohnquote: 40 % gehen über Lohnstückkosten in die Inflation, +0,4 Pp. Arbeitslosigkeit je Punkt Lohnquote, Gewinne sinken entsprechend. | ECB Occasional Paper 232 (Panel: −0,32 bis −0,36, vergangene Inflation 0,4) |
| Produktivität durch Politik | Abnehmende Erträge: Wachstumsbeitrag × (1 − Vorsprung / 20 %). Verschlechterungen wirken voll. | OECD STI WP 2001/3 (öffentliche Forschung: Elastizität 0,17), Bom/Ligthart (öffentliches Kapital 0,08) |
| Einkommensteuer | Bemessung × (Netto-Anteil / Start)^0,25, Netto-Anteil = 1 − Steuer − Sozialbeiträge (weich begrenzt). Ertragsmaximum für Deutschland bei etwa 60 % Durchschnittssatz. Sozialbeiträge mit 0,1. | Saez/Slemrod/Giertz 2012 (0,25 als Mittelwert) |
| Kalte Progression | Ohne Anpassung steigt das Einkommensteueraufkommen um 0,9 % je Pp. Inflation (Gesetz `tax_indexation`). | Aufkommenselastizität der Lohnsteuer knapp 2 |
| Investitionen | Akzelerator 1,2 × Auslastung (0,85 bis 1,12) und abnehmender Kapitalertrag (Kapital/Potenzial im Verhältnis zu 3)^−1,2. | Neoklassische Investitionstheorie; Nutzerkosten-Elastizität −2,1 (Chodorow-Reich u. a., NBER TPE 40) als Obergrenze für die Steuerwirkung |
| BIP-Anteile | Die Selbstkorrektur zum Potenzial wirkt über Konsum und Investitionen statt als eigener Posten. Der Rest „Lager und Abgleich“ ist beim Start geeicht und bleibt konstant. | |
| Streiks | 0,04 % + Unruhe/25.000 des Monats, höchstens 0,4 % (vorher bis 3 %). | |
| Arbeitslosigkeit | Strukturelle Arbeitslosigkeit mindestens 2 % (friktionell). | |
| Mindestlohn | Strukturelle Arbeitslosigkeit je Stufe 0,05 / 0,2 / 0,3 / 0,4 / 0,55 / 0,75 / 1,5. | IZA Policy Paper 145: Einführung 2015 insgesamt −0,5 % Beschäftigung, vor allem Minijobs |
| Rentenalter | 1,1 % mehr Arbeitskräfte je Jahr (vorher 1,5). | Staubli/Zweimüller, IZA DP 5863: +7 / +10 Pp. Beschäftigung der Betroffenen |
| Rentenanpassung | Gesetz `pension_indexation`: Löhne, Mischindex, Preise. Bei Preisindexierung sinkt das tatsächliche Rentenniveau mit dem Reallohnwachstum. | |
| Neue Gesetze | `tax_indexation`, `pension_indexation`, `wage_pact` (Bündnis für Arbeit, Lohnkontrolle, Lohnindexierung), `ip_box` (Patentbox). 152 Gesetze. | |

Prüfwerte nach 5 Jahren (Deutschland): Mindestlohn 70 % BIP −1,0 %, Arbeitslosigkeit +1,0; Lohnleitlinien BIP +0,3 %, Arbeitslosigkeit −0,3; keine Tarifanpassung Einnahmen +1,2 %; Infrastruktur +3 % des BIP BIP +1,7 %.
