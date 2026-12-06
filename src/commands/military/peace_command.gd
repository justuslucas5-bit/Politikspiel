class_name PeaceCommand
extends Command
## Friedensangebot ohne Gebietsänderungen ("weißer Frieden"). Der Gegner nimmt an, wenn er
## den Krieg nicht klar gewinnt. Besetzte Gebiete werden zurückgegeben.

var target: String


func _init(p_country: String, p_target: String) -> void:
	country_id = p_country
	target = p_target


func validate(state: GameState, defs: Definitions) -> String:
	if not state.at_war(country_id, target):
		return "Mit diesem Land herrscht kein Krieg"
	var score := war_score(state, defs, target, country_id)
	if score > 15.0 and not state.is_player(target):
		return "%s lehnt ab: Sie glauben, den Krieg zu gewinnen (Kriegslage aus ihrer Sicht %+d)." % [
			state.country(target).name, roundi(score)]
	return ""


func execute(state: GameState, defs: Definitions) -> void:
	MilitarySystem.new(defs).end_wars_between(state, country_id, target)
	state.add_event(country_id, "Frieden zwischen %s und %s. Besetzte Gebiete werden zurückgegeben." % [
		state.country(country_id).name, state.country(target).name], 1)


## Kriegslage aus Sicht von a gegen b: besetzte Gebiete und Verluste (-100 bis +100).
static func war_score(state: GameState, defs: Definitions, a: String, b: String) -> float:
	var mil := MilitarySystem.new(defs)
	var occ := (mil.occupied_share(state, b) - mil.occupied_share(state, a)) * 100.0
	var la := float(state.country(a).military["losses"])
	var lb := float(state.country(b).military["losses"])
	var loss := (lb - la) / maxf(1000.0, la + lb) * 30.0
	return clampf(occ + loss, -100.0, 100.0)


func describe(_defs: Definitions) -> String:
	return "%s: Friedensangebot an %s" % [country_id, target]
