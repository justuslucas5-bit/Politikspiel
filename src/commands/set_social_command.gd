class_name SetSocialCommand
extends Command
## Ändert ein Sozialgesetz: Rentenalter, Rentenniveau, Regelsatz der Grundsicherung, Anspruchsregeln,
## Höhe oder Dauer des Arbeitslosengeldes, Kindergeld. Regeln wie bei Steuern: begrenzter Schritt
## je Beschluss, ein Quartal Sperrfrist, kostet politisches Kapital, Koalitionspartner können blockieren.

const LAW_DRIVEN: PackedStringArray = ["social", "pensions"]

var key: String
var value: float


func _init(p_country: String, p_key: String, p_value: float) -> void:
	country_id = p_country
	key = p_key
	value = p_value


func validate(state: GameState, defs: Definitions) -> String:
	var c := state.country(country_id)
	if c == null:
		return "Unbekanntes Land"
	if not defs.social_lever_index.has(key):
		return "Unbekanntes Sozialgesetz"
	if c.social.is_empty():
		return "Sozialstaat noch nicht bereit"
	var lv: Dictionary = defs.social_lever_index[key]
	var name: String = lv["name"]
	var social := SocialSystem.new(defs)
	if absf(value - float(c.social["law"][key])) < 0.0001:
		return "%s ist bereits so eingestellt" % name
	var r := social.lever_range(c, key)
	if value < r.x - 0.0001 or value > r.y + 0.0001:
		return "%s: pro Beschluss nur zwischen %s und %s" % [name, social.format_value(key, r.x), social.format_value(key, r.y)]
	var wait := FiscalRules.cooldown_left(state, c, "social_" + key)
	if wait > 0:
		return "%s wurde gerade erst geändert. Nächste Änderung in %d Monat%s möglich." % [name, wait, "" if wait == 1 else "en"]
	var cost := FiscalRules.social_cost(c, key, social.cost_delta(c, key, value), value)
	if cost > FiscalRules.capital(c) + 0.001:
		return "Zu wenig politisches Kapital für %s (%d nötig)" % [name, ceili(cost)]
	return ""


func execute(state: GameState, defs: Definitions) -> void:
	var c := state.country(country_id)
	var social := SocialSystem.new(defs)
	FiscalRules.mark_changed(state, c, "social_" + key)
	var old := float(c.social["law"][key])
	# Rentengesetze und Grundsicherungsregeln sind große Reformen: Abstimmung im Parlament
	if Parliament.is_major_social(key):
		var what := "%s auf %s" % [defs.social_lever_index[key]["name"], social.format_value(key, value)]
		if not Parliament.vote(state, c, what, "econ", social.econ_position(c, key, old), social.econ_position(c, key, value)):
			return
	FiscalRules.pay(c, FiscalRules.social_cost(c, key, social.cost_delta(c, key, value), value))
	apply_value(state, defs, c, key, value)
	News.policy_changed(state, c, String(defs.social_lever_index[key]["name"]), social.format_value(key, old), social.format_value(key, value), value > old)


## Setzt den Wert ohne Abstimmung und ohne Kosten (auch für beschlossene Gesetzesvorlagen)
static func apply_value(state: GameState, defs: Definitions, c: CountryState, p_key: String, p_value: float) -> void:
	var social := SocialSystem.new(defs)
	FiscalRules.mark_changed(state, c, "social_" + p_key)
	Coalition.apply_conflicts(state, c, Coalition.social_conflicts(c, social, p_key, p_value), defs.social_lever_index[p_key]["name"])
	c.social["law"][p_key] = p_value


func describe(defs: Definitions) -> String:
	return "%s: %s auf %s" % [country_id, defs.social_lever_index[key]["name"], SocialSystem.new(defs).format_value(key, value)]
