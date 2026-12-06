class_name ChangeLawCommand
extends Command
## Bringt eine Gesetzesänderung ins Parlament (eine Stufe). Kostet politisches Kapital.
## Ohne Mehrheit scheitert das Gesetz, ein Drittel des Kapitals ist trotzdem weg.
## In Ländern mit Sonderrecht (z. B. Frankreich) kann die Regierung per Dekret durchregieren.

var law_id: String
var level: int
var decree: bool


func _init(p_country: String, p_law: String, p_level: int, p_decree: bool = false) -> void:
	country_id = p_country
	law_id = p_law
	level = p_level
	decree = p_decree


func validate(state: GameState, defs: Definitions) -> String:
	var c := state.country(country_id)
	if c == null or c.politics.is_empty():
		return "Unbekanntes Land"
	if not defs.law_index.has(law_id):
		return "Unbekanntes Gesetz"
	var law: Dictionary = defs.law_index[law_id]
	var cur := int(c.politics["laws"][law_id])
	if level < 0 or level >= (law["levels"] as Array).size():
		return "Diese Stufe gibt es nicht"
	if level == cur:
		return "%s ist bereits so geregelt" % law["name"]
	if absi(level - cur) != 1:
		return "Gesetze lassen sich nur eine Stufe auf einmal ändern"
	var since := state.date.month_index() - int(c.politics["law_changed"].get(law_id, -999))
	if since < PoliticsSystem.LAW_COOLDOWN_MONTHS:
		return "%s wurde gerade erst geändert. Noch %d Monate warten." % [law["name"], PoliticsSystem.LAW_COOLDOWN_MONTHS - since]
	var ps := PoliticsSystem.new(defs)
	var cost := ps.law_cost(c, law_id) * (1.5 if decree else 1.0)
	if float(c.politics["capital"]) < cost:
		return "Zu wenig politisches Kapital (%d nötig, %d vorhanden)" % [ceili(cost), floori(float(c.politics["capital"]))]
	if decree and not defs.government_types[c.politics["gov_type"]]["decree"]:
		return "Diese Regierungsform erlaubt kein Regieren per Dekret"
	return ""


func execute(state: GameState, defs: Definitions) -> void:
	var c := state.country(country_id)
	var ps := PoliticsSystem.new(defs)
	var law: Dictionary = defs.law_index[law_id]
	var from := int(c.politics["laws"][law_id])
	var cost := ps.law_cost(c, law_id)
	var result := ps.tally(c, law_id, level)
	var lname: String = law["levels"][level]["name"]
	if decree:
		cost *= 1.5
		result["passed"] = true
		ps.apply_law(state, c, law_id, level)
		# Durchregieren ohne Abstimmung verärgert die Bevölkerung
		for gid in c.groups:
			c.groups[gid]["satisfaction"] = maxf(0.0, float(c.groups[gid]["satisfaction"]) - 2.0)
		c.politics["unrest"] = float(c.politics["unrest"]) + 4.0
		ps.record_vote(state, c, law_id, from, level, result, "decree")
		state.add_event(c.id, "%s per Dekret durchgesetzt: %s. Die Opposition ist empört." % [law["name"], lname],
			1 if state.is_player(c.id) else 0)
	elif result["passed"]:
		ps.apply_law(state, c, law_id, level)
		ps.record_vote(state, c, law_id, from, level, result, "vote")
		state.add_event(c.id, "Parlament beschließt %s: %s (%d zu %d Stimmen)." % [law["name"], lname, result["yes"], result["no"]],
			0)
	else:
		cost /= 3.0
		ps.record_vote(state, c, law_id, from, level, result, "vote")
		state.add_event(c.id, "%s gescheitert: nur %d Ja- gegen %d Nein-Stimmen." % [law["name"], result["yes"], result["no"]],
			1 if state.is_player(c.id) else 0)
	c.politics["capital"] = maxf(0.0, float(c.politics["capital"]) - cost)


func describe(defs: Definitions) -> String:
	var law: Dictionary = defs.law_index[law_id]
	return "%s: %s -> %s%s" % [country_id, law["name"], law["levels"][level]["name"], " (Dekret)" if decree else ""]
