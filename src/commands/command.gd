class_name Command
extends RefCounted
## Basis für alle Spielbefehle. Spieler und KI ändern den Spielzustand nur über Befehle.
## Vorteil: ein einziger Weg für alle Änderungen, prüfbar und protokollierbar.

var country_id: String = ""


## Prüft den Befehl. Leerer Text = in Ordnung, sonst Fehlermeldung für den Spieler.
func validate(_state: GameState, _defs: Definitions) -> String:
	return ""


## Führt den Befehl aus. Wird nur aufgerufen, wenn validate() nichts beanstandet.
func execute(_state: GameState, _defs: Definitions) -> void:
	pass


## Kurzbeschreibung für das Protokoll.
func describe(_defs: Definitions) -> String:
	return "Befehl"
