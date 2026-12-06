class_name SetProgramsCommand
extends Command
## Verteilt das Geld eines Ressorts neu auf seine Unterposten (Programme).
## Regeln: Anteile zusammen 100 %, pro Beschluss höchstens 15 Prozentpunkte Verschiebung je Programm,
## eine Neuverteilung pro Ressort und Quartal, kostet etwas politisches Kapital.

const MAX_SHIFT := 0.15
const CAPITAL_COST := 3.0

var ministry: String
var shares: Dictionary


func _init(p_country: String, p_ministry: String, p_shares: Dictionary) -> void:
	country_id = p_country
	ministry = p_ministry
	shares = p_shares.duplicate()


func validate(state: GameState, defs: Definitions) -> String:
	var c := state.country(country_id)
	if c == null:
		return "Unbekanntes Land"
	if not defs.ministry_programs.has(ministry):
		return "Dieses Ressort hat keine Unterposten"
	if ministry in SetSocialCommand.LAW_DRIVEN:
		return "Renten und Sozialleistungen werden über die Sozialgesetze gesteuert (Sozialstaat, F6)"
	var cur: Dictionary = c.programs.get(ministry, {})
	var sum := 0.0
	for pid in defs.ministry_programs[ministry]:
		var v := float(shares.get(pid, cur.get(pid, 0.0)))
		if v < -0.0001:
			return "Anteile dürfen nicht negativ sein"
		if absf(v - float(cur.get(pid, 0.0))) > MAX_SHIFT + 0.0001:
			return "%s: pro Beschluss höchstens %d Prozentpunkte Verschiebung" % [defs.program_index[pid]["name"], roundi(MAX_SHIFT * 100.0)]
		sum += v
	if absf(sum - 1.0) > 0.01:
		return "Die Anteile müssen zusammen 100 % ergeben"
	var wait := FiscalRules.cooldown_left(state, c, "prog_" + ministry)
	if wait > 0:
		return "%s wurde gerade erst neu aufgeteilt. Nächste Änderung in %d Monat(en)." % [defs.budget_name(ministry), wait]
	if FiscalRules.capital(c) < CAPITAL_COST:
		return "Zu wenig politisches Kapital (%d nötig)" % int(CAPITAL_COST)
	return ""


func execute(state: GameState, defs: Definitions) -> void:
	var c := state.country(country_id)
	var cur: Dictionary = c.programs[ministry]
	var sum := 0.0
	for pid in defs.ministry_programs[ministry]:
		cur[pid] = maxf(0.0, float(shares.get(pid, cur.get(pid, 0.0))))
		sum += float(cur[pid])
	for pid in cur:
		cur[pid] = float(cur[pid]) / sum
	FiscalRules.pay(c, CAPITAL_COST)
	FiscalRules.mark_changed(state, c, "prog_" + ministry)
	if ministry == "defense" and not c.military.is_empty():
		c.military["procurement_share"] = float(cur.get("procurement", c.military["procurement_share"]))


## Hilfsfunktion: ein Programm auf einen Anteil setzen, die anderen proportional anpassen.
static func rebalanced(current: Dictionary, prog_id: String, value: float) -> Dictionary:
	var out := current.duplicate()
	var others := 0.0
	for pid in current:
		if pid != prog_id:
			others += float(current[pid])
	out[prog_id] = value
	for pid in current:
		if pid != prog_id:
			out[pid] = float(current[pid]) / others * (1.0 - value) if others > 0.0 else (1.0 - value) / (current.size() - 1)
	return out


func describe(defs: Definitions) -> String:
	return "%s: %s neu aufgeteilt" % [country_id, defs.budget_name(ministry)]
