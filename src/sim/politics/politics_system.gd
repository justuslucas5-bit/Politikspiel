class_name PoliticsSystem
extends RefCounted
## Politik: Parteien, Umfragen, Parlament, Regierung, Kabinett, politisches Kapital,
## Gesetze, Wahlen, Skandale, Proteste und Streiks. Läuft monatlich nach der Bevölkerung.
##
## Der Zustand liegt in CountryState.politics (ein Dictionary, damit er einfach gespeichert wird).
## Die Wirkungen von Gesetzen, Ministern und Unruhen landen in CountryState.mods.
## Wirtschaft und Bevölkerung lesen nur mods und kennen dieses System nicht.

const MINISTRIES := {
	"finance": "Finanzen", "economy": "Wirtschaft", "interior": "Inneres", "foreign": "Äußeres",
	"defense": "Verteidigung", "labor": "Arbeit und Soziales", "health": "Gesundheit und Pflege",
	"education": "Bildung und Forschung", "transport": "Verkehr und Wohnen", "environment": "Umwelt und Klima",
}
## Wie wichtig ein Ressort ist (für die gerechte Verteilung in der Koalition)
const MINISTRY_WEIGHT := {
	"finance": 2.0, "economy": 1.5, "interior": 1.5, "foreign": 1.5, "defense": 1.0, "labor": 1.2,
	"health": 1.0, "education": 1.0, "transport": 0.8, "environment": 0.8,
}
const MOOD_EXIT := 15.0          ## darunter droht ein Partner mit dem Ausstieg
const MOOD_EXIT_MONTHS := 6      ## so viele Monate in Folge, bevor er die Koalition verlässt
const LAW_COOLDOWN_MONTHS := 6
const CAPITAL_MAX := 100.0
const CAPITAL_START := 40.0
const MOD_PHASE_IN := 0.15          ## Anteil pro Monat, mit dem Gesetze ihre volle Wirkung erreichen
const SCALAR_MODS: PackedStringArray = [
	"nat_unemp", "tfp", "invest", "consume", "labor", "trade", "inflation", "spend", "revenue", "risk",
	"confidence", "okun", "pop_growth", "approval", "capital", "scandal", "unrest", "strike", "mil_readiness",
	"low_wage", "labor_cost", "rent", "wage_push", "tax_index", "pension_index",
]

var defs: Definitions
var rng := RandomNumberGenerator.new()
## Wird beim Regierungswechsel ausgelöst (für den Dialog beim Spieler).
signal government_changed(country_id: String, text: String)
## Nach einer Wahl im Spielerland: der Spieler darf die Koalition selbst bilden.
signal formation_open(country_id: String)


func _init(p_defs: Definitions) -> void:
	defs = p_defs


# ---------------------------------------------------------------------------
# Start
# ---------------------------------------------------------------------------

func initialize(state: GameState, seed_value: int = 20250101) -> void:
	state.world["rng_seed"] = seed_value
	rng.seed = seed_value
	state.world["rng_state"] = rng.state
	for id in state.country_ids:
		init_country(state, state.country(id))
	state.world["rng_state"] = rng.state


func init_country(state: GameState, c: CountryState) -> void:
	var src: Dictionary = defs.politics[c.id]
	var p := {}
	p["gov_type"] = src["government_type"]
	p["system"] = src["electoral_system"]
	p["method"] = String(src.get("seat_method", "dhondt"))
	p["turnout"] = float(src.get("turnout", 70.0))
	p["compulsory"] = int(src.get("laws", {}).get("compulsory_voting", 0)) == 1
	if src.has("seats_next"):
		p["seats_next"] = int(src["seats_next"])
	p["threshold"] = float(src["threshold"])
	p["seat_power"] = float(src["seat_power"])
	p["term"] = int(src["term_years"])
	p["next_election"] = src["next_election"].duplicate()
	p["isolated"] = src["isolated"].duplicate()
	p["support"] = src["support"].duplicate()
	var parties := {}
	var order := []
	var poll_sum := 0.0
	for sp in src["parties"]:
		poll_sum += maxf(0.3, float(sp["poll"]))
	for sp in src["parties"]:
		var share := maxf(0.3, float(sp["poll"])) / poll_sum
		parties[sp["id"]] = {
			"name": sp["name"], "family": sp["family"], "econ": float(sp["econ"]), "social": float(sp["social"]),
			"color": sp["color"], "seats": int(sp["seats"]), "fragmented": bool(sp.get("fragmented", false)),
			"base": log(share), "attr": 0.0, "drift": 0.0, "scandal": 0.0, "poll": share * 100.0,
		}
		order.append(sp["id"])
	p["parties"] = parties
	p["order"] = order
	p["seats_total"] = _seat_sum(parties)
	p["government"] = src["government"].duplicate()
	p["head"] = src["head_party"]
	p["capital"] = CAPITAL_START
	# Gesetze: Standardstufe, für das Land überschrieben
	var laws := {}
	for law in defs.laws:
		laws[law["id"]] = int(src["laws"].get(law["id"], law["default"]))
	p["laws"] = laws
	p["law_start"] = laws.duplicate()
	p["law_changed"] = {}
	p["votes"] = []
	p["bills"] = []
	p["elections"] = []
	p["unrest"] = 0.0
	p["low_months"] = 0
	p["early"] = false
	var sat0 := {}
	for gid in c.groups:
		sat0[gid] = float(c.groups[gid]["satisfaction"])
	p["sat0"] = sat0
	c.politics = p
	p["cabinet"] = _new_cabinet(c)
	p["mood"] = Coalition.start_mood(c, p["government"])
	p["exit_months"] = {}
	p["dispute"] = 0.0
	var comp0 := {}
	for m in MINISTRIES:
		comp0[m] = int(p["cabinet"][m]["competence"])
	p["comp0"] = comp0
	c.mods = {}
	_update_mods(c, 1.0)


# ---------------------------------------------------------------------------
# Monatlich
# ---------------------------------------------------------------------------

