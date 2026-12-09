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

## Reformpaket, das der Spieler gerade zusammenstellt (aus Ministerien-, Haushalts- und Sozialfenster)
static var draft: Array = []
## Name des Pakets, wenn es aus einem Vorschlag stammt (sonst aus den Ressorts gebildet)
static var draft_title: String = ""


## Fügt eine Änderung dem Paket hinzu oder ersetzt eine frühere zur selben Regelung
static func add_to_draft(item: Dictionary) -> void:
	for i in range(draft.size() - 1, -1, -1):
		if item_key(draft[i]) == item_key(item):
			draft.remove_at(i)
	draft.append(item)


## Baut die Änderungen eines vorgefertigten Pakets (data/politics/packages.json) aus der heutigen Lage.
## Was gerade nicht geht (Grenze erreicht, kürzlich geändert), fällt weg und steht in "skipped".
func template_items(c: CountryState, pkg: Dictionary, state: GameState) -> Dictionary:
	var items := []
	var skipped := []
	for t in pkg["items"]:
		var it := {}
		if t.has("tax"):
			var tid := String(t["tax"])
			var r := FiscalRules.tax_range(defs, c, tid)
			var v := clampf(float(c.taxes.get(tid, 0.0)) + float(t["delta"]), r.x, r.y)
			it = {"type": "tax", "tax": tid, "value": snappedf(v, 0.0001)}
		elif t.has("social"):
			var key := String(t["social"])
			if c.social.is_empty() or not defs.social_lever_index.has(key):
				continue
			var r2 := SocialSystem.new(defs).lever_range(c, key)
			var v2 := clampf(float(c.social["law"][key]) + float(t["delta"]), r2.x, r2.y)
			it = {"type": "social", "key": key, "value": v2}
		else:
			var lid := String(t["law"])
			if not defs.law_index.has(lid):
				continue
			it = {"law": lid, "level": int(c.politics["laws"][lid]) + int(t["dir"])}
		var err := _validate_item(c, it, state)
		if err == "":
			items.append(it)
		else:
			skipped.append(err)
	return {"items": items, "skipped": skipped}


func _init(p_defs: Definitions) -> void:
	defs = p_defs


# ---------------------------------------------------------------------------
# Änderungen (items)
# ---------------------------------------------------------------------------

## Art einer Änderung: "law" (Gesetzesstufe), "tax" (Steuersatz), "social" (Sozialleistung)
static func item_type(item: Dictionary) -> String:
	return String(item.get("type", "law"))


## Schlüssel, unter dem eine Änderung nur einmal im Parlament liegen darf
static func item_key(item: Dictionary) -> String:
	match item_type(item):
		"tax":
			return "tax:" + String(item["tax"])
		"social":
			return "social:" + String(item["key"])
	return "law:" + String(item["law"])


## Kurzer Text für eine Änderung, z. B. "Mindestlohn: 50 % -> 55 % vom Medianlohn"
func item_text(c: CountryState, item: Dictionary) -> String:
	match item_type(item):
		"tax":
			var t: Dictionary = defs.tax_index[item["tax"]]
			var dec := int(t.get("decimals", 1))
			return "%s: %s %% → %s %%" % [t["name"], Fmt.number(float(c.taxes[item["tax"]]) * 100.0, dec), Fmt.number(float(item["value"]) * 100.0, dec)]
		"social":
			var soc := SocialSystem.new(defs)
			return "%s: %s → %s" % [defs.social_lever_index[item["key"]]["name"], soc.format_value(item["key"], float(c.social["law"][item["key"]])),
				soc.format_value(item["key"], float(item["value"]))]
	var law: Dictionary = defs.law_index[item["law"]]
	var cur := int(c.politics["laws"][item["law"]])
	return "%s: %s → %s" % [law["name"], law["levels"][cur]["name"], law["levels"][int(item["level"])]["name"]]


## Name, heutiger und neuer Wert (für die Tabelle in der Vorlage)
func item_columns(c: CountryState, item: Dictionary) -> Array:
	var txt := item_text(c, item)
	var name := txt.get_slice(": ", 0)
	var rest := txt.substr(name.length() + 2)
	return [name, rest.get_slice(" → ", 0), rest.get_slice(" → ", 1)]


## Wirkung aller Änderungen gegenüber heute (gleiche Schlüssel wie in laws.json)
func effect_delta(c: CountryState, items: Array) -> Dictionary:
	var out := {"groups": {}, "issues": {}, "sector": {}}
	for item in items:
		if item_type(item) != "law":
			_merge(out, _fiscal_delta(c, item))
			continue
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


static func _merge(out: Dictionary, d: Dictionary) -> void:
	for k in d:
		if d[k] is Dictionary:
			for kk in d[k]:
				out[k][kk] = float(out[k].get(kk, 0.0)) + float(d[k][kk])
		else:
			out[k] = float(out.get(k, 0.0)) + float(d[k])


