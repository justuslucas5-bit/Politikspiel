class_name IntroduceBillCommand
extends Command
## Bringt eine Gesetzesvorlage oder ein Reformpaket ins Parlament. Abgestimmt wird im Folgemonat
## (Pakete mit mehr als zwei Änderungen nach zwei Monaten). Siehe Legislation.

var items: Array      ## [{"law": id, "level": n}, ...]
var title: String


func _init(p_country: String, p_items: Array, p_title: String = "") -> void:
	country_id = p_country
	items = p_items
	title = p_title


func validate(state: GameState, defs: Definitions) -> String:
	var c := state.country(country_id)
	if c == null or c.politics.is_empty():
		return "Unbekanntes Land"
	var lg := Legislation.new(defs)
	var err := lg.validate_items(c, items, state)
	if err != "":
		return err
	if lg.open_bills(c).size() >= Legislation.MAX_OPEN_BILLS:
		return "Es liegen schon %d Vorlagen im Parlament" % Legislation.MAX_OPEN_BILLS
	var k := lg.cost(c, items)
	if float(c.politics["capital"]) < k:
		return "Zu wenig politisches Kapital (%d nötig, %d vorhanden)" % [ceili(k), floori(float(c.politics["capital"]))]
	return ""


func execute(state: GameState, defs: Definitions) -> void:
	var c := state.country(country_id)
	var lg := Legislation.new(defs)
	var t := title
	if t == "":
		t = lg.item_text(c, items[0]) if items.size() == 1 else "Reformpaket mit %d Gesetzen" % items.size()
	lg.introduce(state, c, items, t)


func describe(defs: Definitions) -> String:
	return "%s: Vorlage %s (%d Änderungen)" % [country_id, title, items.size()]