func monthly(state: GameState) -> void:
	_load_rng(state)
	for id in state.country_ids:
		_step_country(state, state.country(id))
	state.world["rng_state"] = rng.state


## Ältere Spielstände: neu hinzugekommene Gesetze mit ihrer Standardstufe nachtragen
static func ensure_laws(p_defs: Definitions, c: CountryState) -> void:
	var p := c.politics
	if p.is_empty() or not p.has("laws"):
		return
	for law in p_defs.laws:
		if not p["laws"].has(law["id"]):
			p["laws"][law["id"]] = int(law["default"])
			p["law_start"][law["id"]] = int(law["default"])


## Befehle der Computerländer (Gesetze ändern, wenn genug Kapital da ist)
func ai_commands(state: GameState) -> Array[Command]:
	_load_rng(state)
	var cmds: Array[Command] = []
	for id in state.country_ids:
		if state.is_player(id):
			continue
		var c := state.country(id)
		if float(c.politics["capital"]) < 45.0 or rng.randf() > 0.12:
			continue
		var cmd := _ai_pick_law(state, c)
		if cmd:
			cmds.append(cmd)
	state.world["rng_state"] = rng.state
	return cmds


func _load_rng(state: GameState) -> void:
	rng.seed = int(state.world.get("rng_seed", 20250101))
	if state.world.has("rng_state"):
		rng.state = int(state.world["rng_state"])


func _step_country(state: GameState, c: CountryState) -> void:
	var p := c.politics
	ensure_laws(defs, c)
	var gt: Dictionary = defs.government_types[p["gov_type"]]
	# 1) Politisches Kapital
	var majority := government_seats(c) * 2 > int(p["seats_total"])
	var gain := 1.6 * float(gt["capital_rate"]) * (1.0 + mod(c, "capital")) * clampf(0.4 + c.approval / 60.0, 0.3, 1.6)
	gain += 0.6 if majority else 0.0
	# Hohe Wahlbeteiligung gibt der Regierung mehr Rückhalt
	gain *= clampf(0.85 + 0.3 * (float(p.get("turnout", 70.0)) - 50.0) / 40.0, 0.8, 1.2)
	p["capital"] = clampf(float(p["capital"]) + gain, 0.0, CAPITAL_MAX)

	# 2) Umfragen
	_update_polls(c)

	# 3) Minister: Skandale und Streit; Koalitionsklima
	_cabinet_events(state, c)
	_coalition_step(state, c)

	# 4) Unruhe, Proteste, Streiks; Folgen für Abwanderung und Kapitalflucht
	_unrest(state, c)
	consequences(state, c)
	# 4b) Gesetzesvorlagen im Parlament abstimmen
	Legislation.new(defs).monthly(state, c, self, rng)

	# 5) Wirkungen einblenden
	_update_mods(c, MOD_PHASE_IN)

	# 6) Wahlen und Misstrauen
	_check_confidence(state, c, majority)
	var ne: Array = p["next_election"]
	if state.date.year * 12 + state.date.month >= int(ne[0]) * 12 + int(ne[1]):
		hold_election(state, c)
	c.push_history("capital", float(p["capital"]))
	c.push_history("stability", Coalition.stability(c))
	c.push_history("unrest", float(p["unrest"]))


# ---------------------------------------------------------------------------
# Umfragen und Wahlen
# ---------------------------------------------------------------------------

func _update_polls(c: CountryState) -> void:
	var p := c.politics
	var parties: Dictionary = p["parties"]
	var gov: Array = p["government"]
	# Wie haben sich die Gruppen seit Spielbeginn entwickelt?
	var swing := {}
	for pid in parties:
		swing[pid] = 0.0
	for gid in c.groups:
		var g: Dictionary = c.groups[gid]
		var w := float(g["share"]) / 100.0
		var d := clampf((float(g["satisfaction"]) - float(p["sat0"].get(gid, 50.0))) / 25.0, -1.5, 1.5)
		var gpos: Array = defs.group_index[gid]["pos"]
		for pid in parties:
			if pid in gov:
				swing[pid] += 0.6 * w * d
			else:
				swing[pid] -= 0.5 * w * d * _proximity(gpos, parties[pid])
	var sum := 0.0
	for pid in parties:
		var pa: Dictionary = parties[pid]
		pa["drift"] = float(pa["drift"]) * 0.97 + rng.randfn(0.0, 0.012)
		pa["scandal"] = float(pa["scandal"]) * 0.94
		pa["attr"] = swing[pid] + float(pa["drift"]) - float(pa["scandal"])
		sum += exp(float(pa["base"]) + float(pa["attr"]))
	for pid in parties:
		var pa: Dictionary = parties[pid]
		pa["poll"] = exp(float(pa["base"]) + float(pa["attr"])) / sum * 100.0
		c.push_history("poll_" + pid, float(pa["poll"]), 600)


func _proximity(gpos: Array, party: Dictionary) -> float:
	var d := Vector2(float(gpos[0]) - float(party["econ"]), float(gpos[1]) - float(party["social"])).length()
	return clampf(1.0 - d / 1.6, 0.0, 1.0)


