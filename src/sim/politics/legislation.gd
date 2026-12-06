class_name Legislation
extends RefCounted
## Gesetzgebung: Gesetzesvorlagen und Reformpakete gehen durchs Parlament.
##
## Eine Vorlage (bill) bündelt eine oder mehrere Änderungen (items). Heute gibt es den Typ "law"
## (eine Stufe eines Gesetzes aus laws.json); weitere Typen (Steuern, Sozialleistungen) lassen sich
## über item_* ergänzen, ohne das Verfahren zu ändern.
##
## Ablauf: Einbringen (ein Drittel des Kapitals) -> Beratung bis zur Abstimmung im Folgemonat
## (Pakete brauchen zwei Monate) -> Abstimmung. In der Beratung kann die Regierung Parteien
## Zugeständnisse machen oder die Vorlage zurückziehen. Bei Annahme werden die übrigen zwei Drittel
## fällig und alle Änderungen treten in Kraft; die Wirkung läuft dann über die normale Simulation
## (PoliticsSystem.target_mods), es gibt keine zweite Rechnung.
##
## Verbände (data/politics/interest_groups.json) reagieren auf jede Vorlage. Ihre Reaktion beeinflusst
## Parteien, die ihnen nahestehen, und führt nach dem Beschluss zu Protesten oder Streiks.

const CONCESSION_BONUS := 0.35     ## so viel näher fühlt sich eine Partei nach einem Zugeständnis
const LOBBY_WEIGHT := 0.08         ## Einfluss der Verbände auf nahestehende Parteien
const PACKAGE_DISCOUNT := 0.85     ## Pakete mit mehreren Änderungen kosten weniger Kapital je Änderung
const MAX_OPEN_BILLS := 6

var defs: Definitions


func _init(p_defs: Definitions) -> void:
	defs = p_defs


# ---------------------------------------------------------------------------
# Änderungen (items)
# ---------------------------------------------------------------------------

## Kurzer Text für eine Änderung, z. B. "Mindestlohn: 50 % -> 55 % vom Medianlohn"
func item_text(c: CountryState, item: Dictionary) -> String:
	var law: Dictionary = defs.law_index[item["law"]]
	var cur := int(c.politics["laws"][item["law"]])
	return "%s: %s → %s" % [law["name"], law["levels"][cur]["name"], law["levels"][int(item["level"])]["name"]]


## Wirkung aller Änderungen gegenüber heute (gleiche Schlüssel wie in laws.json)
func effect_delta(c: CountryState, items: Array) -> Dictionary:
	var out := {"groups": {}, "issues": {}, "sector": {}}
	for item in items:
		var law: Dictionary = defs.law_index[item["law"]]
		var ec: Dictionary = law["levels"][int(item["level"])]["effects"]
		var es: Dictionary = law["levels"][int(c.politics["laws"][item["law"]])]["effects"]
		var keys := {}
		for k in ec:
			keys[k] = true
		for k in es:
			keys[k] = true
		for k in keys:
			if k in ["groups", "issues", "sector"]:
				var a: Dictionary = ec.get(k, {})
				var b: Dictionary = es.get(k, {})
				var sub := {}
				for kk in a:
					sub[kk] = true
				for kk in b:
					sub[kk] = true
				for kk in sub:
					out[k][kk] = float(out[k].get(kk, 0.0)) + float(a.get(kk, 0.0)) - float(b.get(kk, 0.0))
			else:
				out[k] = float(out.get(k, 0.0)) + float(ec.get(k, 0.0)) - float(es.get(k, 0.0))
	return out


## Nutzen je Partei: wie viel näher bringt die Vorlage die Partei an ihr Programm (Summe über die Achsen)
func _party_gain(c: CountryState, items: Array, pid: String) -> float:
	var pa: Dictionary = c.politics["parties"][pid]
	var u := 0.0
	for item in items:
		var law: Dictionary = defs.law_index[item["law"]]
		var x := float(pa[law["axis"]])
		var old_pos := float(law["levels"][int(c.politics["laws"][item["law"]])]["pos"])
		var new_pos := float(law["levels"][int(item["level"])]["pos"])
		u += absf(old_pos - x) - absf(new_pos - x)
	return u


