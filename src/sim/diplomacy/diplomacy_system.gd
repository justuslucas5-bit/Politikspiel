class_name DiplomacySystem
extends RefCounted
## Außenpolitik und ihre Folgen für die Wirtschaft.
##
## Beziehungen (-100 bis +100) ergeben sich aus gemeinsamen Bündnissen (EU, NATO), Verträgen, Staatsbesuchen,
## Sanktionen und Kriegen. Sie bewegen sich jeden Monat ein Stück auf ihren Zielwert zu.
##
## Wirtschaftliche Folgen (alles landet in CountryState.diplomacy["mods"] und wirkt über CountryState.mod):
## - Handel: Jedes Land exportiert einen festen Anteil an jedes andere (data/diplomacy, Eurostat 2023).
##   Krieg unterbricht diesen Handel ganz, Sanktionen je nach Stufe teilweise. Mit der Zeit finden bis zu 40 %
##   der Waren neue Abnehmer. Der plötzliche Ausfall treibt kurzzeitig die Preise und drückt die Stimmung.
## - Krieg: Einsatzkosten je nach Mobilmachung, Zerstörung von Kapital (Bombardierung, besetzte Gebiete),
##   steigende Energiepreise in ganz Europa.
## - Wiederaufbau: Zerstörtes wird nach und nach ersetzt, 40 % zahlt der Staat, den Rest Unternehmen
##   und Haushalte. Das bringt dem Bau viele Aufträge.
## - Flüchtlinge: verlassen Länder, in denen gekämpft wird. Aufnahmeländer zahlen Versorgung, die Mieten steigen,
##   und nach und nach finden die Menschen Arbeit. Nach dem Krieg kehrt ein Teil zurück.
## - Rüstung: Befreundete Länder im Krieg kaufen Waffen, das steigert die Exporte der Rüstungsbranche.

const WAR_COST := [0.6, 2.0, 5.0]   ## Einsatzkosten im Krieg in % der Wirtschaftsleistung je Mobilmachungsstufe (Schätzung)
const REFUGEE_COST := 14000.0       ## Euro je Flüchtling und Jahr (Unterkunft, Versorgung, Kurse), Preise 2025, Schätzung
const REBUILD_RATE := 0.025         ## Anteil der Schäden, der pro Monat im Frieden wiederaufgebaut wird
const REBUILD_PUBLIC := 0.4         ## Staatsanteil am Wiederaufbau
const ADAPT_MAX := 0.4              ## so viel verlorener Handel findet mit der Zeit neue Wege
const INTEGRATION := 0.03           ## Anteil der Flüchtlinge, der pro Monat Arbeit findet
const STAY_IN_REGION := 0.55       ## Anteil der Flüchtlinge, der in einem der Spielländer bleibt
const SANCTION_COOLDOWN := 3        ## Monate, bevor die KI eine Sanktion wieder ändert

var defs: Definitions


func _init(p_defs: Definitions) -> void:
	defs = p_defs


static func pair(a: String, b: String) -> String:
	return a + "|" + b if a < b else b + "|" + a


static func data(state: GameState) -> Dictionary:
	return state.world.get("diplomacy", {})


func initialize(state: GameState) -> void:
	var orgs := {}
	for oid in defs.diplomacy["organizations"]:
		var o: Dictionary = defs.diplomacy["organizations"][oid]
		var members := []
		for m in o["members"]:
			if state.country(m) != null:
				members.append(m)
		orgs[oid] = {"name": o["name"], "kind": o["kind"], "members": members, "associates": (o.get("associates", []) as Array).duplicate()}
	var treaties := []
	for t in defs.diplomacy.get("treaties", []):
		if state.country(t["a"]) != null and state.country(t["b"]) != null:
			treaties.append({"type": t["type"], "a": t["a"], "b": t["b"], "since": state.date.month_index()})
	state.world["diplomacy"] = {"orgs": orgs, "treaties": treaties, "sanctions": {}, "sanction_month": {},
		"retaliation": {}, "relations": {}, "bonus": {}, "visits": {}}
	var rel: Dictionary = state.world["diplomacy"]["relations"]
	for a in state.country_ids:
		for b in state.country_ids:
			if a < b:
				rel[pair(a, b)] = baseline(state, a, b)
	for id in state.country_ids:
		state.country(id).diplomacy = new_country()