## Wahl durchführen: Stimmen, Sitze, Koalition, Kabinett.
func hold_election(state: GameState, c: CountryState) -> void:
	var p := c.politics
	var parties: Dictionary = p["parties"]
	var votes := {}
	var sum := 0.0
	for pid in parties:
		var v := exp(log(maxf(0.05, float(parties[pid]["poll"]))) + rng.randfn(0.0, 0.05))
		votes[pid] = v
		sum += v
	for pid in votes:
		votes[pid] = votes[pid] / sum * 100.0
	# Parlamentsgröße kann sich durch eine Wahlrechtsreform ändern (Deutschland ab 2025: 630 Sitze)
	if p.has("seats_next"):
		p["seats_total"] = int(p["seats_next"])
		p.erase("seats_next")
	# Beschlossene Wahlrechtsänderungen (Sperrklausel, Wahlperiode, Wahlpflicht) treten jetzt in Kraft
	var rules: Dictionary = p.get("pending_rules", {})
	if rules.has("threshold"):
		p["threshold"] = float(rules["threshold"])
	if rules.has("term"):
		p["term"] = int(rules["term"])
	if rules.has("compulsory"):
		p["compulsory"] = bool(rules["compulsory"])
	p["pending_rules"] = {}
	p["turnout"] = clampf(float(p.get("turnout", 70.0)) + rng.randfn(0.0, 1.5) + (c.approval - 40.0) * 0.03, 35.0, 95.0)
	if bool(p.get("compulsory", false)):
		p["turnout"] = maxf(float(p["turnout"]), 88.0)
	var seats := allocate_seats(p, votes)
	for pid in parties:
		parties[pid]["seats"] = seats[pid]
		parties[pid]["last_vote"] = votes[pid]
	var old_head: String = p["head"]
	var old_gov: Array = p["government"].duplicate()
	var coalition := form_government(c)
	p["government"] = coalition["parties"]
	p["head"] = coalition["head"]
	p["support"] = coalition.get("support", [])
	var y := state.date.year + int(p["term"])
	p["next_election"] = [y, state.date.month]
	p["early"] = false
	p["low_months"] = 0
	var hist: Array = p["elections"]
	hist.append({"date": state.date.format_month(), "votes": votes, "seats": seats,
		"government": p["government"].duplicate(), "head": p["head"]})
	if hist.size() > 8:
		hist.pop_front()
	if state.is_player(c.id):
		var best := ""
		for pid in votes:
			if best == "" or float(votes[pid]) > float(votes[best]):
				best = pid
		News.election(state, c, party_name(c, best), float(votes[best]))
	# Neue Regierung: frische Umfragebasis (Flitterwochen), neues Kabinett, etwas Kapital
	for pid in parties:
		var pa: Dictionary = parties[pid]
		pa["base"] = log(maxf(0.003, votes[pid] / 100.0))
		pa["attr"] = 0.0
		pa["drift"] = 0.0
	for gid in c.groups:
		p["sat0"][gid] = float(c.groups[gid]["satisfaction"])
	var changed: bool = old_head != p["head"] or old_gov != p["government"]
	if changed:
		p["cabinet"] = _new_cabinet(c)
		p["capital"] = maxf(float(p["capital"]), CAPITAL_START)
	p["mood"] = Coalition.start_mood(c, (p["government"] as Array) + (p["support"] as Array))
	p["exit_months"] = {}
	if state.is_player(c.id):
		c.flags["formation_until"] = state.date.month_index() + 2
		formation_open.emit(c.id)
	var text := "Wahl in %s: %s gewinnt %.1f %%. Regierung: %s." % [
		c.name, party_name(c, _largest(votes)), votes[_largest(votes)], coalition_text(c)]
	state.add_event(c.id, text, 1 if state.is_player(c.id) else 0)
	if changed and state.is_player(c.id):
		var msg := "Regierungswechsel: Die neue Regierung wird von %s geführt (%s)." % [party_name(c, p["head"]), coalition_text(c)]
		if old_head == p["head"]:
			msg = "Die Regierung bleibt im Amt, aber in neuer Zusammensetzung: %s." % coalition_text(c)
		government_changed.emit(c.id, msg)


func allocate_seats(p: Dictionary, votes: Dictionary) -> Dictionary:
	var total := int(p["seats_total"])
	var seats := {}
	for pid in votes:
		seats[pid] = 0
	var parties: Dictionary = p["parties"]
	if p["system"] == "majoritarian":
		# Mehrheitswahl: große Parteien bekommen überproportional viele Sitze, Regionalparteien proportional
		var k := float(p["seat_power"])
		var weights := {}
		var wsum := 0.0
		for pid in votes:
			var regional: bool = parties[pid]["family"] == "regional"
			var w := float(votes[pid]) / 100.0
			weights[pid] = w if regional else pow(w, k)
			wsum += weights[pid]
		# Regionalparteien bekommen ihren Stimmenanteil, der Rest wird nach Gewicht verteilt
		var reg_share := 0.0
		for pid in votes:
			if parties[pid]["family"] == "regional":
				reg_share += float(votes[pid]) / 100.0
		var other_sum := wsum - reg_share
		var quotas := {}
		for pid in votes:
			if parties[pid]["family"] == "regional":
				quotas[pid] = float(votes[pid]) / 100.0 * total
			else:
				quotas[pid] = weights[pid] / maxf(0.0001, other_sum) * (1.0 - reg_share) * total
		return _largest_remainder(quotas, total)
	# Verhältniswahl mit Sperrklausel: D'Hondt, Sainte-Laguë oder Hare (größte Reste), je nach Land
	var eligible := {}
	for pid in votes:
		var v := float(votes[pid])
		if parties[pid]["fragmented"]:
			v *= 0.3    # viele Kleinstparteien: nur ein Teil kommt ins Parlament
		if v >= float(p["threshold"]) or (parties[pid]["family"] == "regional" and not parties[pid]["fragmented"]):
			eligible[pid] = v
	if eligible.is_empty():
		eligible = votes.duplicate()
	var method := String(p.get("method", "dhondt"))
	if method == "hare":
		var esum := 0.0
		for pid in eligible:
			esum += float(eligible[pid])
		var quotas := {}
		for pid in eligible:
			quotas[pid] = float(eligible[pid]) / esum * total
		var hare := _largest_remainder(quotas, total)
		for pid in hare:
			seats[pid] = hare[pid]
		return seats
	for i in total:
		var best := ""
		var best_q := -1.0
		for pid in eligible:
			var div: float = (2.0 * seats[pid] + 1.0) if method == "sainte_lague" else (seats[pid] + 1.0)
			var q: float = float(eligible[pid]) / div
			if q > best_q:
				best_q = q
				best = pid
		seats[best] += 1
	return seats