func _move(c: CountryState, items: Array) -> float:
	var m := 0.0
	for item in items:
		var law: Dictionary = defs.law_index[item["law"]]
		m += absf(float(law["levels"][int(item["level"])]["pos"]) - float(law["levels"][int(c.politics["laws"][item["law"]])]["pos"]))
	return m


func cost(c: CountryState, items: Array) -> float:
	var ps := PoliticsSystem.new(defs)
	var s := 0.0
	for item in items:
		s += ps.law_cost(c, item["law"])
	return s * (PACKAGE_DISCOUNT if items.size() > 1 else 1.0)


# ---------------------------------------------------------------------------
# Verbände
# ---------------------------------------------------------------------------

## Reaktion aller Verbände: Array von {id, name, score (-1..1)}, sortiert nach Stärke
func reactions(delta: Dictionary) -> Array:
	var out := []
	for ig in defs.interest_groups:
		var s := 0.0
		var gw: Dictionary = ig.get("groups", {})
		for gid in gw:
			s += float(gw[gid]) * float(delta["groups"].get(gid, 0.0))
		var kw: Dictionary = ig.get("keys", {})
		for k in kw:
			s += float(kw[k]) * float(delta.get(k, 0.0))
		var iw: Dictionary = ig.get("issues", {})
		for k in iw:
			s += float(iw[k]) * float(delta["issues"].get(k, 0.0))
		var sw: Dictionary = ig.get("sector", {})
		for k in sw:
			s += float(sw[k]) * float(delta["sector"].get(k, 0.0))
		if ig.has("sector_weight"):
			for k in delta["sector"]:
				s += float(ig["sector_weight"]) * float(delta["sector"][k])
		var r := tanh(s / 8.0)
		if absf(r) >= 0.05:
			out.append({"id": ig["id"], "name": ig["name"], "score": r, "militancy": float(ig.get("militancy", 1.0)),
				"strike": bool(ig.get("strike", false)), "pos": ig["pos"]})
	out.sort_custom(func(a, b): return absf(a["score"]) > absf(b["score"]))
	return out


## Wie stark eine Partei auf einen Verband hört (0..1), nach politischer Nähe
static func affinity(pa: Dictionary, ig_pos: Array) -> float:
	var d := Vector2(float(pa["econ"]) - float(ig_pos[0]), float(pa["social"]) - float(ig_pos[1])).length()
	return clampf(1.0 - d / 1.2, 0.0, 1.0)


# ---------------------------------------------------------------------------
# Abstimmung
# ---------------------------------------------------------------------------

## Erwartetes Ergebnis wie Parliament.tally_axis, aber für mehrere Änderungen, mit Zugeständnissen
## und Verbandsdruck. by_party: pid -> bool, margin: pid -> Abstand zur Zustimmung (positiv = ja).
func tally(c: CountryState, items: Array, concessions: Dictionary = {}) -> Dictionary:
	var p := c.politics
	var loyalty := clampf((c.approval - 25.0) / 40.0, 0.0, 1.0)
	var mood: Dictionary = p.get("mood", {})
	var move := _move(c, items)
	var reac := reactions(effect_delta(c, items))
	var yes := 0
	var no := 0
	var by_party := {}
	var margin := {}
	for pid in p["parties"]:
		var pa: Dictionary = p["parties"][pid]
		var seats := int(pa["seats"])
		if seats == 0:
			continue
		var u := _party_gain(c, items, pid)
		if concessions.has(pid):
			u += CONCESSION_BONUS
		for r in reac:
			u += LOBBY_WEIGHT * float(r["score"]) * affinity(pa, r["pos"])
		var need: float
		if pid == p["head"]:
			need = -INF
		elif pid in p["government"]:
			var m := clampf((float(mood.get(pid, 65.0)) - 30.0) / 50.0, 0.0, 1.0)
			need = -(0.15 + 0.3 * loyalty + 0.3 * m)
		elif pid in p.get("support", []):
			need = -0.15
		else:
			need = 0.5 * move + 0.02
		var vote := u > need
		by_party[pid] = vote
		margin[pid] = u - need if need != -INF else 1.0
		if vote:
			yes += seats
		else:
			no += seats
	return {"yes": yes, "no": no, "passed": yes * 2 > int(p["seats_total"]), "by_party": by_party, "margin": margin}


