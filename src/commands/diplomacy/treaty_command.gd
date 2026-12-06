class_name TreatyCommand
extends Command
## Vertrag vorschlagen oder kündigen: Handelsabkommen, Militärkooperation, Beistandspakt.
## Das andere Land stimmt zu, wenn die Beziehung gut genug ist und es zu seiner Außenpolitik passt.

const CAPITAL_COST := 5.0

var partner: String
var type: String
var cancel: bool


func _init(p_country: String, p_partner: String, p_type: String, p_cancel: bool = false) -> void:
	country_id = p_country
	partner = p_partner
	type = p_type
	cancel = p_cancel


func validate(state: GameState, defs: Definitions) -> String:
	var c := state.country(country_id)
	var p := state.country(partner)
	if c == null or p == null or partner == country_id:
		return "Unbekanntes Land"
	var tt: Dictionary = defs.diplomacy["treaty_types"].get(type, {})
	if tt.is_empty():
		return "Unbekannte Vertragsart"
	var exists := DiplomacySystem.has_treaty(state, country_id, partner, type)
	if cancel:
		return "" if exists else "Es gibt keinen solchen Vertrag"
	if exists:
		return "Dieser Vertrag besteht bereits"
	if state.at_war(country_id, partner):
		return "Mit einem Kriegsgegner gibt es keine Verträge"
	if type == "trade" and DiplomacySystem.in_org(state, "EU", country_id) and DiplomacySystem.in_org(state, "EU", partner):
		return "Innerhalb der EU gilt bereits der Binnenmarkt."
	if DiplomacySystem.sanction(state, country_id, partner) > 0 or DiplomacySystem.sanction(state, partner, country_id) > 0:
		return "Solange Sanktionen gelten, gibt es keinen Vertrag."
	if state.is_player(country_id) and not c.politics.is_empty() and float(c.politics["capital"]) < CAPITAL_COST:
		return "Zu wenig politisches Kapital (%d nötig)." % int(CAPITAL_COST)
	if not state.is_player(partner):
		var rel := DiplomacySystem.relation(state, country_id, partner)
		var need := float(tt["min_relation"])
		var pers: Dictionary = defs.diplomacy.get("personality", {}).get(partner, {"intervention": 0.3, "trade": 0.6})
		if type == "trade":
			need -= 15.0 * float(pers.get("trade", 0.6))
		elif type == "alliance":
			if float(pers.get("intervention", 0.3)) < 0.2:
				return "%s ist neutral und schließt keine Beistandspakte." % p.name
			if not state.enemies_of(country_id).is_empty():
				return "%s will nicht in unseren laufenden Krieg hineingezogen werden." % p.name
		if rel < need:
			return "%s lehnt ab: Die Beziehung (%d) reicht nicht, nötig sind %d." % [p.name, roundi(rel), roundi(need)]
	return ""


func execute(state: GameState, defs: Definitions) -> void:
	var c := state.country(country_id)
	var d := DiplomacySystem.data(state)
	var name: String = defs.diplomacy["treaty_types"][type]["name"]
	var pk := DiplomacySystem.pair(country_id, partner)
	if cancel:
		var keep := []
		for t in d["treaties"]:
			var same: bool = t["type"] == type and ((t["a"] == country_id and t["b"] == partner) or (t["a"] == partner and t["b"] == country_id))
			if not same:
				keep.append(t)
		d["treaties"] = keep
		d["bonus"][pk] = float(d["bonus"].get(pk, 0.0)) - 10.0
		state.add_event(partner, "%s kündigt den Vertrag '%s' mit %s." % [c.name, name, state.country(partner).name], 1)
		return
	if state.is_player(country_id) and not c.politics.is_empty():
		c.politics["capital"] = float(c.politics["capital"]) - CAPITAL_COST
	d["treaties"].append({"type": type, "a": country_id, "b": partner, "since": state.date.month_index()})
	DiplomacySystem.touch(state, country_id, partner)
	state.add_event(country_id, "%s und %s schließen einen Vertrag: %s." % [c.name, state.country(partner).name, name], 1)
	if not state.is_player(country_id):
		state.add_event(partner, "%s und %s schließen einen Vertrag: %s." % [c.name, state.country(partner).name, name], 1)


func describe(_defs: Definitions) -> String:
	return "%s: %s %s mit %s" % [country_id, "kündigt" if cancel else "schließt", type, partner]