func _largest_remainder(quotas: Dictionary, total: int) -> Dictionary:
	var seats := {}
	var used := 0
	var rest := []
	for pid in quotas:
		seats[pid] = int(floor(quotas[pid]))
		used += seats[pid]
		rest.append([quotas[pid] - floor(quotas[pid]), pid])
	rest.sort_custom(func(a, b): return a[0] > b[0])
	var i := 0
	while used < total and rest.size() > 0:
		seats[rest[i % rest.size()][1]] += 1
		used += 1
		i += 1
	return seats


## Koalitionsbildung: die stärkste Partei sucht die ideologisch passendste Mehrheit.
func form_government(c: CountryState) -> Dictionary:
	var p := c.politics
	var parties: Dictionary = p["parties"]
	var total := int(p["seats_total"])
	var isolated: Array = p["isolated"]
	var ranked: Array = parties.keys()
	ranked.sort_custom(func(a, b): return int(parties[a]["seats"]) > int(parties[b]["seats"]))
	if p["gov_type"] == "konkordanz":
		var four := []
		for pid in ranked:
			if not parties[pid]["fragmented"] and four.size() < 4:
				four.append(pid)
		return {"parties": four, "head": four[0]}
	var formateur: String = ranked[0]
	for pid in ranked:
		if not (pid in isolated) and not parties[pid]["fragmented"]:
			formateur = pid
			break
	if int(parties[formateur]["seats"]) * 2 > total:
		return {"parties": [formateur], "head": formateur}
	var candidates := []
	for pid in ranked:
		if pid != formateur and not (pid in isolated) and not parties[pid]["fragmented"] and int(parties[pid]["seats"]) > 0:
			candidates.append(pid)
	var best: Array = []
	var best_cost := INF
	var n := candidates.size()
	for mask in range(1, 1 << n):
		var members := [formateur]
		for i in n:
			if mask & (1 << i):
				members.append(candidates[i])
		if members.size() > 5:
			continue
		var s := 0
		for pid in members:
			s += int(parties[pid]["seats"])
		if s * 2 <= total:
			continue
		var cost := _coalition_cost(parties, members) + 0.25 * (members.size() - 1) + 0.4 * float(s - total / 2) / total
		if cost < best_cost:
			best_cost = cost
			best = members
	if best.is_empty():
		# Keine Mehrheit möglich: Minderheitsregierung, nächste Partei toleriert
		var support := []
		if candidates.size() > 0:
			var nearest: String = candidates[0]
			var nd := INF
			for pid in candidates:
				var d := _distance(parties[formateur], parties[pid])
				if d < nd:
					nd = d
					nearest = pid
			support.append(nearest)
		return {"parties": [formateur], "head": formateur, "support": support}
	return {"parties": best, "head": formateur}


func _coalition_cost(parties: Dictionary, members: Array) -> float:
	# Entscheidend ist der größte Abstand zwischen zwei Partnern: auch ein kleiner Partner
	# am anderen Ende des Spektrums macht eine Koalition unrealistisch.
	var worst := 0.0
	for i in members.size():
		for j in range(i + 1, members.size()):
			worst = maxf(worst, _distance(parties[members[i]], parties[members[j]]))
	return worst * 2.0


func _distance(a: Dictionary, b: Dictionary) -> float:
	return Vector2(float(a["econ"]) - float(b["econ"]), float(a["social"]) - float(b["social"])).length()


func _check_confidence(state: GameState, c: CountryState, majority: bool) -> void:
	var p := c.politics
	var gt: Dictionary = defs.government_types[p["gov_type"]]
	if not gt["early_election"] or p["early"]:
		return
	var support_seats := government_seats(c)
	for pid in p["support"]:
		support_seats += int(p["parties"][pid]["seats"])
	var weak := support_seats * 2 <= int(p["seats_total"]) or not majority and c.approval < 22.0
	if c.approval < 26.0 and weak:
		p["low_months"] = int(p["low_months"]) + 1
	else:
		p["low_months"] = 0
	if int(p["low_months"]) >= 6:
		schedule_early_election(state, c, "Die Regierung hat das Vertrauen des Parlaments verloren. Neuwahlen in zwei Monaten.")


func schedule_early_election(state: GameState, c: CountryState, text: String) -> void:
	var p := c.politics
	var m := state.date.year * 12 + state.date.month - 1 + 2
	p["next_election"] = [m / 12, m % 12 + 1]
	p["early"] = true
	state.add_event(c.id, text, 2 if state.is_player(c.id) else 0)


# ---------------------------------------------------------------------------
# Gesetze
# ---------------------------------------------------------------------------

## Abstimmung im Parlament vorhersagen (gleiche Regeln wie bei der echten Abstimmung).
func tally(c: CountryState, law_id: String, new_level: int) -> Dictionary:
	var p := c.politics
	var law: Dictionary = defs.law_index[law_id]
	var old_pos := float(law["levels"][int(p["laws"][law_id])]["pos"])
	var new_pos := float(law["levels"][new_level]["pos"])
	return Parliament.tally_axis(c, law["axis"], old_pos, new_pos)


func law_cost(c: CountryState, law_id: String) -> float:
	var base := float(defs.law_index[law_id]["cost"])
	var minority := government_seats(c) * 2 <= int(c.politics["seats_total"])
	return base * (1.3 if minority else 1.0)


## Wird von ChangeLawCommand nach erfolgreicher Abstimmung aufgerufen.
func apply_law(state: GameState, c: CountryState, law_id: String, level: int) -> void:
	var p := c.politics
	var law: Dictionary = defs.law_index[law_id]
	var old := int(p["laws"][law_id])
	p["laws"][law_id] = level
	p["law_changed"][law_id] = state.date.month_index()
	# Einmalige Preiswirkung (z. B. CO2-Preis) kommt wie die Mehrwertsteuer über Monate an
	var dp := float(law["levels"][level]["effects"].get("price_level", 0.0)) \
		- float(law["levels"][old]["effects"].get("price_level", 0.0))
	c.vat_shock_pending += dp / 100.0
	# Regeln der Politik (Sperrklausel, Wahlperiode, Wahlpflicht) gelten ab der nächsten Wahl
	var ps: Dictionary = law["levels"][level].get("politics_set", {})
	for k in ps:
		p["pending_rules"] = p.get("pending_rules", {})
		p["pending_rules"][k] = ps[k]


