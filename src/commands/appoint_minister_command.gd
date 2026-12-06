class_name AppointMinisterCommand
extends Command
## Ersetzt einen Minister durch einen Kandidaten. Kostet politisches Kapital.

const COST := 8.0

var ministry: String
var minister: Dictionary


func _init(p_country: String, p_ministry: String, p_minister: Dictionary) -> void:
	country_id = p_country
	ministry = p_ministry
	minister = p_minister.duplicate()


func validate(state: GameState, _defs: Definitions) -> String:
	var c := state.country(country_id)
	if c == null or c.politics.is_empty():
		return "Unbekanntes Land"
	if not PoliticsSystem.MINISTRIES.has(ministry):
		return "Unbekanntes Ministerium"
	if not (minister.get("party", "") in c.politics["government"]):
		return "Minister müssen aus einer Regierungspartei kommen"
	if float(c.politics["capital"]) < COST:
		return "Zu wenig politisches Kapital (%d nötig)" % int(COST)
	return ""


func execute(state: GameState, _defs: Definitions) -> void:
	var c := state.country(country_id)
	var old: Dictionary = c.politics["cabinet"][ministry]
	minister["months"] = 0
	c.politics["cabinet"][ministry] = minister
	# Verliert ein Koalitionspartner ein Ressort, ist er verärgert
	var lost: String = old.get("party", "")
	if lost != minister["party"] and lost in c.politics["government"]:
		Coalition.apply_conflicts(state, c, [[lost, 3.0 * float(PoliticsSystem.MINISTRY_WEIGHT.get(ministry, 1.0))]], "das Ressort " + PoliticsSystem.MINISTRIES[ministry])
	c.politics["capital"] = float(c.politics["capital"]) - COST
	state.add_event(c.id, "%s übernimmt das Ministerium für %s von %s." % [
		minister["name"], PoliticsSystem.MINISTRIES[ministry], old["name"]], 0)


func describe(_defs: Definitions) -> String:
	return "%s: %s wird Minister für %s" % [country_id, minister.get("name", "?"), PoliticsSystem.MINISTRIES.get(ministry, ministry)]
