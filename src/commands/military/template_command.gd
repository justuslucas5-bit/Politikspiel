class_name TemplateCommand
extends Command
## Legt eine Divisionsvorlage an oder ändert sie (Zusammensetzung aus Bataillonen, höchstens 12).
## Bestehende Divisionen behalten ihre Zusammensetzung.

const MAX_BATTALIONS := 12

var template_id: String
var tname: String
var battalions: Dictionary


func _init(p_country: String, p_template: String, p_name: String, p_battalions: Dictionary) -> void:
	country_id = p_country
	template_id = p_template
	tname = p_name
	battalions = p_battalions.duplicate()


func validate(state: GameState, defs: Definitions) -> String:
	var c := state.country(country_id)
	if c == null or c.military.is_empty():
		return "Unbekanntes Land"
	if tname.strip_edges() == "":
		return "Die Vorlage braucht einen Namen"
	var n := 0
	for b in battalions:
		if not defs.battalions.has(b):
			return "Unbekannter Bataillonstyp"
		if int(battalions[b]) < 0:
			return "Ungültige Anzahl"
		n += int(battalions[b])
	if n == 0:
		return "Eine Division braucht mindestens ein Bataillon"
	if n > MAX_BATTALIONS:
		return "Höchstens %d Bataillone je Division" % MAX_BATTALIONS
	return ""


func execute(state: GameState, _defs: Definitions) -> void:
	var c := state.country(country_id)
	var clean := {}
	for b in battalions:
		if int(battalions[b]) > 0:
			clean[b] = int(battalions[b])
	c.military["templates"][template_id] = {"name": tname.strip_edges(), "battalions": clean}


func describe(_defs: Definitions) -> String:
	return "%s: Divisionsvorlage %s" % [country_id, tname]
