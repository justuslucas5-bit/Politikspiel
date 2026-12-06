class_name StateVisitCommand
extends Command
## Staatsbesuch: verbessert die Beziehung für einige Zeit. Höchstens alle sechs Monate je Land.

const CAPITAL_COST := 4.0
const BONUS := 12.0
const COOLDOWN := 6

var partner: String


func _init(p_country: String, p_partner: String) -> void:
	country_id = p_country
	partner = p_partner


func validate(state: GameState, _defs: Definitions) -> String:
	var c := state.country(country_id)
	if c == null or state.country(partner) == null or partner == country_id:
		return "Unbekanntes Land"
	if state.at_war(country_id, partner):
		return "Mitten im Krieg gibt es keinen Staatsbesuch"
	var last := int(DiplomacySystem.data(state).get("visits", {}).get(country_id + ">" + partner, -99))
	if state.date.month_index() - last < COOLDOWN:
		return "Der letzte Besuch ist noch keine sechs Monate her."
	if not c.politics.is_empty() and float(c.politics["capital"]) < CAPITAL_COST:
		return "Zu wenig politisches Kapital (%d nötig)." % int(CAPITAL_COST)
	return ""


func execute(state: GameState, _defs: Definitions) -> void:
	var c := state.country(country_id)
	var d := DiplomacySystem.data(state)
	if not c.politics.is_empty():
		c.politics["capital"] = float(c.politics["capital"]) - CAPITAL_COST
	var pk := DiplomacySystem.pair(country_id, partner)
	d["bonus"][pk] = float(d["bonus"].get(pk, 0.0)) + BONUS
	d.get_or_add("visits", {})[country_id + ">" + partner] = state.date.month_index()
	state.add_event(country_id, "Staatsbesuch in %s: Die Beziehungen verbessern sich." % state.country(partner).name, 0)


func describe(_defs: Definitions) -> String:
	return "%s: Staatsbesuch in %s" % [country_id, partner]