## Wirkung einer Steuer- oder Sozialänderung im gleichen Format wie Gesetze. Steuern: über die
## Themenbewertung der Gruppen (gleiche Formeln wie PopulationSystem._issue_scores) und grobe
## Einnahmen; Sozialleistungen: aus SocialSystem.effects mit dem neuen Wert.
func _fiscal_delta(c: CountryState, item: Dictionary) -> Dictionary:
	var out := {"groups": {}, "issues": {}, "sector": {}}
	if item_type(item) == "tax":
		var id := String(item["tax"])
		var d := float(item["value"]) - float(c.taxes[id])
		var w := {"income": ["income_tax", -5.0], "social": ["income_tax", -4.0], "corporate": ["corporate_tax", -4.0],
			"capital_gains": ["corporate_tax", -1.5], "trade": ["corporate_tax", -3.0], "wealth": ["corporate_tax", -40.0],
			"inheritance": ["corporate_tax", -2.0], "vat": ["vat", -6.0], "energy": ["vat", -2.0], "excise": ["vat", -0.8],
			"property": ["vat", -30.0]}
		if w.has(id):
			var issue: String = w[id][0]
			var ds := float(w[id][1]) * d
			out["issues"][issue] = ds
			for g in defs.groups:
				var iw := float(g["issues"].get(issue, 0.0))
				if iw != 0.0:
					out["groups"][g["id"]] = iw * ds * 50.0
		# Einnahmen grob: Satzänderung mal Bemessungsgrundlage (Anteil am BIP, geschätzt)
		var base_share := {"income": 0.45, "social": 0.45, "corporate": 0.1, "capital_gains": 0.03, "trade": 0.08,
			"wealth": 3.0, "inheritance": 0.02, "vat": 0.45, "energy": 0.05, "excise": 0.05, "property": 3.0}
		out["revenue"] = d * float(base_share.get(id, 0.1)) * 100.0
		match id:
			"social":
				out["labor_cost"] = d * 100.0 * 0.5
			"vat", "excise", "energy":
				out["price_level"] = d * 100.0 * 0.6
			"corporate", "trade", "capital_gains", "wealth":
				out["invest"] = -d * 100.0 * (0.8 if id != "wealth" else 8.0)
		if id == "energy":
			out["issues"]["environment"] = d * 2.0
		return out
	# Sozialleistung: Wirkung mit neuem Wert minus heutige Wirkung
	var soc := SocialSystem.new(defs)
	var key := String(item["key"])
	var law: Dictionary = c.social["law"]
	var old := float(law[key])
	var age_eff := float(c.social["age_eff"])
	var before := soc.effects(c)
	law[key] = float(item["value"])
	if key == "retirement_age":
		c.social["age_eff"] = float(item["value"])
	var after := soc.effects(c)
	law[key] = old
	c.social["age_eff"] = age_eff
	for k in ["labor", "nat_unemp", "pop_growth"]:
		out[k] = float(after.get(k, 0.0)) - float(before.get(k, 0.0))
	for sub in ["groups", "issues"]:
		var a: Dictionary = after.get(sub, {})
		var b: Dictionary = before.get(sub, {})
		for kk in a:
			out[sub][kk] = float(a[kk]) - float(b.get(kk, 0.0))
		for kk in b:
			if not a.has(kk):
				out[sub][kk] = -float(b[kk])
	out["spend"] = soc.cost_delta(c, key, float(item["value"])) / maxf(1.0, c.gdp) * 100.0
	if key in ["pension_level", "retirement_age"]:
		out["issues"]["pensions"] = float(out["groups"].get("pensioners", 0.0)) / 50.0
	else:
		out["issues"]["social"] = float(out["groups"].get("low_income", 0.0)) / 50.0
	return out


## Achse und Positionen (alt, neu) einer Änderung für die Abstimmung
func _positions(c: CountryState, item: Dictionary) -> Array:
	match item_type(item):
		"tax":
			var id := String(item["tax"])
			if not Coalition.TAX_AXIS.has(id):
				return ["econ", 0.0, 0.0]
			return [Coalition.TAX_AXIS[id][0], Coalition.tax_position(c, id, float(c.taxes[id])), Coalition.tax_position(c, id, float(item["value"]))]
		"social":
			var soc := SocialSystem.new(defs)
			var key := String(item["key"])
			return ["econ", soc.econ_position(c, key, float(c.social["law"][key])), soc.econ_position(c, key, float(item["value"]))]
	var law: Dictionary = defs.law_index[item["law"]]
	return [law["axis"], float(law["levels"][int(c.politics["laws"][item["law"]])]["pos"]), float(law["levels"][int(item["level"])]["pos"])]


## Nutzen je Partei: wie viel näher bringt die Vorlage die Partei an ihr Programm (Summe über die Achsen)
func _party_gain(c: CountryState, items: Array, pid: String) -> float:
	var pa: Dictionary = c.politics["parties"][pid]
	var u := 0.0
	for item in items:
		var pos := _positions(c, item)
		var x := float(pa[pos[0]])
		u += absf(float(pos[1]) - x) - absf(float(pos[2]) - x)
	return u