func record_vote(state: GameState, c: CountryState, law_id: String, from_level: int, to_level: int, result: Dictionary, how: String) -> void:
	var votes_log: Array = c.politics["votes"]
	votes_log.append({"date": state.date.format_long(), "law": law_id, "from": from_level, "to": to_level,
		"yes": result["yes"], "no": result["no"], "passed": result["passed"], "how": how})
	if votes_log.size() > 30:
		votes_log.pop_front()


## Gesamtwirkung aller Gesetze relativ zum Start, plus Minister, plus Unruhe.
func target_mods(c: CountryState) -> Dictionary:
	var p := c.politics
	var t := {"groups": {}, "issues": {}, "sector": {}}
	for law in defs.laws:
		var cur := int(p["laws"][law["id"]])
		var start := int(p["law_start"][law["id"]])
		if cur == start:
			continue
		var ec: Dictionary = law["levels"][cur]["effects"]
		var es: Dictionary = law["levels"][start]["effects"]
		var cond: Dictionary = law.get("cond", {})
		for k in SCALAR_MODS:
			var d := float(ec.get(k, 0.0)) - float(es.get(k, 0.0))
			if d != 0.0:
				if cond.has(k):
					d *= condition(c, String(cond[k]), d)
				t[k] = float(t.get(k, 0.0)) + d
		for sub in ["groups", "issues", "sector"]:
			var a: Dictionary = ec.get(sub, {})
			var b: Dictionary = es.get(sub, {})
			var keys := {}
			for key in a:
				keys[key] = true
			for key in b:
				keys[key] = true
			for key in keys:
				var d := float(a.get(key, 0.0)) - float(b.get(key, 0.0))
				t[sub][key] = float(t[sub].get(key, 0.0)) + d
	# Minister: Kompetenz gegenüber dem Startkabinett
	var cab: Dictionary = p["cabinet"]
	var comp0: Dictionary = p["comp0"]
	var dc := func(m: String) -> float: return float(cab[m]["competence"]) - float(comp0.get(m, cab[m]["competence"])) if cab.has(m) else 0.0
	t["risk"] = float(t.get("risk", 0.0)) - 0.06 * dc.call("finance")
	t["tfp"] = float(t.get("tfp", 0.0)) + 0.02 * dc.call("economy") + 0.012 * dc.call("education")
	t["confidence"] = float(t.get("confidence", 0.0)) + 0.004 * dc.call("economy")
	t["nat_unemp"] = float(t.get("nat_unemp", 0.0)) - 0.08 * dc.call("labor")
	t["issues"]["security"] = float(t["issues"].get("security", 0.0)) + 0.04 * dc.call("interior")
	t["issues"]["health"] = float(t["issues"].get("health", 0.0)) + 0.04 * dc.call("health")
	t["issues"]["education"] = float(t["issues"].get("education", 0.0)) + 0.03 * dc.call("education")
	t["trade"] = float(t.get("trade", 0.0)) + 0.4 * dc.call("foreign")
	t["mil_readiness"] = float(t.get("mil_readiness", 0.0)) + 0.02 * dc.call("defense")
	t["tfp"] = float(t["tfp"]) + 0.008 * dc.call("transport")
	t["issues"]["environment"] = float(t["issues"].get("environment", 0.0)) + 0.04 * dc.call("environment")
	# Unruhe drückt auf das Vertrauen der Wirtschaft
	t["confidence"] = float(t["confidence"]) - 0.0015 * maxf(0.0, float(p["unrest"]) - 10.0)
	return t


## Lageabhängige Stärke einer Gesetzeswirkung (Faktor, 1 = wie im Datensatz). d: Vorzeichen der Wirkung.
static func condition(c: CountryState, name: String, d: float) -> float:
	match name:
		"slack":
			# Zusätzliche Arbeitskräfte finden nur Jobs, wenn es welche gibt; weniger Arbeitskräfte wirken immer
			return clampf(1.0 - maxf(0.0, c.unemployment - 6.0) / 12.0, 0.4, 1.0) if d > 0.0 else 1.0
		"health":
			# Länger arbeiten können nur Gesunde; bei Arbeitslosigkeit finden Ältere schwer Jobs
			var h := clampf(0.5 + 0.5 * float(c.stocks.get("health", 1.0)), 0.6, 1.1)
			return h * (clampf(1.0 - maxf(0.0, c.unemployment - 6.0) / 12.0, 0.4, 1.0) if d > 0.0 else 1.0)
		"margin":
			# Dünne Gewinnmargen: höhere Lohnkosten kosten mehr Jobs; dicke Margen federn ab
			var ratio := c.profits / maxf(1.0, EconomySystem.PROFIT_SHARE * c.gdp)
			return clampf(1.0 + 1.5 * (1.0 - ratio), 0.6, 1.6) if d > 0.0 else 1.0
		"confidence":
			return clampf(1.0 + 1.5 * (c.confidence - 1.0), 0.5, 1.4)
	return 1.0


func _update_mods(c: CountryState, rate: float) -> void:
	var t := target_mods(c)
	var m := c.mods
	for k in SCALAR_MODS:
		if k == "strike":
			continue  # Streiks setzt _unrest direkt (nur im Streikmonat)
		var cur := float(m.get(k, 0.0))
		var target := float(t.get(k, 0.0))
		# Wirkungen auf Stimmung und Kapital sofort, auf die Wirtschaft schrittweise
		var r := 1.0 if k in ["capital", "scandal", "unrest", "approval"] else rate
		m[k] = cur + (target - cur) * r
	for sub in ["groups", "issues", "sector"]:
		if not m.has(sub):
			m[sub] = {}
		var keys := {}
		for key in t[sub]:
			keys[key] = true
		for key in m[sub]:
			keys[key] = true
		for key in keys:
			var cur := float(m[sub].get(key, 0.0))
			m[sub][key] = cur + (float(t[sub].get(key, 0.0)) - cur) * maxf(rate, 0.3)