## Kapital für ein Zugeständnis an eine Partei: größere Fraktionen und weitere Wege kosten mehr
func concession_cost(c: CountryState, bill: Dictionary, pid: String) -> float:
	var t := tally(c, bill["items"], bill.get("concessions", {}))
	var gap := maxf(0.0, -float(t["margin"].get(pid, 0.0)))
	var share := float(c.politics["parties"][pid]["seats"]) / maxf(1.0, float(c.politics["seats_total"]))
	return 3.0 + 30.0 * share + 12.0 * gap


# ---------------------------------------------------------------------------
# Verfahren
# ---------------------------------------------------------------------------

func validate_items(c: CountryState, items: Array, state: GameState) -> String:
	if items.is_empty():
		return "Die Vorlage enthält keine Änderung"
	var seen := {}
	for item in items:
		var id := String(item.get("law", ""))
		if not defs.law_index.has(id):
			return "Unbekanntes Gesetz"
		if seen.has(id):
			return "Ein Gesetz kann nur einmal in einer Vorlage stehen"
		seen[id] = true
		var law: Dictionary = defs.law_index[id]
		var cur := int(c.politics["laws"][id])
		var lvl := int(item.get("level", -1))
		if lvl < 0 or lvl >= (law["levels"] as Array).size() or lvl == cur:
			return "%s: ungültige Stufe" % law["name"]
		if absi(lvl - cur) != 1:
			return "%s: nur eine Stufe auf einmal" % law["name"]
		var since := state.date.month_index() - int(c.politics["law_changed"].get(id, -999))
		if since < PoliticsSystem.LAW_COOLDOWN_MONTHS:
			return "%s wurde gerade erst geändert" % law["name"]
		for b in c.politics.get("bills", []):
			if b["status"] == "reading":
				for it in b["items"]:
					if it["law"] == id:
						return "%s liegt schon im Parlament" % law["name"]
	return ""


func introduce(state: GameState, c: CountryState, items: Array, title: String) -> Dictionary:
	var p := c.politics
	if not p.has("bills"):
		p["bills"] = []
	var full := cost(c, items)
	p["capital"] = maxf(0.0, float(p["capital"]) - full / 3.0)
	var nid := int(p.get("bill_seq", 0)) + 1
	p["bill_seq"] = nid
	var bill := {"id": nid, "title": title, "items": items.duplicate(true), "status": "reading",
		"introduced": state.date.month_index(), "vote_month": state.date.month_index() + (2 if items.size() > 2 else 1),
		"cost": full, "concessions": {}, "date": state.date.format_long()}
	(p["bills"] as Array).append(bill)
	if (p["bills"] as Array).size() > 30:
		(p["bills"] as Array).pop_front()
	if state.is_player(c.id):
		var reac := reactions(effect_delta(c, items))
		var pro := []
		var con := []
		for r in reac.slice(0, 6):
			if float(r["score"]) > 0.25:
				pro.append(r["name"])
			elif float(r["score"]) < -0.25:
				con.append(r["name"])
		var txt := "Vorlage eingebracht: %s." % title
		if not pro.is_empty():
			txt += " Zustimmung von %s." % ", ".join(pro.slice(0, 2))
		if not con.is_empty():
			txt += " Scharfe Kritik von %s." % ", ".join(con.slice(0, 2))
		state.add_event(c.id, txt, 0)
	return bill


func find(c: CountryState, bill_id: int) -> Dictionary:
	for b in c.politics.get("bills", []):
		if int(b["id"]) == bill_id:
			return b
	return {}


func open_bills(c: CountryState) -> Array:
	var out := []
	for b in c.politics.get("bills", []):
		if b["status"] == "reading":
			out.append(b)
	return out