static func new_country() -> Dictionary:
	return {"mods": {}, "refugees": {}, "fled": 0.0, "damage": 0.0, "damage_total": 0.0, "trade_raw": 0.0,
		"trade_fast": 0.0, "trade_slow": 0.0, "adapt": 0.0, "arms": 0.0}


# ---------------------------------------------------------------------------
# Abfragen
# ---------------------------------------------------------------------------

static func in_org(state: GameState, oid: String, cid: String) -> bool:
	return cid in data(state).get("orgs", {}).get(oid, {}).get("members", [])


static func relation(state: GameState, a: String, b: String) -> float:
	if a == b:
		return 100.0
	return float(data(state).get("relations", {}).get(pair(a, b), 0.0))


## Sanktionsstufe, die a gegen b verhängt hat (0 bis 3)
static func sanction(state: GameState, a: String, b: String) -> int:
	return int(data(state).get("sanctions", {}).get(a + ">" + b, 0))


static func has_treaty(state: GameState, a: String, b: String, type: String) -> bool:
	for t in data(state).get("treaties", []):
		if t["type"] == type and ((t["a"] == a and t["b"] == b) or (t["a"] == b and t["b"] == a)):
			return true
	return false


func trade_share(a: String, b: String) -> float:
	return float(defs.diplomacy.get("trade_shares", {}).get(a, {}).get(b, 0.0))


## Grundbeziehung ohne Krisen: Nachbarschaft in Bündnissen und Verträgen
func baseline(state: GameState, a: String, b: String) -> float:
	var v := 15.0
	if in_org(state, "EU", a) and in_org(state, "EU", b):
		v += 30.0
	if in_org(state, "NATO", a) and in_org(state, "NATO", b):
		v += 15.0
	for t in data(state).get("treaties", []):
		if (t["a"] == a and t["b"] == b) or (t["a"] == b and t["b"] == a):
			v += float(defs.diplomacy["treaty_types"].get(t["type"], {}).get("relation", 10.0))
	# Enger Handel verbindet
	v += minf(10.0, (trade_share(a, b) + trade_share(b, a)) * 0.5)
	return v


## Wie stark der Handel von a nach b unterbrochen ist (0 = normal, 1 = ganz). Negativ = mehr Handel (Abkommen).
func trade_block(state: GameState, a: String, b: String) -> float:
	if state.at_war(a, b):
		return 1.0
	var lvl := maxi(sanction(state, a, b), sanction(state, b, a))
	var block := float(defs.diplomacy["sanction_levels"][lvl]["block"])
	if block == 0.0 and has_treaty(state, a, b, "trade"):
		block = -float(defs.diplomacy["treaty_types"]["trade"].get("bonus", 0.08))
	return block


## Veränderung der Exporte durch Krieg, Sanktionen und Abkommen (Anteil, -0.1 = 10 % weniger)
func trade_effect(state: GameState, cid: String) -> float:
	var v := 0.0
	var shares: Dictionary = defs.diplomacy.get("trade_shares", {}).get(cid, {})
	for other in shares:
		if other != cid and state.country(other) != null:
			v -= float(shares[other]) / 100.0 * trade_block(state, cid, other)
	return v


## Wer hat einen laufenden Krieg begonnen?
static func aggressors(state: GameState) -> PackedStringArray:
	var out := PackedStringArray()
	for w in state.wars:
		for a in w["attackers"]:
			if not out.has(a):
				out.append(a)
	return out