static func mod(c: CountryState, key: String) -> float:
	return float(c.mods.get(key, 0.0))


# ---------------------------------------------------------------------------
# Kabinett
# ---------------------------------------------------------------------------

## Neues Kabinett mit dem gespeicherten Zufallsgenerator (für Befehle von außen)
func new_cabinet(state: GameState, c: CountryState) -> Dictionary:
	_load_rng(state)
	var cab := _new_cabinet(c)
	state.world["rng_state"] = rng.state
	return cab


func _new_cabinet(c: CountryState) -> Dictionary:
	var cab := {}
	var share := fair_allocation(c)
	for m in MINISTRIES:
		cab[m] = make_minister(c, share[m])
	return cab


## Ressorts nach Sitzen auf die Regierungsparteien verteilen (gewichtet nach Bedeutung, D'Hondt).
## Die Partei des Regierungschefs bekommt zuerst die Finanzen oder das wichtigste freie Ressort.
func fair_allocation(c: CountryState) -> Dictionary:
	var p := c.politics
	var gov: Array = p["government"]
	var order: Array = MINISTRIES.keys()
	order.sort_custom(func(a, b): return float(MINISTRY_WEIGHT[a]) > float(MINISTRY_WEIGHT[b]))
	var got := {}
	for pid in gov:
		got[pid] = 0.0
	var out := {}
	for m in order:
		var best: String = gov[0]
		var best_q := -1.0
		for pid in gov:
			var q := float(maxi(1, int(p["parties"][pid]["seats"]))) / (1.0 + float(got[pid]))
			if pid != p["head"] and m == "finance" and gov.size() > 1:
				q *= 0.9
			if q > best_q:
				best_q = q
				best = pid
		out[m] = best
		got[best] = float(got[best]) + float(MINISTRY_WEIGHT[m])
	return out


## Anteil der Ressorts (nach Bedeutung) je Regierungspartei im Verhältnis zu ihrem Sitzanteil
## in der Koalition: 1 = gerecht, < 1 = benachteiligt.
static func portfolio_fairness(c: CountryState) -> Dictionary:
	var p := c.politics
	var gov: Array = p["government"]
	var seats := 0.0
	for pid in gov:
		seats += float(maxi(1, int(p["parties"][pid]["seats"])))
	var weight := 0.0
	var have := {}
	for pid in gov:
		have[pid] = 0.0
	for m in p["cabinet"]:
		var w := float(MINISTRY_WEIGHT.get(m, 1.0))
		weight += w
		var pid: String = p["cabinet"][m]["party"]
		if have.has(pid):
			have[pid] = float(have[pid]) + w
	var out := {}
	for pid in gov:
		var fair := float(maxi(1, int(p["parties"][pid]["seats"]))) / seats
		out[pid] = (float(have[pid]) / weight) / fair if fair > 0.0 else 1.0
	return out


## Koalitionsklima: erholt sich langsam, leidet unter ungerechter Ressortverteilung und schlechter
## Zustimmung. Bleibt ein Partner lange unter MOOD_EXIT, verlässt er die Koalition.
func _coalition_step(state: GameState, c: CountryState) -> void:
	var p := c.politics
	if not p.has("mood"):
		p["mood"] = Coalition.start_mood(c, (p["government"] as Array) + (p.get("support", []) as Array))
		p["exit_months"] = {}
	var cab: Dictionary = p["cabinet"]
	if cab.size() < MINISTRIES.size():
		# Spielstände mit weniger Ressorts: fehlende Ministerien besetzen
		var share := fair_allocation(c)
		for m in MINISTRIES:
			if not cab.has(m):
				cab[m] = make_minister(c, share[m])
				p["comp0"][m] = int(cab[m]["competence"])
	var mood: Dictionary = p["mood"]
	var fair := portfolio_fairness(c)
	var members: Array = (p["government"] as Array) + (p.get("support", []) as Array)
	for pid in mood.keys():
		if not (pid in members):
			mood.erase(pid)
	var exits: Dictionary = p.get("exit_months", {})
	var leaving := ""
	for pid in members:
		var m := float(mood.get(pid, 65.0))
		var f := float(fair.get(pid, 1.0))
		var target := 68.0 + 30.0 * clampf(f - 1.0, -0.8, 0.4) + 0.3 * (c.approval - 35.0)
		if pid == p["head"]:
			target += 12.0
		m += (target - m) * 0.05
		mood[pid] = clampf(m, 0.0, 100.0)
		if pid != p["head"] and m < MOOD_EXIT:
			exits[pid] = int(exits.get(pid, 0)) + 1
			if int(exits[pid]) == 2 and state.is_player(c.id):
				state.add_event(c.id, "%s droht mit dem Ende der Koalition. Ohne Zugeständnisse steigt die Partei aus." % p["parties"][pid]["name"], 2)
			if int(exits[pid]) >= MOOD_EXIT_MONTHS:
				leaving = pid
		else:
			exits[pid] = 0
	p["exit_months"] = exits
	p["dispute"] = float(p.get("dispute", 0.0)) * 0.85
	if leaving != "":
		_partner_leaves(state, c, leaving)


