extends Node
## Globale Signale für die Oberfläche. Panels, Karte und HUD kennen sich nicht gegenseitig,
## sie hören nur auf diese Signale. (Autoload "EventBus")

## Ein Spieltag ist vergangen (für Datum und Uhr).
signal day_passed(date: GameDate)
## Ein Monat ist durchgerechnet: Zahlen in Panels und Karte neu anzeigen.
signal month_processed(date: GameDate)
## Spieler oder KI hat etwas geändert, das sofort sichtbar sein soll.
signal state_changed
## Meldung für den Spieler. level: 0 = Info, 1 = Hinweis, 2 = Warnung
signal notification(country_id: String, text: String, level: int)
signal speed_changed(speed: int, paused: bool)
signal province_selected(province_id: int)
signal country_selected(country_id: String)
signal map_mode_changed(mode: String)
signal game_started
signal game_loaded

## Die Regierung des Spielerlandes hat gewechselt (nach einer Wahl).
signal government_changed(country_id: String, text: String)

## Der Spieler darf eine Regierung bilden (Spielbeginn oder nach einer Wahl).
signal formation_open(country_id: String)