func personality(cid: String) -> Dictionary:
	return defs.diplomacy.get("personality", {}).get(cid, {"aggression": 0.1, "trade": 0.6, "intervention": 0.3})


static func refugees_total(c: CountryState) -> float:
	var r := 0.0
	for o in c.diplomacy.get("refugees", {}).values():
		r += float(o[0]) + float(o[1])
	return r


# ---------------------------------------------------------------------------
# Monatlich
# ---------------------------------------------------------------------------

func monthly(state: GameState) -> void:
	if not state.world.has("diplomacy"):
		initialize(state)
	# Für diesen Monat: Weltwirtschaftsleistung und Länder im Krieg (einmal statt je Land)
	var total := 0.0
	for id in state.country_ids:
		total += state.country(id).gdp
	state.world["_total_gdp"] = total
	var fighting := []
	for id in state.country_ids:
		if not state.enemies_of(id).is_empty():
			fighting.append(id)
	state.world["_fighting"] = fighting
	_relations(state)
	_energy(state)
	_refugee_flows(state)
	for id in state.country_ids:
		_economy(state, state.country(id))


func _relations(state: GameState) -> void:
	var d := data(state)
	var rel: Dictionary = d["relations"]
	var bonus: Dictionary = d["bonus"]
	for k in bonus.keys():
		bonus[k] = float(bonus[k]) * 0.96
		if absf(float(bonus[k])) < 0.5:
			bonus.erase(k)
	# Nur Paare rechnen, bei denen sich etwas tut (bei 190 Ländern gäbe es sonst 18.000 Paare je Monat):
	# Staatsbesuche, Sanktionen, neue Verträge, Kriege und Angreifer. Die übrigen stehen auf ihrem Grundwert.
	var active: Dictionary = d.get_or_add("active_pairs", {})
	for k in bonus:
		active[k] = true
	for k in d["sanctions"]:
		var ab := String(k).split(">")
		active[pair(ab[0], ab[1])] = true
	var aggr := aggressors(state)
	var hot := {}
	for w in state.wars:
		for x in w["attackers"] + w["defenders"]:
			hot[x] = true
	for x in hot:
		for y in state.country_ids:
			if x != y:
				active[pair(x, y)] = true
	for k in active.keys():
		var ab := String(k).split("|")
		var a := ab[0]
		var b := ab[1]
		if state.country(a) == null or state.country(b) == null:
			active.erase(k)
			continue
		var target := baseline(state, a, b) + float(bonus.get(k, 0.0))
		if state.at_war(a, b):
			target -= 70.0
		elif state.co_belligerent(a, b):
			target += 15.0
		target -= 12.0 * maxi(sanction(state, a, b), sanction(state, b, a))
		# Angriffskriege kosten Ansehen bei allen, die nicht mitkämpfen
		for x in [a, b]:
			var y: String = b if x == a else a
			if x in aggr and not state.co_belligerent(x, y):
				target -= 20.0 * (0.5 + float(personality(y)["intervention"]))
		target = clampf(target, -100.0, 100.0)
		var cur := float(rel.get(k, target))
		rel[k] = cur + (target - cur) * 0.08
		if absf(float(rel[k]) - target) < 0.3 and not hot.has(a) and not hot.has(b) and not bonus.has(k):
			active.erase(k)


## Paar neu bewerten lassen (z. B. nach einem neuen Vertrag)
static func touch(state: GameState, a: String, b: String) -> void:
	data(state).get_or_add("active_pairs", {})[pair(a, b)] = true


## Ungefährer Anteil an den weltweiten Öl- und Gasexporten (Schätzung nach Energy Institute,
## Statistical Review of World Energy 2024, gerundet). Kriege dieser Länder treiben die Energiepreise besonders.
const ENERGY_EXPORT_SHARE := {
	"RUS": 0.12, "SAU": 0.10, "USA": 0.08, "CAN": 0.06, "QAT": 0.05, "NOR": 0.05, "IRQ": 0.05, "ARE": 0.05,
	"IRN": 0.04, "AUS": 0.04, "KWT": 0.03, "DZA": 0.02, "NGA": 0.02, "KAZ": 0.02, "LBY": 0.01, "VEN": 0.01,
	"AZE": 0.01, "OMN": 0.01, "TKM": 0.01, "AGO": 0.01,
}

