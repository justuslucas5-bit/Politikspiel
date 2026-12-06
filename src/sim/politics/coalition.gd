class_name Coalition
extends RefCounted
## Koalitionsregeln: welche Parteien zusammen regieren können, welches Profil eine Regierung hat,
## wie Konflikte das Koalitionsklima belasten und wie stabil die Regierung ist.
##
## Jede Steuer und jeder Haushaltsposten hat eine Position auf einer der beiden Achsen
## (econ: -1 links bis +1 marktliberal, social: -1 progressiv bis +1 konservativ). Der Startwert
## liegt bei 0. Koalitionspartner blockieren nichts. Bewegt sich die Politik von ihrer Position weg,
## sinkt ihr Koalitionsklima (über ihre Toleranz hinaus deutlich). Die Toleranz wächst mit der
## Zustimmung zur Regierung. Erst anhaltend schlechtes Klima kann eine Koalition sprengen
## (PoliticsSystem._coalition_step), nie eine einzelne Entscheidung.

const MAX_PAIR_DISTANCE := 1.25     ## ab diesem Abstand zweier Partner gibt es einen Hinweis und schlechteres Klima
const BASE_TOLERANCE := 0.5

## Steuer -> [Achse, Faktor]: Position = (Startsatz - Satz) * Faktor
const TAX_AXIS := {
	"income": ["econ", 4.0], "social": ["econ", 4.0], "corporate": ["econ", 3.0],
	"capital_gains": ["econ", 2.0], "energy": ["social", 1.5],
	"trade": ["econ", 3.0], "wealth": ["econ", 40.0], "inheritance": ["econ", 2.0], "property": ["econ", 10.0],
}
## Haushaltsposten -> [Achse, Faktor]: Position = (Verhältnis zum Start - 1) * Faktor
const BUDGET_AXIS := {
	"social": ["econ", -2.0], "pensions": ["econ", -1.5], "health": ["econ", -1.5], "education": ["econ", -1.0],
	"administration": ["econ", -1.5], "defense": ["social", 1.2], "police": ["social", 1.5],
	"development_aid": ["social", -0.8], "transport": ["econ", -0.5], "care": ["econ", -1.2], "environment": ["social", -1.2], "economy_support": ["econ", -0.8],
}


static func _distance(a: Dictionary, b: Dictionary) -> float:
	return Vector2(float(a["econ"]) - float(b["econ"]), float(a["social"]) - float(b["social"])).length()


## Fehlertext oder "" wenn diese Parteien zusammen regieren können. Nur harte Gründe (keine Sitze,
## zersplitterte Liste). Ideologischer Abstand und isolierte Parteien sind erlaubt, kosten aber
## Koalitionsklima (siehe warnings und start_mood).
static func check_members(c: CountryState, members: Array) -> String:
	var p := c.politics
	if members.is_empty():
		return "Mindestens eine Partei muss die Regierung bilden"
	var parties: Dictionary = p["parties"]
	for pid in members:
		if not parties.has(pid):
			return "Unbekannte Partei"
		if bool(parties[pid]["fragmented"]):
			return "%s ist keine einheitliche Partei und kann nicht mitregieren." % parties[pid]["name"]
		if int(parties[pid]["seats"]) == 0:
			return "%s hat keine Sitze im Parlament." % parties[pid]["name"]
	return ""


## Hinweise zu einer geplanten Koalition (keine Sperre)
static func warnings(c: CountryState, members: Array) -> Array:
	var p := c.politics
	var parties: Dictionary = p["parties"]
	var out := []
	for pid in members:
		if pid in p["isolated"]:
			out.append("%s gilt als nicht koalitionsfähig: Zusammenarbeit kostet Ansehen bei den Wählern der Partner." % parties[pid]["name"])
	for i in members.size():
		for j in range(i + 1, members.size()):
			var d := _distance(parties[members[i]], parties[members[j]])
			if d > MAX_PAIR_DISTANCE:
				out.append("%s und %s liegen politisch weit auseinander: häufiger Streit, schlechtes Koalitionsklima." % [parties[members[i]]["name"], parties[members[j]]["name"]])
	return out