func _partner_leaves(state: GameState, c: CountryState, pid: String) -> void:
	var p := c.politics
	var name: String = p["parties"][pid]["name"]
	(p["government"] as Array).erase(pid)
	(p.get("support", []) as Array).erase(pid)
	p["mood"].erase(pid)
	p["exit_months"].erase(pid)
	# Ressorts des Partners gehen an die übrigen Regierungsparteien
	var share := fair_allocation(c)
	for m in p["cabinet"]:
		if p["cabinet"][m]["party"] == pid:
			p["cabinet"][m] = make_minister(c, share[m])
	var majority := government_seats(c) * 2 > int(p["seats_total"])
	state.add_event(c.id, "%s verlässt die Regierung. %s" % [name,
		"Die Koalition hat weiter eine Mehrheit." if majority else "Die Regierung ist jetzt eine Minderheitsregierung."], 2 if state.is_player(c.id) else 0)
	for gid in c.groups:
		c.groups[gid]["satisfaction"] = maxf(0.0, float(c.groups[gid]["satisfaction"]) - 2.0)


func _seat_pool(c: CountryState) -> Array:
	var p := c.politics
	var pool := []
	for pid in p["government"]:
		var n := maxi(1, int(round(float(p["parties"][pid]["seats"]) / 10.0)))
		if pid == p["head"]:
			n = int(n * 1.5) + 1
		for i in n:
			pool.append(pid)
	return pool


func make_minister(c: CountryState, party: String) -> Dictionary:
	var lang: String = defs.politics[c.id]["names"]
	var nm: Dictionary = defs.names.get(lang, defs.names["de"])
	var first: Array = nm["first"]
	var last: Array = nm["last"]
	return {
		"name": "%s %s" % [first[rng.randi() % first.size()], last[rng.randi() % last.size()]],
		"party": party,
		"competence": rng.randi_range(1, 5),
		"loyalty": rng.randi_range(1, 5),
		"scandal": snappedf(rng.randf_range(0.1, 1.0), 0.01),
		"months": 0,
	}


## Drei Kandidaten für ein Ministerium (deterministisch je Monat und Ressort).
func candidates(state: GameState, c: CountryState, ministry: String) -> Array:
	var saved := rng.state
	rng.seed = hash([state.world.get("rng_seed", 0), c.id, ministry, state.date.month_index()])
	var out := []
	for pid in c.politics["government"]:
		out.append(make_minister(c, pid))
	var pool := _seat_pool(c)
	while out.size() < 3:
		out.append(make_minister(c, pool[rng.randi() % pool.size()]))
	rng.state = saved
	return out


func _cabinet_events(state: GameState, c: CountryState) -> void:
	var p := c.politics
	var cab: Dictionary = p["cabinet"]
	var scandal_mult := maxf(0.1, 1.0 + mod(c, "scandal"))
	for m in cab:
		var mi: Dictionary = cab[m]
		mi["months"] = int(mi["months"]) + 1
		if rng.randf() < 0.006 * float(mi["scandal"]) * scandal_mult:
			var party: String = mi["party"]
			p["parties"][party]["scandal"] = float(p["parties"][party]["scandal"]) + 0.12
			p["capital"] = maxf(0.0, float(p["capital"]) - 6.0)
			for gid in c.groups:
				c.groups[gid]["satisfaction"] = maxf(0.0, float(c.groups[gid]["satisfaction"]) - 1.5)
			mi["scandal_hit"] = true
			if state.is_player(c.id):
				state.add_event(c.id, "Skandal: %s (%s) gerät wegen einer Affäre unter Druck. Zustimmung und politisches Kapital sinken." % [
					mi["name"], MINISTRIES[m]], 2)
		elif int(mi["loyalty"]) <= 1 and rng.randf() < 0.03:
			p["capital"] = maxf(0.0, float(p["capital"]) - 4.0)
			if state.is_player(c.id):
				state.add_event(c.id, "%s (%s) kritisiert die Regierung öffentlich. Das kostet politisches Kapital." % [
					mi["name"], MINISTRIES[m]], 1)


# ---------------------------------------------------------------------------
# Unruhe, Proteste und Streiks
# ---------------------------------------------------------------------------

func _unrest(state: GameState, c: CountryState) -> void:
	var p := c.politics
	var total := 0.0
	var worst := ""
	var worst_v := 0.0
	var pressure := {}
	for gid in c.groups:
		var g: Dictionary = c.groups[gid]
		var mil := float(defs.group_index[gid].get("militancy", 1.0))
		var v := maxf(0.0, 35.0 - float(g["satisfaction"])) / 35.0 * mil * float(g["share"])
		pressure[gid] = v
		total += v
		if v > worst_v:
			worst_v = v
			worst = gid
	var unrest := clampf(total * 1.2 + mod(c, "unrest") + float(p.get("fx", {}).get("unrest", 0.0)), 0.0, 100.0)
	p["unrest"] = float(p["unrest"]) + (unrest - float(p["unrest"])) * 0.4
	c.mods["strike"] = 0.0
	var u := float(p["unrest"])
	if u > 6.0 and worst != "" and rng.randf() < u / 50.0:
		var gname: String = defs.group_index[worst]["name"]
		var is_strike := worst in ["workers", "civil_servants", "low_income", "farmers"] \
			and rng.randf() < clampf(0.35 * (1.0 + mod(c, "strike")), 0.05, 0.9)
		if is_strike:
			# Streik: ein Teil der Produktion fällt in diesem Monat aus
			# Ein großer Streik kostet in Deutschland etwa 0,1 % der Monatsleistung, Generalstreiks mehr
			c.mods["strike"] = clampf(0.0004 + u / 25000.0, 0.0, 0.004)
			if state.is_player(c.id):
				state.add_event(c.id, "Streik: %s legen die Arbeit nieder. Die Wirtschaftsleistung sinkt in diesem Monat um %.1f %%." % [
					gname, c.mods["strike"] * 100.0], 2)
		else:
			p["capital"] = maxf(0.0, float(p["capital"]) - 2.0)
			if state.is_player(c.id):
				state.add_event(c.id, "Proteste: %s gehen gegen die Regierung auf die Straße." % gname, 1)
	p["pressure"] = pressure


