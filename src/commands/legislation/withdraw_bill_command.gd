class_name WithdrawBillCommand
extends Command
## Zieht eine Vorlage vor der Abstimmung zurück. Das beim Einbringen eingesetzte Kapital ist verloren.

var bill_id: int


func _init(p_country: String, p_bill: int) -> void:
	country_id = p_country
	bill_id = p_bill


func validate(state: GameState, defs: Definitions) -> String:
	var c := state.country(country_id)
	if c == null or c.politics.is_empty():
		return "Unbekanntes Land"
	var b := Legislation.new(defs).find(c, bill_id)
	if b.is_empty() or b["status"] != "reading":
		return "Diese Vorlage liegt nicht mehr im Parlament"
	return ""


func execute(state: GameState, defs: Definitions) -> void:
	var c := state.country(country_id)
	var lg := Legislation.new(defs)
	lg.withdraw(state, c, lg.find(c, bill_id))


func describe(_defs: Definitions) -> String:
	return "%s: Vorlage %d zurückziehen" % [country_id, bill_id]