## Koalitionsklima zu Beginn (0 bis 100) je Partner: weiter Abstand und isolierte Partner kosten Klima
static func start_mood(c: CountryState, members: Array) -> Dictionary:
	var p := c.politics
	var parties: Dictionary = p["parties"]
	var out := {}
	for pid in members:
		var worst := 0.0
		for q in members:
			if q != pid:
				worst = maxf(worst, _distance(parties[pid], parties[q]))
		var m := 72.0 - 30.0 * maxf(0.0, worst - 0.6)
		if pid in p["isolated"] or members.any(func(q): return q != pid and q in p["isolated"]):
			m -= 12.0
		out[pid] = clampf(m, 20.0, 85.0)
	return out


static func seats(c: CountryState, members: Array) -> int:
	var s := 0
	for pid in members:
		s += int(c.politics["parties"][pid]["seats"])
	return s


## Sitzgewichtete Position der Regierung
static func profile(c: CountryState, members: Array = []) -> Vector2:
	var p := c.politics
	if members.is_empty():
		members = p["government"]
	var w := 0.0
	var pos := Vector2.ZERO
	for pid in members:
		var pa: Dictionary = p["parties"][pid]
		var s := float(maxi(1, int(pa["seats"])))
		pos += Vector2(float(pa["econ"]), float(pa["social"])) * s
		w += s
	return pos / w if w > 0.0 else Vector2.ZERO


static func profile_text(v: Vector2) -> String:
	var e := "linke" if v.x < -0.3 else ("wirtschaftsliberale" if v.x > 0.3 else "")
	var s := "progressive" if v.y < -0.3 else ("konservative" if v.y > 0.3 else "")
	if e == "" and s == "":
		return "Regierung der Mitte"
	if e != "" and s != "":
		return "%s, %s Regierung" % [e.capitalize(), s]
	return "%s Regierung" % (e + s).capitalize()


## Rote Linien der Koalitionspartner als lesbare Sätze (für die Regierungsbildung)
static func red_lines(c: CountryState, members: Array = []) -> Array:
	var p := c.politics
	if members.is_empty():
		members = p["government"]
	var out := []
	for pid in members:
		var pa: Dictionary = p["parties"][pid]
		var e := float(pa["econ"])
		var s := float(pa["social"])
		var lines := []
		if e > 0.35:
			lines.append("keine Steuererhöhungen, kaum mehr Sozialausgaben")
		elif e < -0.35:
			lines.append("keine Kürzungen bei Sozialem und Renten, keine Steuersenkungen für Unternehmen")
		if s > 0.45:
			lines.append("keine Kürzungen bei Polizei und Verteidigung")
		elif s < -0.45:
			lines.append("mehr Klimaschutz, keine Aufrüstung ohne Ausgleich")
		if not lines.is_empty():
			out.append("%s: %s" % [pa["name"], ", ".join(lines)])
	return out


static func tolerance(c: CountryState) -> float:
	var loyalty := clampf((c.approval - 25.0) / 40.0, 0.0, 1.0)
	return BASE_TOLERANCE + 0.2 * loyalty


## Koalitionskonflikte einer Bewegung auf einer Achse: Array von [Partei, Klimaverlust].
## Bewegt sich die Politik von einer Partei weg, sinkt deren Klima; über ihre Toleranz hinaus deutlich.
## Eine einzelne Entscheidung kostet höchstens MAX_HIT Punkte.
const MAX_HIT := 18.0
const MOOD_EXIT_HINT := 30.0   ## darunter wird das Klima in der Oberfläche rot

static func conflicts(c: CountryState, axis: String, old_pos: float, new_pos: float) -> Array:
	var out := []
	if c.politics.is_empty() or absf(new_pos - old_pos) < 0.001:
		return out
	var p := c.politics
	var tol := tolerance(c)
	var members: Array = (p["government"] as Array) + (p.get("support", []) as Array)
	for pid in members:
		var x := float(p["parties"][pid][axis])
		var harm := absf(new_pos - x) - absf(old_pos - x)
		if harm <= 0.0:
			continue
		var t := tol + (0.35 if pid == p["head"] else 0.0)
		var over := maxf(0.0, absf(new_pos - x) - t)
		var hit := minf(MAX_HIT, harm * 25.0 + over * 60.0)
		if pid == p["head"]:
			hit *= 0.5
		if hit >= 0.5:
			out.append([pid, hit])
	return out