func withdraw(state: GameState, c: CountryState, bill: Dictionary) -> void:
	bill["status"] = "withdrawn"
	if state.is_player(c.id):
		state.add_event(c.id, "Vorlage zurückgezogen: %s. Das eingesetzte Kapital ist verloren." % bill["title"], 0)


func concede(state: GameState, c: CountryState, bill: Dictionary, pid: String) -> void:
	var k := concession_cost(c, bill, pid)
	c.politics["capital"] = maxf(0.0, float(c.politics["capital"]) - k)
	bill["concessions"][pid] = true
	# Ein Koalitionspartner, dem man entgegenkommt, ist zufriedener
	if pid in c.politics["government"]:
		var mood: Dictionary = c.politics.get("mood", {})
		mood[pid] = clampf(float(mood.get(pid, 65.0)) + 4.0, 0.0, 100.0)
	if state.is_player(c.id):
		state.add_event(c.id, "Zugeständnis an %s für „%s“." % [PoliticsSystem.party_name(c, pid), bill["title"]], 0)


## Monatlich: fällige Vorlagen abstimmen, Reaktionen der Verbände
func monthly(state: GameState, c: CountryState, ps: PoliticsSystem, rng: RandomNumberGenerator) -> void:
	var p := c.politics
	for bill in p.get("bills", []):
		if bill["status"] != "reading" or state.date.month_index() < int(bill["vote_month"]):
			continue
		# Hat sich ein Gesetz inzwischen anders verändert, ist die Vorlage hinfällig
		var stale := false
		for item in bill["items"]:
			if absi(int(item["level"]) - int(p["laws"][item["law"]])) != 1:
				stale = true
		if stale:
			bill["status"] = "withdrawn"
			continue
		var t := tally(c, bill["items"], bill["concessions"])
		var reac := reactions(effect_delta(c, bill["items"]))
		bill["yes"] = t["yes"]
		bill["no"] = t["no"]
		if t["passed"]:
			bill["status"] = "passed"
			p["capital"] = maxf(0.0, float(p["capital"]) - float(bill["cost"]) * 2.0 / 3.0)
			for item in bill["items"]:
				var from := int(p["laws"][item["law"]])
				ps.apply_law(state, c, item["law"], int(item["level"]))
				ps.record_vote(state, c, item["law"], from, int(item["level"]), t, "vote")
			if state.is_player(c.id):
				state.add_event(c.id, "Parlament beschließt „%s“ (%d zu %d Stimmen)." % [bill["title"], t["yes"], t["no"]], 1)
			_protests(state, c, reac, rng)
		else:
			bill["status"] = "failed"
			for item in bill["items"]:
				ps.record_vote(state, c, item["law"], int(p["laws"][item["law"]]), int(item["level"]), t, "vote")
			if state.is_player(c.id):
				state.add_event(c.id, "„%s“ ist im Parlament gescheitert (%d Ja, %d Nein)." % [bill["title"], t["yes"], t["no"]], 2)


## Nach dem Beschluss: stark ablehnende Verbände protestieren, Gewerkschaften können streiken
func _protests(state: GameState, c: CountryState, reac: Array, rng: RandomNumberGenerator) -> void:
	var p := c.politics
	for r in reac:
		var s := float(r["score"])
		if s > -0.45:
			continue
		var heat := -s * float(r["militancy"])
		p["unrest"] = float(p["unrest"]) + 3.0 * heat
		if bool(r["strike"]) and rng.randf() < 0.6 * heat:
			c.mods["strike"] = maxf(float(c.mods.get("strike", 0.0)), clampf(0.004 * heat, 0.0, 0.012))
			if state.is_player(c.id):
				state.add_event(c.id, "%s rufen zum Streik auf. Die Wirtschaftsleistung sinkt in diesem Monat um %.1f %%." % [
					r["name"], float(c.mods["strike"]) * 100.0], 2)
		elif state.is_player(c.id):
			state.add_event(c.id, "Proteste: %s gehen gegen den Beschluss auf die Straße." % r["name"], 1)
