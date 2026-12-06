class_name Parliament
extends RefCounted
## Abstimmungen im Parlament über große Reformen. Kleine Maßnahmen (normale Steuerschritte, kleine
## Haushaltsänderungen) setzt die Regierung direkt um. Große Reformen brauchen eine Mehrheit:
## eine neue oder abgeschaffte Steuer, große Steuersprünge, große Umschichtungen im Haushalt,
## Rentengesetze. Jede Partei stimmt nach ihrer Position; auch Oppositionsparteien können zustimmen.

const BUDGET_MAJOR_PP := 0.25    ## Haushaltsänderung ab so vielen Prozentpunkten des BIP ist eine Reform
const SOCIAL_MAJOR := ["retirement_age", "pension_level", "basic_rules"]


## Vorhersage und Ergebnis einer Abstimmung über eine Bewegung auf einer Achse
static func tally_axis(c: CountryState, axis: String, old_pos: float, new_pos: float) -> Dictionary:
	var p := c.politics
	var loyalty := clampf((c.approval - 25.0) / 40.0, 0.0, 1.0)
	var mood: Dictionary = p.get("mood", {})
	var yes := 0
	var no := 0
	var by_party := {}
	for pid in p["parties"]:
		var pa: Dictionary = p["parties"][pid]
		var seats := int(pa["seats"])
		if seats == 0:
			continue
		var x := float(pa[axis])
		var u := absf(old_pos - x) - absf(new_pos - x)
		var vote: bool
		if pid == p["head"]:
			vote = true
		elif pid in p["government"]:
			# Koalitionsdisziplin: hängt von Zustimmung und Koalitionsklima ab
			var m := clampf((float(mood.get(pid, 65.0)) - 30.0) / 50.0, 0.0, 1.0)
			vote = u > -(0.15 + 0.3 * loyalty + 0.3 * m)
		elif pid in p.get("support", []):
			vote = u > -0.15
		else:
			# Opposition stimmt zu, wenn die Reform sie deutlich näher an ihr Programm bringt
			vote = u > 0.5 * absf(new_pos - old_pos) + 0.02
		by_party[pid] = vote
		if vote:
			yes += seats
		else:
			no += seats
	return {"yes": yes, "no": no, "passed": yes * 2 > int(p["seats_total"]), "by_party": by_party}


static func is_major_tax(defs: Definitions, c: CountryState, tax_id: String, rate: float) -> bool:
	var old := float(c.taxes.get(tax_id, 0.0))
	if (old <= 0.0) != (rate <= 0.0):
		return true    # Steuer einführen oder abschaffen
	return absf(rate - old) > 0.5 * FiscalRules.tax_step(defs, tax_id) + 0.00001


static func is_major_budget(c: CountryState, item: String, pct: float) -> bool:
	return absf(pct - float(c.budget.get(item, 0.0))) > BUDGET_MAJOR_PP + 0.0001


static func is_major_allowance(defs: Definitions, c: CountryState, id: String, value: float) -> bool:
	return absf(value - float(c.allowances.get(id, 0.0))) > float(defs.allowance_index[id]["step"]) + 0.5


static func is_major_social(key: String) -> bool:
	return key in SOCIAL_MAJOR


## Abstimmung durchführen. Gibt true zurück, wenn angenommen. In der Vorschau gilt die Reform als
## angenommen (die Vorschau zeigt die Wirkung, falls sie durchkommt).
static func vote(state: GameState, c: CountryState, what: String, axis: String, old_pos: float, new_pos: float) -> bool:
	if state.world.get("skip_votes", false) or c.politics.is_empty():
		return true
	var gt_decree := false
	var t := tally_axis(c, axis, old_pos, new_pos)
	var p := c.politics
	var log_entry := {"date": state.date.format_long(), "law": what, "from": 0, "to": 0,
		"yes": t["yes"], "no": t["no"], "passed": t["passed"], "how": "reform"}
	var votes_log: Array = p["votes"]
	votes_log.append(log_entry)
	if votes_log.size() > 30:
		votes_log.pop_front()
	if t["passed"]:
		var opp_yes := 0
		for pid in t["by_party"]:
			if t["by_party"][pid] and not (pid in p["government"]):
				opp_yes += int(p["parties"][pid]["seats"])
		state.add_event(c.id, "Parlament stimmt zu: %s (%d zu %d Stimmen%s)." % [what, t["yes"], t["no"],
			", mit Stimmen aus der Opposition" if opp_yes > 0 else ""], 0)
		return true
	p["capital"] = maxf(0.0, float(p["capital"]) - 4.0)
	state.add_event(c.id, "Keine Mehrheit im Parlament: %s scheitert (%d zu %d Stimmen)." % [what, t["yes"], t["no"]],
		1 if state.is_player(c.id) else 0)
	return gt_decree


## Hinweis für die Oberfläche: Braucht die Reform eine Mehrheit, und bekommt sie sie voraussichtlich?
static func forecast_text(c: CountryState, axis: String, old_pos: float, new_pos: float) -> String:
	var t := tally_axis(c, axis, old_pos, new_pos)
	var p := c.politics
	var opp := []
	var rebels := []
	for pid in t["by_party"]:
		if t["by_party"][pid] and not (pid in p["government"]):
			opp.append(String(p["parties"][pid]["name"]))
		elif not t["by_party"][pid] and pid in p["government"]:
			rebels.append(String(p["parties"][pid]["name"]))
	var txt := "Große Reform: braucht eine Mehrheit im Parlament. Voraussichtlich %s (%d zu %d)" % [
		"angenommen" if t["passed"] else "abgelehnt", t["yes"], t["no"]]
	if not opp.is_empty():
		txt += ", mit Stimmen von " + ", ".join(opp)
	if not rebels.is_empty():
		txt += "; dagegen aus der Koalition: " + ", ".join(rebels)
	return txt + "."


static func tax_forecast(defs: Definitions, c: CountryState, tax_id: String, rate: float) -> String:
	if not is_major_tax(defs, c, tax_id, rate) or not Coalition.TAX_AXIS.has(tax_id):
		return ""
	return forecast_text(c, Coalition.TAX_AXIS[tax_id][0], Coalition.tax_position(c, tax_id, float(c.taxes[tax_id])), Coalition.tax_position(c, tax_id, rate))


static func budget_forecast(c: CountryState, item: String, pct: float) -> String:
	if not is_major_budget(c, item, pct) or not Coalition.BUDGET_AXIS.has(item):
		return ""
	return forecast_text(c, Coalition.BUDGET_AXIS[item][0], Coalition.budget_position(c, item, float(c.budget[item])), Coalition.budget_position(c, item, pct))