## Harte Folgen falscher Politik (eigene Faustformeln, schrittweise eingeblendet):
## - Abwanderung: hohe Abgaben auf Arbeit, hohe Arbeitslosigkeit und Unruhe treiben
##   Fachkräfte ins Ausland (weniger Bevölkerung, Arbeitskräfte und Produktivität).
## - Kapitalflucht: hohe Unternehmens-, Kapital- und Vermögensteuern sowie Unruhe
##   lassen Betriebe abwandern (weniger Investitionen, weniger Vertrauen).
## - Ungleichheit und Teuerung: ein steigender Gini und hohe Inflation erzeugen Unruhe.
## Die Werte landen in politics.fx und wirken über CountryState.mod().
func consequences(state: GameState, c: CountryState) -> void:
	var p := c.politics
	if not p.has("gini0"):
		p["gini0"] = c.gini
	var bt: Dictionary = c.calib.get("base_taxes", {})
	var tx := func(k: String) -> float: return float(c.taxes.get(k, 0.0)) - float(bt.get(k, c.taxes.get(k, 0.0)))
	var labor_burden := maxf(0.0, 5.0 * tx.call("income") + 4.0 * tx.call("social")
		+ 2.0 * tx.call("inheritance") + 25.0 * tx.call("wealth"))
	var capital_burden := maxf(0.0, 4.0 * tx.call("corporate") + 1.5 * tx.call("capital_gains")
		+ 40.0 * tx.call("wealth") + 3.0 * tx.call("trade"))
	var jobs := maxf(0.0, c.unemployment - 7.0) / 10.0
	var unr := maxf(0.0, float(p["unrest"]) - 12.0) / 40.0
	var emig := clampf(0.5 * labor_burden + 0.6 * jobs + 0.5 * unr, 0.0, 1.5)
	var flight := clampf(capital_burden + 0.5 * unr, 0.0, 1.5)
	var dg := c.gini - float(p["gini0"])
	var target := {
		"pop_growth": -0.35 * emig,
		"labor": -1.5 * emig,
		"tfp": -0.04 * emig - 0.03 * flight,
		"invest": -4.0 * flight,
		"confidence": -0.012 * flight,
		"unrest": 150.0 * maxf(0.0, dg) + 0.8 * maxf(0.0, c.inflation - 4.0),
	}
	var fx: Dictionary = p.get("fx", {})
	for k in target:
		var cur := float(fx.get(k, 0.0))
		fx[k] = cur + (float(target[k]) - cur) * 0.1
	p["fx"] = fx
	p["emigration"] = emig
	p["capital_flight"] = flight
	if state.is_player(c.id):
		var warned: Dictionary = p.get("fx_warned", {})
		for pair in [["emigration", emig, "Abwanderung: Gut ausgebildete Fachkräfte verlassen %s wegen hoher Abgaben, fehlender Jobs oder Unruhe."],
				["flight", flight, "Kapitalflucht: Unternehmen verlagern Investitionen aus %s ins Ausland."]]:
			var on := float(pair[1]) > 0.3
			if on and not bool(warned.get(pair[0], false)):
				state.add_event(c.id, String(pair[2]) % c.name, 2)
			warned[pair[0]] = on if on else (float(pair[1]) > 0.15 and bool(warned.get(pair[0], false)))
		p["fx_warned"] = warned


# ---------------------------------------------------------------------------
# KI
# ---------------------------------------------------------------------------

func _ai_pick_law(state: GameState, c: CountryState) -> Command:
	var p := c.politics
	var head: Dictionary = p["parties"][p["head"]]
	var options := []
	for law in defs.laws:
		var id: String = law["id"]
		if state.date.month_index() - int(p["law_changed"].get(id, -999)) < 24:
			continue
		var cur := int(p["laws"][id])
		var x := float(head[law["axis"]])
		for step in [-1, 1]:
			var nl: int = cur + step
			if nl < 0 or nl >= (law["levels"] as Array).size():
				continue
			var gain := absf(float(law["levels"][cur]["pos"]) - x) - absf(float(law["levels"][nl]["pos"]) - x)
			if gain < 0.25 or law_cost(c, id) > float(p["capital"]):
				continue
			if _approval_effect(c, law, cur, nl) < -1.2:
				continue
			if not tally(c, id, nl)["passed"]:
				continue
			options.append([gain, id, nl])
	if options.is_empty():
		return null
	var pick: Array = options[rng.randi() % options.size()]
	return ChangeLawCommand.new(c.id, pick[1], pick[2])


## Ungefähre Wirkung einer Gesetzesänderung auf die Zustimmung (Punkte).
func _approval_effect(c: CountryState, law: Dictionary, from: int, to: int) -> float:
	var a: Dictionary = law["levels"][to]["effects"].get("groups", {})
	var b: Dictionary = law["levels"][from]["effects"].get("groups", {})
	var s := 0.0
	for gid in c.groups:
		s += (float(a.get(gid, 0.0)) - float(b.get(gid, 0.0))) * float(c.groups[gid]["share"]) / 100.0
	return s + float(law["levels"][to]["effects"].get("approval", 0.0)) - float(law["levels"][from]["effects"].get("approval", 0.0))


# ---------------------------------------------------------------------------
# Hilfen für Oberfläche und Befehle
# ---------------------------------------------------------------------------

static func government_seats(c: CountryState) -> int:
	var s := 0
	for pid in c.politics["government"]:
		s += int(c.politics["parties"][pid]["seats"])
	return s


static func party_name(c: CountryState, pid: String) -> String:
	return String(c.politics["parties"].get(pid, {}).get("name", pid))


static func coalition_text(c: CountryState) -> String:
	var names := []
	for pid in c.politics["government"]:
		names.append(party_name(c, pid))
	return ", ".join(names)


static func _seat_sum(parties: Dictionary) -> int:
	var s := 0
	for pid in parties:
		s += int(parties[pid]["seats"])
	return s


static func _largest(d: Dictionary) -> String:
	var best := ""
	var bv := -INF
	for k in d:
		if float(d[k]) > bv:
			bv = float(d[k])
			best = k
	return best
