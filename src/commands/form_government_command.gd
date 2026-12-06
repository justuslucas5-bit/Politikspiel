class_name FormGovernmentCommand
extends Command
## Regierungsbildung durch den Spieler: zu Spielbeginn und nach jeder Wahl im eigenen Land.
## Die größte Partei der Koalition stellt den Regierungschef. Jede Kombination ist erlaubt:
## ungewöhnliche Bündnisse starten mit schlechtem Koalitionsklima, Minderheitsregierungen haben es
## schwer (Abstimmungen, höhere Kosten, Misstrauensvoten).

var parties: Array


func _init(p_country: String, p_parties: Array) -> void:
	country_id = p_country
	parties = p_parties.duplicate()


func validate(state: GameState, _defs: Definitions) -> String:
	var c := state.country(country_id)
	if c == null or c.politics.is_empty():
		return "Unbekanntes Land"
	if not can_form(state, c):
		return "Eine Regierung kann nur zu Spielbeginn oder nach einer Wahl gebildet werden."
	return Coalition.check_members(c, parties)


static func can_form(state: GameState, c: CountryState) -> bool:
	return state.date.month_index() <= int(c.flags.get("formation_until", -1))


func execute(state: GameState, defs: Definitions) -> void:
	var c := state.country(country_id)
	var p := c.politics
	var ranked := parties.duplicate()
	ranked.sort_custom(func(a, b): return int(p["parties"][a]["seats"]) > int(p["parties"][b]["seats"]))
	var changed: bool = ranked != p["government"]
	p["government"] = ranked
	p["head"] = ranked[0]
	p["support"] = []
	c.flags["formation_until"] = -1
	if changed:
		p["cabinet"] = PoliticsSystem.new(defs).new_cabinet(state, c)
	p["mood"] = Coalition.start_mood(c, ranked)
	# Ein Regierungsprogramm, das nicht zu einem Partner passt, verdirbt ihm die Laune
	for pid in p["mood"]:
		p["mood"][pid] = maxf(5.0, float(p["mood"][pid]) - StartProgramCommand.mood_penalty(defs, c, pid))
	p["exit_months"] = {}
	state.add_event(country_id, "Neue Regierung: %s. %s." % [PoliticsSystem.coalition_text(c), Coalition.profile_text(Coalition.profile(c))], 1)


func describe(_defs: Definitions) -> String:
	return "%s: Regierungsbildung %s" % [country_id, ", ".join(parties)]