static func tax_conflicts(c: CountryState, tax_id: String, rate: float) -> Array:
	if not TAX_AXIS.has(tax_id):
		return []
	return conflicts(c, TAX_AXIS[tax_id][0], tax_position(c, tax_id, float(c.taxes[tax_id])), tax_position(c, tax_id, rate))


static func budget_conflicts(c: CountryState, item: String, pct: float) -> Array:
	if not BUDGET_AXIS.has(item):
		return []
	return conflicts(c, BUDGET_AXIS[item][0], budget_position(c, item, float(c.budget[item])), budget_position(c, item, pct))


static func social_conflicts(c: CountryState, social: SocialSystem, key: String, value: float) -> Array:
	var old := float(c.social["law"][key])
	return conflicts(c, "econ", social.econ_position(c, key, old), social.econ_position(c, key, value))


## Lesbarer Hinweis für die Oberfläche: "Liberale verärgert (−9 Koalitionsklima)"
static func conflict_text(c: CountryState, list: Array) -> String:
	if list.is_empty():
		return ""
	var parts := []
	for e in list:
		var hit := float(e[1])
		var how := "verärgert" if hit >= 6.0 else "unzufrieden"
		parts.append("%s %s (−%d Koalitionsklima)" % [c.politics["parties"][e[0]]["name"], how, ceili(hit)])
	return "Koalitionsstreit: " + ", ".join(parts) + "."


## Konflikte anwenden: Klima der Partner sinkt, öffentlicher Streit kostet etwas Zustimmung
static func apply_conflicts(state: GameState, c: CountryState, list: Array, what: String) -> void:
	if list.is_empty():
		return
	var p := c.politics
	var mood: Dictionary = p.get("mood", {})
	var total := 0.0
	for e in list:
		var pid: String = e[0]
		mood[pid] = clampf(float(mood.get(pid, 65.0)) - float(e[1]), 0.0, 100.0)
		total += float(e[1])
		# Die Anhänger der verärgerten Partei sind enttäuscht von der Regierung
		p["parties"][pid]["scandal"] = float(p["parties"][pid].get("scandal", 0.0)) + 0.004 * float(e[1])
	p["mood"] = mood
	p["dispute"] = float(p.get("dispute", 0.0)) + total
	if state.is_player(c.id) and total >= 6.0:
		state.add_event(c.id, "Streit in der Koalition über %s. %s" % [what, conflict_text(c, list)], 1)


## Stabilität der Regierung (0 bis 100): Klima der Partner nach Sitzen, Mehrheit, Zustimmung
static func stability(c: CountryState) -> float:
	var p := c.politics
	if p.is_empty():
		return 50.0
	var mood: Dictionary = p.get("mood", {})
	var w := 0.0
	var m := 0.0
	for pid in (p["government"] as Array) + (p.get("support", []) as Array):
		var s := float(maxi(1, int(p["parties"][pid]["seats"])))
		m += float(mood.get(pid, 65.0)) * s
		w += s
	var avg := m / w if w > 0.0 else 65.0
	var seats := 0
	for pid in (p["government"] as Array) + (p.get("support", []) as Array):
		seats += int(p["parties"][pid]["seats"])
	var majority := seats * 2 > int(p["seats_total"])
	return clampf(0.6 * avg + (25.0 if majority else 5.0) + 0.3 * (c.approval - 35.0), 0.0, 100.0)


static func tax_position(c: CountryState, tax_id: String, rate: float) -> float:
	if not TAX_AXIS.has(tax_id):
		return 0.0
	var base := float(c.calib.get("base_taxes", {}).get(tax_id, rate))
	return (base - rate) * float(TAX_AXIS[tax_id][1])


static func budget_position(c: CountryState, item: String, pct: float) -> float:
	if not BUDGET_AXIS.has(item):
		return 0.0
	var base := float(c.calib.get("base_budget", {}).get(item, pct))
	if base <= 0.0:
		return 0.0
	return (pct / base - 1.0) * float(BUDGET_AXIS[item][1])