func _move(c: CountryState, items: Array) -> float:
	var m := 0.0
	for item in items:
		var pos := _positions(c, item)
		m += absf(float(pos[2]) - float(pos[1]))
	return m


func cost(c: CountryState, items: Array) -> float:
	var ps := PoliticsSystem.new(defs)
	var s := 0.0
	for item in items:
		match item_type(item):
			"tax":
				s += FiscalRules.tax_cost(c, item["tax"], float(item["value"]), defs)
			"social":
				s += FiscalRules.social_cost(c, item["key"], SocialSystem.new(defs).cost_delta(c, item["key"], float(item["value"])), float(item["value"]))
			_:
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
	var open_keys := {}
	for b in c.politics.get("bills", []):
		if b["status"] == "reading":
			for it in b["items"]:
				open_keys[item_key(it)] = true
	for item in items:
		var key := item_key(item)
		if seen.has(key):
			return "Jede Regelung kann nur einmal in einer Vorlage stehen"
		seen[key] = true
		if open_keys.has(key):
			return "%s liegt schon im Parlament" % item_text(c, item).get_slice(":", 0)
		var err := _validate_item(c, item, state)
		if err != "":
			return err
	return ""


func _validate_item(c: CountryState, item: Dictionary, state: GameState) -> String:
	match item_type(item):
		"tax":
			if not defs.tax_index.has(String(item.get("tax", ""))):
				return "Unbekannte Steuer"
			if absf(float(item["value"]) - float(c.taxes[item["tax"]])) < 0.00001:
				return "%s ist bereits so eingestellt" % defs.tax_name(item["tax"])
			return _strip_capital(SetTaxCommand.new(c.id, item["tax"], float(item["value"])).validate(state, defs))
		"social":
			if not defs.social_lever_index.has(String(item.get("key", ""))):
				return "Unbekanntes Sozialgesetz"
			return _strip_capital(SetSocialCommand.new(c.id, item["key"], float(item["value"])).validate(state, defs))
	var id := String(item.get("law", ""))
	if not defs.law_index.has(id):
		return "Unbekanntes Gesetz"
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
	return ""


## Kapital prüft die Vorlage selbst (für alle Änderungen zusammen)
static func _strip_capital(err: String) -> String:
	return "" if err.begins_with("Zu wenig politisches Kapital") else err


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
			if item_type(item) == "law" and absi(int(item["level"]) - int(p["laws"][item["law"]])) != 1:
				stale = true
		if stale:
			bill["status"] = "withdrawn"
			continue
		var t := tally(c, bill["items"], bill["concessions"])
		var reac := reactions(effect_delta(c, bill["items"]))
		var news_lines := []
		if state.is_player(c.id):
			for item in bill["items"]:
				news_lines.append(item_text(c, item))
		bill["yes"] = t["yes"]
		bill["no"] = t["no"]
		if t["passed"]:
			bill["status"] = "passed"
			p["capital"] = maxf(0.0, float(p["capital"]) - float(bill["cost"]) * 2.0 / 3.0)
			for item in bill["items"]:
				match item_type(item):
					"tax":
						SetTaxCommand.apply_rate(state, defs, c, item["tax"], float(item["value"]))
					"social":
						SetSocialCommand.apply_value(state, defs, c, item["key"], float(item["value"]))
					_:
						var from := int(p["laws"][item["law"]])
						ps.apply_law(state, c, item["law"], int(item["level"]))
						ps.record_vote(state, c, item["law"], from, int(item["level"]), t, "vote")
			if state.is_player(c.id):
				state.add_event(c.id, "Parlament beschließt „%s“ (%d zu %d Stimmen)." % [bill["title"], t["yes"], t["no"]], 1)
				News.bill_decided(state, c, bill, true, news_lines, reac)
			_protests(state, c, reac, rng)
		else:
			bill["status"] = "failed"
			for item in bill["items"]:
				if item_type(item) == "law":
					ps.record_vote(state, c, item["law"], int(p["laws"][item["law"]]), int(item["level"]), t, "vote")
			if state.is_player(c.id):
				state.add_event(c.id, "„%s“ ist im Parlament gescheitert (%d Ja, %d Nein)." % [bill["title"], t["yes"], t["no"]], 2)
				News.bill_decided(state, c, bill, false, news_lines, reac)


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
			c.mods["strike"] = maxf(float(c.mods.get("strike", 0.0)), clampf(0.0006 * heat, 0.0, 0.002))
			if state.is_player(c.id):
				state.add_event(c.id, "%s rufen zum Streik auf. Die Wirtschaftsleistung sinkt in diesem Monat um %.1f %%." % [
					r["name"], float(c.mods["strike"]) * 100.0], 2)
		elif state.is_player(c.id):
			state.add_event(c.id, "Proteste: %s gehen gegen den Beschluss auf die Straße." % r["name"], 1)