## Kriege verteuern Energie (Unsicherheit, zerstörte Leitungen, Lieferstopps). Gewicht: Wirtschaftskraft
## der Kriegsparteien (Wurzel, damit auch regionale Kriege spürbar sind) und ihr Anteil an Energieexporten.
func _energy(state: GameState) -> void:
	if state.wars.is_empty():
		return
	var total := 0.0
	var fighting := 0.0
	var energy := 0.0
	for id in state.country_ids:
		var c := state.country(id)
		total += c.gdp
		if not state.enemies_of(id).is_empty():
			fighting += c.gdp
			energy += float(ENERGY_EXPORT_SHARE.get(id, 0.0))
	var share := fighting / maxf(1.0, total)
	var shock := 0.8 * minf(1.0, 0.9 * sqrt(share) + 1.5 * energy)
	state.world["energy_shock"] = maxf(float(state.world.get("energy_shock", 0.0)), shock)


func _economy(state: GameState, c: CountryState) -> void:
	var d := c.diplomacy
	if d.is_empty():
		d = new_country()
		c.diplomacy = d
	var mods := {}
	var sector := {}
	# --- Handel ---
	var raw := trade_effect(state, c.id)
	if raw < -0.001:
		d["adapt"] = float(d["adapt"]) + (ADAPT_MAX - float(d["adapt"])) * 0.03
	else:
		d["adapt"] = float(d["adapt"]) * 0.9
	var eff := raw * (1.0 - float(d["adapt"])) if raw < 0.0 else raw
	d["trade_raw"] = raw
	d["trade_fast"] = float(d["trade_fast"]) + (eff - float(d["trade_fast"])) * 0.35
	d["trade_slow"] = float(d["trade_slow"]) + (eff - float(d["trade_slow"])) * 0.05
	var fast := float(d["trade_fast"])
	if absf(fast) > 0.0005:
		mods["trade"] = fast * 100.0
		# Fehlende Vorprodukte und Waren: Preise springen, bis neue Lieferanten gefunden sind
		mods["inflation"] = maxf(0.0, float(d["trade_slow"]) - fast) * 25.0
		mods["confidence"] = minf(0.0, fast) * 0.4
		if fast < 0.0:
			for s in defs.sectors:
				sector[String(s["id"]) + "_cap"] = fast * float(s["import_share"]) * 0.6
	# --- Waffenkäufe befreundeter Länder im Krieg ---
	var arms := 0.0
	var total_gdp := float(state.world.get("_total_gdp", 1.0))
	for id in (state.world.get("_fighting", []) if not state.wars.is_empty() else []):
		if id == c.id or state.enemies_of(id).is_empty() or state.at_war(id, c.id):
			continue
		if relation(state, c.id, id) >= 30.0 or state.co_belligerent(c.id, id):
			arms += state.country(id).gdp / maxf(1.0, total_gdp)
	d["arms"] = arms
	if arms > 0.0:
		sector["defense"] = 1.5 * arms
	# --- Krieg ---
	var at_war := not state.enemies_of(c.id).is_empty()
	var occ := float(c.military.get("mods", {}).get("occupied", 0.0))
	var ypot_n := maxf(1.0, c.potential_real * c.price_level)
	if at_war:
		mods["war_cost"] = WAR_COST[clampi(int(c.military.get("mobilization", 0)), 0, 2)]
		# Zerstörung: Luftangriffe treffen das ganze Land, Kämpfe vor allem die besetzten Gebiete
		var frac := 0.0008 + 0.008 * occ
		var dmg := c.capital * frac
		c.capital -= dmg
		d["damage"] = float(d["damage"]) + dmg
		d["damage_total"] = float(d["damage_total"]) + dmg
	# --- Wiederaufbau ---
	if float(d["damage"]) > 0.01 and occ < 0.05:
		var flow := float(d["damage"]) * REBUILD_RATE * (0.4 if at_war else 1.0)
		d["damage"] = float(d["damage"]) - flow
		c.capital += flow * REBUILD_PUBLIC   # öffentlicher Teil: Straßen, Schulen, Netze
		var annual := flow * 12.0 * c.price_level
		mods["rebuild_cost"] = REBUILD_PUBLIC * annual / ypot_n * 100.0
		mods["invest"] = (1.0 - REBUILD_PUBLIC) * annual / maxf(1.0, c.investment) * 100.0
		d["rebuild"] = annual
	else:
		d["rebuild"] = 0.0
	# --- Flüchtlinge im Land ---
	var r_new := 0.0
	var r_all := refugees_total(c)
	for o in d["refugees"].values():
		r_new += float(o[0])
	if r_all > 0.001:
		mods["refugees_cost"] = r_all * 1e6 * REFUGEE_COST * c.price_level / 1e9 / ypot_n * 100.0
		mods["labor"] = -r_new / maxf(0.1, c.population) * 100.0
		mods["rent"] = r_all / maxf(0.1, c.population) * 150.0
	if not sector.is_empty():
		mods["sector"] = sector
	d["mods"] = mods


