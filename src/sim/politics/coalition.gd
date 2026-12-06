class_name Coalition
extends RefCounted
## Koalitionsregeln: welche Parteien zusammen regieren können, welches Profil eine Regierung hat
## und wann Koalitionspartner Steuer- oder Haushaltsänderungen blockieren.
##
## Jede Steuer und jeder Haushaltsposten hat eine Position auf einer der beiden Achsen
## (econ: -1 links bis +1 marktliberal, social: -1 progressiv bis +1 konservativ). Der Startwert
## liegt bei 0. Eine Partei blockiert eine Änderung, wenn sie die Politik von ihrer eigenen
## Position wegbewegt und dabei über ihre Toleranz hinausgeht. Die Toleranz wächst mit der
## Zustimmung zur Regierung (beliebte Regierungen halten ihre Fraktionen besser zusammen).

const MAX_PAIR_DISTANCE := 1.25     ## größter erlaubter ideologischer Abstand zweier Partner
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


## Fehlertext oder "" wenn diese Parteien zusammen regieren können.
static func check_members(c: CountryState, members: Array) -> String:
	var p := c.politics
	if members.is_empty():
		return "Mindestens eine Partei muss die Regierung bilden"
	var parties: Dictionary = p["parties"]
	for pid in members:
		if not parties.has(pid):
			return "Unbekannte Partei"
		if pid in p["isolated"]:
			return "%s gilt als nicht koalitionsfähig: alle anderen Parteien lehnen eine Zusammenarbeit ab." % parties[pid]["name"]
		if bool(parties[pid]["fragmented"]):
			return "%s ist keine einheitliche Partei und kann nicht mitregieren." % parties[pid]["name"]
		if int(parties[pid]["seats"]) == 0:
			return "%s hat keine Sitze im Parlament." % parties[pid]["name"]
	for i in members.size():
		for j in range(i + 1, members.size()):
			var d := _distance(parties[members[i]], parties[members[j]])
			if d > MAX_PAIR_DISTANCE:
				return "%s und %s liegen politisch zu weit auseinander." % [parties[members[i]]["name"], parties[members[j]]["name"]]
	return ""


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


## Prüft eine Bewegung auf einer Achse von old_pos nach new_pos. Gibt den Namen der
## blockierenden Partei zurück oder "".
static func _veto(c: CountryState, axis: String, old_pos: float, new_pos: float) -> String:
	if c.politics.is_empty() or absf(new_pos - old_pos) < 0.001:
		return ""
	var p := c.politics
	var tol := tolerance(c)
	var members: Array = (p["government"] as Array) + (p.get("support", []) as Array)
	for pid in members:
		var x := float(p["parties"][pid][axis])
		var away := absf(new_pos - x) > absf(old_pos - x)
		if not away:
			continue
		# Die Partei des Regierungschefs folgt dem Spieler weiter als die Partner
		var t := tol + (0.35 if pid == p["head"] else 0.0)
		if pid in p.get("support", []):
			t -= 0.1
		if absf(new_pos - x) > t:
			return String(p["parties"][pid]["name"])
	return ""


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


## "" = Koalition trägt die Steueränderung mit, sonst Begründung
static func check_tax(c: CountryState, tax_id: String, rate: float) -> String:
	if not TAX_AXIS.has(tax_id):
		return ""
	var party := _veto(c, TAX_AXIS[tax_id][0], tax_position(c, tax_id, float(c.taxes[tax_id])), tax_position(c, tax_id, rate))
	if party == "":
		return ""
	var up := rate > float(c.taxes[tax_id])
	return "%s blockiert: %s widerspricht ihrem Programm." % [party, "diese Steuererhöhung" if up else "diese Steuersenkung"]


static func check_budget(c: CountryState, item: String, pct: float) -> String:
	if not BUDGET_AXIS.has(item):
		return ""
	var party := _veto(c, BUDGET_AXIS[item][0], budget_position(c, item, float(c.budget[item])), budget_position(c, item, pct))
	if party == "":
		return ""
	var up := pct > float(c.budget[item])
	return "%s blockiert: %s widerspricht ihrem Programm." % [party, "diese Erhöhung" if up else "diese Kürzung"]


## Sozialgesetz (Rentenalter, Regelsatz usw.): "" = Koalition trägt mit, sonst Begründung
static func check_social(c: CountryState, social: SocialSystem, key: String, value: float) -> String:
	var old := float(c.social["law"][key])
	var party := _veto(c, "econ", social.econ_position(c, key, old), social.econ_position(c, key, value))
	if party == "":
		return ""
	var tighter := social.econ_position(c, key, value) > social.econ_position(c, key, old)
	return "%s blockiert: %s widerspricht ihrem Programm." % [party, "dieser Sozialabbau" if tighter else "dieser Ausbau des Sozialstaats"]
