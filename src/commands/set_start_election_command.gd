class_name SetStartElectionCommand
extends Command
## Freie Startkonfiguration: Der Spieler legt zu Spielbeginn das Ergebnis der letzten Wahl selbst fest
## (Stimmenanteile und Wahlbeteiligung). Die Sitze werden nach dem Wahlverfahren des Landes berechnet,
## die Umfragen starten beim eingestellten Ergebnis. Danach folgt die freie Regierungsbildung.

var votes: Dictionary
var turnout: float


func _init(p_country: String, p_votes: Dictionary, p_turnout: float) -> void:
	country_id = p_country
	votes = p_votes.duplicate()
	turnout = p_turnout


func validate(state: GameState, _defs: Definitions) -> String:
	var c := state.country(country_id)
	if c == null or c.politics.is_empty():
		return "Unbekanntes Land"
	if not (state.date.year == 2025 and state.date.month == 1) or not FormGovernmentCommand.can_form(state, c):
		return "Das Wahlergebnis kann nur zu Spielbeginn festgelegt werden."
	if turnout < 20.0 or turnout > 100.0:
		return "Wahlbeteiligung muss zwischen 20 und 100 % liegen"
	var sum := 0.0
	for pid in votes:
		if not c.politics["parties"].has(pid):
			return "Unbekannte Partei"
		if float(votes[pid]) < 0.0:
			return "Negative Stimmenanteile sind nicht möglich"
		sum += float(votes[pid])
	if sum <= 0.0:
		return "Mindestens eine Partei braucht Stimmen"
	return ""


## Sitze für ein Wahlergebnis (für die Vorschau in der Oberfläche)
static func seats_for(defs: Definitions, c: CountryState, p_votes: Dictionary) -> Dictionary:
	var norm := _normalize(c, p_votes)
	return PoliticsSystem.new(defs).allocate_seats(c.politics, norm)


static func _normalize(c: CountryState, p_votes: Dictionary) -> Dictionary:
	var sum := 0.0
	for pid in c.politics["parties"]:
		sum += float(p_votes.get(pid, 0.0))
	var out := {}
	for pid in c.politics["parties"]:
		out[pid] = float(p_votes.get(pid, 0.0)) / maxf(0.0001, sum) * 100.0
	return out


func execute(state: GameState, defs: Definitions) -> void:
	var c := state.country(country_id)
	var p := c.politics
	var norm := _normalize(c, votes)
	var seats := PoliticsSystem.new(defs).allocate_seats(p, norm)
	for pid in p["parties"]:
		var pa: Dictionary = p["parties"][pid]
		pa["seats"] = int(seats[pid])
		pa["last_vote"] = norm[pid]
		pa["poll"] = norm[pid]
		pa["base"] = log(maxf(0.003, norm[pid] / 100.0))
		pa["attr"] = 0.0
		pa["drift"] = 0.0
	p["turnout"] = turnout
	p["custom_start"] = true
	var hist: Array = p["elections"]
	hist.append({"date": state.date.format_month(), "votes": norm, "seats": seats, "government": [], "head": "", "custom": true})
	state.add_event(c.id, "Eigene Startlage: Wahlergebnis festgelegt, Wahlbeteiligung %s %%." % Fmt.number(turnout, 1), 0)


func describe(_defs: Definitions) -> String:
	return "%s: Startwahl festgelegt" % country_id