## Flucht aus Kriegsgebieten, Integration und Rückkehr
func _refugee_flows(state: GameState) -> void:
	for id in state.country_ids:
		var c := state.country(id)
		if c.diplomacy.is_empty():
			c.diplomacy = new_country()
		# Integration und Rückkehr
		var refs: Dictionary = c.diplomacy["refugees"]
		for origin in refs.keys():
			var e: Array = refs[origin]
			var moved := float(e[0]) * INTEGRATION
			e[0] = float(e[0]) - moved
			e[1] = float(e[1]) + moved
			var o := state.country(origin)
			if o != null and state.enemies_of(origin).is_empty():
				var back := float(e[0]) * 0.025 + float(e[1]) * 0.008
				e[0] = float(e[0]) * 0.975
				e[1] = float(e[1]) * 0.992
				o.population += back
				o.diplomacy["fled"] = maxf(0.0, float(o.diplomacy.get("fled", 0.0)) - back)
				c.population -= back
			if float(e[0]) + float(e[1]) < 0.0005:
				refs.erase(origin)
	for id in state.country_ids:
		var c := state.country(id)
		if state.enemies_of(id).is_empty():
			continue
		var occ := float(c.military.get("mods", {}).get("occupied", 0.0))
		var out := c.population * (0.0003 + 0.015 * occ)
		var weights := {}
		var wsum := 0.0
		for other in state.country_ids:
			if other == id or not state.enemies_of(other).is_empty():
				continue
			var o := state.country(other)
			var w := pow(maxf(0.1, o.population), 0.8) * (trade_share(id, other) + trade_share(other, id) + 0.5)
			if in_org(state, "EU", id) and in_org(state, "EU", other):
				w *= 1.5
			weights[other] = w
			wsum += w
		if wsum <= 0.0:
			continue
		c.population -= out
		c.diplomacy["fled"] = float(c.diplomacy.get("fled", 0.0)) + out
		# Gut die Hälfte findet Schutz in den Spielländern, der Rest geht weiter weg (übriges Europa, Übersee)
		for other in weights:
			var part := out * STAY_IN_REGION * float(weights[other]) / wsum
			var o := state.country(other)
			o.population += part
			var refs: Dictionary = o.diplomacy["refugees"]
			if not refs.has(id):
				refs[id] = [0.0, 0.0]
				if part * 12.0 > 0.05:
					state.add_event(other, "Flüchtlinge aus %s kommen nach %s." % [c.name, o.name], 1)
			refs[id][0] = float(refs[id][0]) + part


