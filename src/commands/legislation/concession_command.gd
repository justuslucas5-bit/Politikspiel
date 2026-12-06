class_name ConcessionCommand
extends Command
## Zugeständnis an eine Partei, damit sie einer Vorlage zustimmt (z. B. Ausnahmen, Übergangsfristen,
## ein Herzensprojekt der Partei). Kostet politisches Kapital; je weiter die Partei entfernt ist, desto mehr.

var bill_id: int
var party_id: String


func _init(p_country: String, p_bill: int, p_party: String) -> void:
	country_id = p_country
	bill_id = p_bill
	party_id = p_party


func validate(state: GameState, defs: Definitions) -> String:
	var c := state.country(country_id)
	if c == null or c.politics.is_empty():
		return "Unbekanntes Land"
	var lg := Legislation.new(defs)
	var b := lg.find(c, bill_id)
	if b.is_empty() or b["status"] != "reading":
		return "Diese Vorlage liegt nicht mehr im Parlament"
	if not c.politics["parties"].has(party_id) or int(c.politics["parties"][party_id]["seats"]) == 0:
		return "Diese Partei sitzt nicht im Parlament"
	if b["concessions"].has(party_id):
		return "Dieser Partei wurde schon etwas zugesagt"
	var k := lg.concession_cost(c, b, party_id)
	if float(c.politics["capital"]) < k:
		return "Zu wenig politisches Kapital (%d nötig)" % ceili(k)
	return ""


func execute(state: GameState, defs: Definitions) -> void:
	var c := state.country(country_id)
	var lg := Legislation.new(defs)
	lg.concede(state, c, lg.find(c, bill_id), party_id)


func describe(_defs: Definitions) -> String:
	return "%s: Zugeständnis an %s für Vorlage %d" % [country_id, party_id, bill_id]