# ---------------------------------------------------------------------------
# Computerländer
# ---------------------------------------------------------------------------

func ai_commands(state: GameState) -> Array:
	var cmds := []
	if not state.world.has("diplomacy"):
		return cmds
	data(state).merge({"retaliation": {}, "sanction_month": {}})
	_alliance_calls(state, cmds)
	var d := data(state)
	var aggr := aggressors(state)
	var now := state.date.month_index()
	# Mögliche Ziele: Angreifer, wer selbst sanktioniert oder sanktioniert wird (sonst gibt es keinen Anlass)
	var cand := {}
	for a in aggr:
		cand[a] = true
	for k in d["sanctions"]:
		var ab := String(k).split(">")
		cand[ab[0]] = true
		cand[ab[1]] = true
	if cand.is_empty():
		return cmds
	for x in state.country_ids:
		if state.is_player(x):
			continue
		var pers := personality(x)
		for y in cand:
			if y == x or state.at_war(x, y) or state.co_belligerent(x, y):
				continue
			var cur := sanction(state, x, y)
			if now - int(d["sanction_month"].get(x + ">" + y, -99)) < SANCTION_COOLDOWN:
				continue
			var want := 0
			var rel := relation(state, x, y)
			var interv := float(pers["intervention"])
			if y in aggr and rel < 0.0:
				want = 2 if interv >= 0.5 else (1 if interv >= 0.25 else 0)
			# Gegensanktionen (aber keine Gegensanktion auf eine Gegensanktion)
			var retaliation := false
			if sanction(state, y, x) > 0 and not d["retaliation"].get(y + ">" + x, false) \
					and (float(pers["aggression"]) >= 0.1 or rel < -20.0) and want == 0:
				want = 1
				retaliation = true
			# Gemeinsame Handelspolitik: Sanktioniert die Mehrheit der EU, ziehen alle Mitglieder mit
			if in_org(state, "EU", x) and not in_org(state, "EU", y) and _eu_majority(state, y):
				want = maxi(want, 1)
			if in_org(state, "EU", x) and in_org(state, "EU", y):
				want = mini(want, 1)
			# Aufheben, wenn der Grund weggefallen ist
			if want < cur and rel < -25.0 and y in aggr:
				want = cur
			if want != cur:
				cmds.append(SetSanctionCommand.new(x, y, want, retaliation))
	return cmds


func _eu_majority(state: GameState, target: String) -> bool:
	var members: Array = data(state)["orgs"].get("EU", {}).get("members", [])
	var n := 0
	for m in members:
		if sanction(state, m, target) > 0:
			n += 1
	return n * 2 > members.size()


## Beistandspflichten: Wird ein Partner angegriffen, treten Verbündete dem Krieg bei.
## NATO greift nur gegen Angreifer von außen, Beistandspakte immer.
func _alliance_calls(state: GameState, cmds: Array) -> void:
	for w in state.wars:
		if w.get("diplo_checked", false):
			continue
		w["diplo_checked"] = true
		for defender in (w["defenders"] as Array).duplicate():
			for attacker in w["attackers"]:
				for x in state.country_ids:
					if x == defender or x == attacker or state.at_war(x, attacker) or state.co_belligerent(x, defender):
						continue
					var pact := has_treaty(state, x, defender, "alliance")
					var nato := in_org(state, "NATO", x) and in_org(state, "NATO", defender) and not in_org(state, "NATO", attacker)
					if not (pact or nato):
						continue
					if state.is_player(x):
						state.add_event(x, "Beistandsfall: %s wurde von %s angegriffen. Kriegseintritt im Diplomatie-Fenster (F7)." % [
							state.country(defender).name, state.country(attacker).name], 2)
						continue
					var interv := float(personality(x)["intervention"])
					if (pact and interv >= 0.2) or (nato and interv >= 0.5):
						cmds.append(JoinWarCommand.new(x, defender, attacker))
