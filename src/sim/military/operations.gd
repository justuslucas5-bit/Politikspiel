class_name Operations
extends RefCounted
## Militärische Operationen, täglich: Ausbildung, Bewegung, Nachschub, Kampf, Rückzug, Einkesselung,
## Verschanzung, Auffrischung und die Befehle der Armeen (Front halten, Angreifen).
##
## Kampfmodell in Kurzform:
##   Angreifer-Feuerkraft gegen Abwehr des Verteidigers -> Verteidiger verliert Organisation.
##   Verteidiger-Feuerkraft gegen Durchschlagskraft der Angreifer -> Angreifer verliert Organisation.
##   Wer keine Organisation mehr hat, zieht sich zurück. Ohne Rückzugsweg wird die Division vernichtet.
##   Nachschub, Verschanzung, Gelände, Luftüberlegenheit, Generäle und Erfahrung verändern alle Werte.

const ORG_BREAK := 0.08            ## unter dieser Organisation bricht eine Division
const ORG_ATTACK_MIN := 0.55       ## Armeen greifen erst ab dieser Organisation an
const ENTRENCH_MAX := 0.25
const TERRAIN_DEFENSE := {"mountain": 1.5, "urban": 1.35}
const TERRAIN_SPEED := {"mountain": 0.6, "urban": 0.8}
const SEA_SPEED_KM := 300.0
const PLAN_DAYS := 30.0           ## so lange dauert die volle Vorbereitung einer Offensive
const PLAN_DECAY := 0.015          ## Planungsvorteil verbraucht sich im Angriff pro Tag
const PLAN_BONUS := 0.25           ## volle Planung = +25 % Kampfkraft im Angriff
const FORTIFY_EXTRA := 0.2         ## Befestigen: zusätzliche Eingrabung
const HOSTILE_SPEED := 0.4         ## Vormarsch in Feindesland: Gebiet sichern, Brücken gesprengt, Widerstand

var defs: Definitions
var mil: MilitarySystem
var _supply_cache := {}   ## Land -> [Kontroll-Prüfsumme, Versorgungswerte]


func _init(p_defs: Definitions, p_mil: MilitarySystem) -> void:
	defs = p_defs
	mil = p_mil


func daily(state: GameState) -> void:
	if state.units.is_empty():
		return
	if state.wars.is_empty() and not _anything_to_do(state):
		return   # Frieden und alle Truppen ruhen: nichts zu rechnen (Nachschub läuft monatlich)
	_training(state)
	_supply(state)
	if not state.wars.is_empty():
		_army_orders(state)
	_movement(state)
	_combat(state)
	_recover(state)


func _anything_to_do(state: GameState) -> bool:
	for u in state.units.values():
		if int(u["training"]) > 0 or not (u["path"] as Array).is_empty() or int(u["target"]) != -1 \
				or float(u["org"]) < 1.0 or float(u["strength"]) < 1.0 or float(u["entrench"]) < ENTRENCH_MAX - 0.06:
			return true
	return false


## Nachschub im Frieden, einmal im Monat (Übungen verbrauchen Vorräte).
func monthly_peace_supply(state: GameState) -> void:
	for cid in state.country_ids:
		if not state.enemies_of(cid).is_empty():
			continue
		var c := state.country(cid)
		var use := mil.daily_supply_use(state, cid, false) * 30.0
		var st: Dictionary = c.military["stock"]
		var f := 1.0 if use <= 0.0 else clampf(float(st.get("supplies", 0.0)) / use, 0.25, 1.0)
		st["supplies"] = maxf(0.0, float(st.get("supplies", 0.0)) - use)
		for u in state.units.values():
			if u["country"] == cid:
				u["supply"] = f


# ---------------------------------------------------------------------------
# Wege
# ---------------------------------------------------------------------------

## Darf eine Division des Landes cid diese Provinz betreten?
func passable(state: GameState, cid: String, p: int) -> bool:
	var ctrl := state.province_controller[p]
	return ctrl == cid or state.at_war(cid, ctrl)


## Kürzester Weg (Dijkstra) in Tagen; gibt die Provinzfolge ohne Start zurück, leer = kein Weg.
func find_path(state: GameState, u: Dictionary, goal: int) -> Array:
	var start := int(u["province"])
	if start == goal:
		return []
	var cid: String = u["country"]
	var speed := float(mil.division_stats(u)["speed"])
	var dist := {start: 0.0}
	var prev := {}
	var open := [start]
	var can_sea := float(state.country(cid).military["stock"].get("warships", 0.0)) >= 1.0
	while not open.is_empty():
		var best_i := 0
		for i in open.size():
			if dist[open[i]] < dist[open[best_i]]:
				best_i = i
		var cur: int = open[best_i]
		open.remove_at(best_i)
		if cur == goal:
			break
		# Durch feindliche Provinzen nur bis zur ersten (dort wird gekämpft oder besetzt)
		if cur != start and state.province_controller[cur] != cid:
			continue
		for e in defs.graph[cur]:
			var n: int = e[0]
			if not passable(state, cid, n):
				continue
			if e[2] == "sea" and not (can_sea and defs.ports.has(cur) and defs.ports.has(n)):
				continue
			var days: float = float(e[1]) / (SEA_SPEED_KM if e[2] == "sea" else speed * TERRAIN_SPEED.get(defs.terrain.get(n, ""), 1.0))
			var nd: float = dist[cur] + days
			if not dist.has(n) or nd < dist[n]:
				dist[n] = nd
				prev[n] = cur
				if not open.has(n):
					open.append(n)
	if not prev.has(goal):
		return []
	var path := [goal]
	var p: int = prev[goal]
	while p != start:
		path.push_front(p)
		p = prev[p]
	return path


func _edge(a: int, b: int) -> Array:
	for e in defs.graph[a]:
		if e[0] == b:
			return e
	return []


func adjacent(a: int, b: int) -> bool:
	return not _edge(a, b).is_empty()


# ---------------------------------------------------------------------------
# Ausbildung und Nachschub
# ---------------------------------------------------------------------------

func _training(state: GameState) -> void:
	for u in state.units.values():
		if int(u["training"]) > 0:
			u["training"] = int(u["training"]) - 1
			if int(u["training"]) == 0 and state.is_player(u["country"]):
				state.add_event(u["country"], "%s ist einsatzbereit." % u["name"], 0)


## Nachschub: Versorgungsquellen (Hauptstadt, eigene Häfen) versorgen über kontrollierte Provinzen.
func _supply(state: GameState) -> void:
	var by_country := {}
	for u in state.units.values():
		if not by_country.has(u["country"]):
			by_country[u["country"]] = []
		by_country[u["country"]].append(u)
	for cid in by_country:
		var c := state.country(cid)
		var war := not state.enemies_of(cid).is_empty()
		if not war:
			continue   # im Frieden monatlich (monthly_peace_supply)
		var reach := supply_map(state, cid)
		var infra := clampf(0.4 * float(c.stocks.get("infrastructure", 1.0)) + 0.6 * float(c.stocks.get("transport", 1.0)), 0.6, 1.4)
		var demand := {}
		for u in by_country[cid]:
			var p := int(u["province"])
			demand[p] = float(demand.get(p, 0.0)) + float(mil.division_stats(u)["supply"]) * float(u["strength"])
		# Vorrat an Munition und Treibstoff
		var use := mil.daily_supply_use(state, cid, war)
		var stock: Dictionary = c.military["stock"]
		var stock_f := 1.0
		if use > 0.0:
			stock_f = clampf(float(stock.get("supplies", 0.0)) / use, 0.25, 1.0)
			stock["supplies"] = maxf(0.0, float(stock.get("supplies", 0.0)) - use)
		for u in by_country[cid]:
			var p := int(u["province"])
			var cap := 14.0 * float(reach.get(p, 0.0)) * infra
			var r := clampf(cap / maxf(0.01, float(demand[p])), 0.0, 1.0) * stock_f
			if not reach.has(p):
				r = 0.05   # abgeschnitten: eingekesselt oder ohne Verbindung
			u["supply"] = r


## Versorgungswert je Provinz (0 bis 1) für ein Land. Wird nur neu berechnet, wenn sich die Kontrolle ändert.
func supply_map(state: GameState, cid: String) -> Dictionary:
	var key := hash(state.province_controller)
	if _supply_cache.has(cid) and _supply_cache[cid][0] == key:
		return _supply_cache[cid][1]
	var value := _compute_supply_map(state, cid)
	_supply_cache[cid] = [key, value]
	return value


func _compute_supply_map(state: GameState, cid: String) -> Dictionary:
	var c := state.country(cid)
	var sources := {}
	var cap := int(c.military["capital"])
	if state.province_controller[cap] == cid:
		sources[cap] = 1.0
	for p in defs.ports:
		if state.province_owner[p] == cid and state.province_controller[p] == cid:
			sources[p] = maxf(float(sources.get(p, 0.0)), 0.6)
	var gen: Dictionary = {}
	var logistics := 0.0
	for a in c.military["armies"].values():
		logistics = maxf(logistics, float(a["general"]["logistics"]))
	var reach_km := (650.0 + 50.0 * logistics) * maxf(0.5, 1.0 + c.mod("mil_supply"))
	var value := {}
	for s in sources:
		var dist := {s: 0.0}
		var open := [s]
		while not open.is_empty():
			var bi := 0
			for i in open.size():
				if dist[open[i]] < dist[open[bi]]:
					bi = i
			var cur: int = open[bi]
			open.remove_at(bi)
			var v := float(sources[s]) * exp(-float(dist[cur]) / reach_km)
			value[cur] = maxf(float(value.get(cur, 0.0)), v)
			for e in defs.graph[cur]:
				var n: int = e[0]
				if e[2] == "sea" or state.province_controller[n] != cid:
					continue
				var nd: float = dist[cur] + float(e[1])
				if not dist.has(n) or nd < dist[n]:
					dist[n] = nd
					if not open.has(n):
						open.append(n)
	return value


# ---------------------------------------------------------------------------
# Bewegung
# ---------------------------------------------------------------------------

func _movement(state: GameState) -> void:
	for u in state.units.values():
		if int(u["training"]) > 0 or (u["path"] as Array).is_empty() or int(u["target"]) != -1:
			continue
		var next: int = u["path"][0]
		var e := _edge(int(u["province"]), next)
		if e.is_empty() or not passable(state, u["country"], next):
			u["path"] = []
			continue
		# Feind in der nächsten Provinz: aus der Bewegung wird ein Angriff
		if _enemy_units_in(state, u["country"], next) > 0:
			u["target"] = next
			u["path"] = []
			continue
		var speed := float(mil.division_stats(u)["speed"]) * (0.5 + 0.5 * float(u["supply"]))
		var km_per_day: float = SEA_SPEED_KM if e[2] == "sea" else speed * TERRAIN_SPEED.get(defs.terrain.get(next, ""), 1.0)
		if state.province_controller[next] != u["country"]:
			km_per_day *= HOSTILE_SPEED
		u["progress"] = float(u["progress"]) + km_per_day
		u["entrench"] = 0.0
		if float(u["progress"]) >= float(e[1]):
			u["progress"] = 0.0
			u["province"] = next
			(u["path"] as Array).pop_front()
			_enter(state, u, next)


func _enter(state: GameState, u: Dictionary, p: int) -> void:
	var ctrl := state.province_controller[p]
	if ctrl != u["country"] and state.at_war(u["country"], ctrl):
		state.province_controller[p] = u["country"]
		_province_taken(state, p, u["country"], ctrl)


func _province_taken(state: GameState, p: int, by: String, from: String) -> void:
	var name: String = defs.province_names[p]
	if state.is_player(by):
		state.add_event(by, "Unsere Truppen nehmen %s ein." % name, 0)
	elif state.is_player(from):
		state.add_event(from, "%s ist an %s gefallen." % [name, state.country(by).name], 2)


func _enemy_units_in(state: GameState, cid: String, p: int) -> int:
	var n := 0
	for u in state.units.values():
		if int(u["province"]) == p and u["country"] != cid and state.at_war(cid, u["country"]):
			n += 1
	return n


# ---------------------------------------------------------------------------
# Kampf
# ---------------------------------------------------------------------------

func _combat(state: GameState) -> void:
	for u in state.units.values():
		u["combat"] = false
	var battles := {}
	for u in state.units.values():
		var t := int(u["target"])
		if t == -1:
			continue
		var ctrl := state.province_controller[t]
		if not adjacent(int(u["province"]), t) or not (ctrl == u["country"] or state.at_war(u["country"], ctrl)):
			u["target"] = -1
			continue
		if not battles.has(t):
			battles[t] = []
		battles[t].append(u)
	for t in battles:
		_battle(state, t, battles[t])


func _battle(state: GameState, p: int, attackers: Array) -> void:
	var acid: String = attackers[0]["country"]
	var defenders := []
	for u in state.units.values():
		if int(u["province"]) == p and u["country"] != acid and state.at_war(acid, u["country"]):
			defenders.append(u)
	if defenders.is_empty():
		# Niemand verteidigt: die Truppen rücken ein, brauchen dafür aber die normale Marschzeit
		for u in attackers:
			u["target"] = -1
			u["path"] = [p]
		return
	var dcid: String = defenders[0]["country"]
	var air := mil.air_superiority(state, acid, dcid)
	var terrain_def: float = TERRAIN_DEFENSE.get(defs.terrain.get(p, ""), 1.0)
	var h_def := _avg_hardness(defenders)
	var h_att := _avg_hardness(attackers)
	var fire_a := 0.0
	var break_a := 0.0
	for u in attackers:
		var s := mil.division_stats(u)
		var f := _factor(state, u, true) * (1.0 + 0.15 * air)
		fire_a += (s["soft"] * (1.0 - h_def) + s["hard"] * h_def) * f
		break_a += s["breakthrough"] * f
		u["combat"] = true
	var fire_d := 0.0
	var def_d := 0.0
	for u in defenders:
		var s := mil.division_stats(u)
		var f := _factor(state, u, false) * (1.0 - 0.15 * air)
		fire_d += (s["soft"] * (1.0 - h_att) + s["hard"] * h_att) * f
		def_d += s["defense"] * f * (1.0 + float(u["entrench"])) * terrain_def
		u["combat"] = true
	var org_loss_d := clampf(0.052 * pow(fire_a / maxf(1.0, def_d), 0.75), 0.0, 0.35)
	var org_loss_a := clampf(0.044 * pow(fire_d / maxf(1.0, break_a), 0.75) * (1.25 if terrain_def > 1.2 else 1.0), 0.0, 0.35)
	_damage(state, defenders, org_loss_d)
	_damage(state, attackers, org_loss_a)
	for u in attackers + defenders:
		u["xp"] = minf(1.0, float(u["xp"]) + 0.002)
	# Verteidiger gebrochen?
	var broken := true
	for u in defenders:
		if state.units.has(u["id"]) and float(u["org"]) > ORG_BREAK and float(u["strength"]) > 0.1:
			broken = false
	if broken:
		for u in defenders:
			if state.units.has(u["id"]):
				_retreat(state, u, acid)
		_advance(state, p, attackers)
		return
	# Angriff festgefahren?
	var spent := true
	for u in attackers:
		if float(u["org"]) > 0.15:
			spent = false
	if spent:
		for u in attackers:
			u["target"] = -1
		if state.is_player(acid):
			var name: String = defs.province_names[p]
			state.add_event(acid, "Der Angriff auf %s ist festgefahren. Die Truppen brauchen Erholung." % name, 1)


func _factor(state: GameState, u: Dictionary, attacking: bool) -> float:
	var gen := _general(state, u)
	var army := _army_of(state, u)
	var op := 1.0
	if not army.is_empty():
		if attacking:
			op += PLAN_BONUS * float(army.get("plan", 0.0))
		if String(army.get("air", "none")) == "support":
			op += 0.1 if attacking else 0.06
	var skill := float(gen.get("attack" if attacking else "defense", 3))
	return float(u["strength"]) * (0.4 + 0.6 * float(u["org"])) * (0.35 + 0.65 * float(u["supply"])) \
		* (1.0 + 0.05 * (skill - 3.0)) * (1.0 + 0.2 * float(u["xp"])) \
		* maxf(0.6, 1.0 + state.country(u["country"]).mod("mil_quality")) * op


func _general(state: GameState, u: Dictionary) -> Dictionary:
	var a := String(u["army"])
	if a == "":
		return {}
	return state.country(u["country"]).military["armies"].get(a, {}).get("general", {})


func _avg_hardness(units: Array) -> float:
	var h := 0.0
	var n := 0.0
	for u in units:
		var s := mil.division_stats(u)
		h += s["hardness"] * s["count"]
		n += s["count"]
	return h / n if n > 0.0 else 0.0


func _damage(state: GameState, units: Array, org_loss: float) -> void:
	for u in units:
		u["org"] = maxf(0.0, float(u["org"]) - org_loss)
		var before := float(u["strength"])
		u["strength"] = maxf(0.0, before - org_loss * 0.1)
		var men := int(mil.division_stats(u)["men"] * (before - float(u["strength"])))
		var c := state.country(u["country"])
		c.military["losses"] = int(c.military["losses"]) + men


## Rückzug in eine freie eigene Nachbarprovinz; ohne Ausweg wird die Division vernichtet (Kessel).
func _retreat(state: GameState, u: Dictionary, enemy: String) -> void:
	var cid: String = u["country"]
	var from := int(u["province"])
	var best := -1
	var best_score := -INF
	var cap := int(state.country(cid).military["capital"])
	for e in defs.graph[from]:
		var n: int = e[0]
		if e[2] == "sea" or state.province_controller[n] != cid:
			continue
		if _enemy_units_in(state, cid, n) > 0 or _under_attack(state, cid, n):
			continue
		var score: float = -defs.province_center[n].distance_to(defs.province_center[cap])
		if score > best_score:
			best_score = score
			best = n
	if best == -1:
		var name: String = u["name"]
		state.add_event(cid, "%s ist eingekesselt und wurde vernichtet." % name, 2 if state.is_player(cid) else 0)
		if state.is_player(enemy):
			state.add_event(enemy, "Kessel geschlossen: %s (%s) wurde vernichtet." % [name, state.country(cid).name], 1)
		var c := state.country(cid)
		c.military["losses"] = int(c.military["losses"]) + int(mil.division_stats(u)["men"] * float(u["strength"]))
		mil.remove_division(state, int(u["id"]))
		return
	u["province"] = best
	u["path"] = []
	u["target"] = -1
	u["entrench"] = 0.0
	u["org"] = 0.0


func _under_attack(state: GameState, cid: String, p: int) -> bool:
	for u in state.units.values():
		if int(u["target"]) == p and u["country"] != cid:
			return true
	return false


func _advance(state: GameState, p: int, attackers: Array) -> void:
	var ctrl := state.province_controller[p]
	var acid: String = attackers[0]["country"]
	for u in attackers:
		u["target"] = -1
		u["province"] = p
		u["path"] = []
		u["entrench"] = 0.0
		u["org"] = maxf(0.0, float(u["org"]) - 0.05)
	if ctrl != acid:
		state.province_controller[p] = acid
		_province_taken(state, p, acid, ctrl)


# ---------------------------------------------------------------------------
# Erholung, Verschanzung, Auffrischung
# ---------------------------------------------------------------------------

func _recover(state: GameState) -> void:
	for u in state.units.values():
		if int(u["training"]) > 0:
			continue
		var sup := float(u["supply"])
		var c := state.country(u["country"])
		if not u["combat"]:
			# Ausbildung und Übungen: schnellere Erholung, langsam wachsende Erfahrung im Frieden
			u["org"] = minf(1.0, float(u["org"]) + 0.04 * sup * maxf(0.4, 1.0 + c.mod("mil_readiness")))
			u["xp"] = minf(0.25, float(u["xp"]) + 0.0002 * maxf(0.0, 1.0 + c.mod("mil_xp"))) if float(u["xp"]) < 0.25 else u["xp"]
			if (u["path"] as Array).is_empty() and int(u["target"]) == -1:
				var cap := ENTRENCH_MAX + 0.03 * (float(_general(state, u).get("defense", 3)) - 3.0)
				if String(_army_of(state, u).get("order", "")) == "fortify":
					cap += FORTIFY_EXTRA
				u["entrench"] = minf(cap, float(u["entrench"]) + 0.02)
		if sup < 0.25:
			u["strength"] = maxf(0.05, float(u["strength"]) - 0.002)
		elif float(u["strength"]) < 1.0 and not u["combat"]:
			_reinforce(state, u, minf(0.01, 1.0 - float(u["strength"])))


func _reinforce(state: GameState, u: Dictionary, want: float) -> void:
	var c := state.country(u["country"])
	var need := mil.equipment_need(u)
	var stock: Dictionary = c.military["stock"]
	var frac := want
	for e in need:
		var req := float(need[e]) * want
		if req > 0.0:
			frac = minf(frac, want * float(stock.get(e, 0.0)) / req)
	var men := float(mil.division_stats(u)["men"])
	if men > 0.0:
		frac = minf(frac, float(mil.manpower_free(state, c)) / men)
	if frac <= 0.0:
		return
	for e in need:
		stock[e] = float(stock.get(e, 0.0)) - float(need[e]) * frac
	u["strength"] = float(u["strength"]) + frac


# ---------------------------------------------------------------------------
# Armeen: Front halten und angreifen
# ---------------------------------------------------------------------------

## Frontprovinzen einer Armee: eigene Provinzen, die an Feindgebiet grenzen.
func front_provinces(state: GameState, cid: String, enemy: String) -> Array:
	var out := []
	for i in range(1, state.province_controller.size()):
		if state.province_controller[i] != cid:
			continue
		for e in defs.graph[i]:
			if e[2] == "sea":
				continue
			var ctrl := state.province_controller[e[0]]
			if (enemy == "" and state.at_war(cid, ctrl)) or ctrl == enemy:
				out.append(i)
				break
	return out


func _army_orders(state: GameState) -> void:
	for cid in state.country_ids:
		var enemies := state.enemies_of(cid)
		if enemies.is_empty():
			continue
		var c := state.country(cid)
		if not state.is_player(cid):
			_ai_army_setup(state, c, enemies)
		for aid in c.military["armies"]:
			var a: Dictionary = c.military["armies"][aid]
			var order: String = a["order"]
			# Offensive vorbereiten: Planung wächst mit der Zeit (Aufklärung, Bereitstellung, Munition)
			if order == "prepare":
				var log_skill := float(a["general"].get("logistics", 3))
				a["plan"] = minf(1.0, float(a.get("plan", 0.0)) + (1.0 + 0.1 * (log_skill - 3.0)) / PLAN_DAYS)
			elif order == "attack":
				a["plan"] = maxf(0.0, float(a.get("plan", 0.0)) - PLAN_DECAY)
			else:
				a["plan"] = maxf(0.0, float(a.get("plan", 0.0)) - PLAN_DECAY * 2.0)
			if order in ["hold", "fortify", "prepare", "attack"]:
				_run_army(state, c, a)
			elif order == "reserve":
				_run_reserve(state, c, a)


func _ai_army_setup(state: GameState, c: CountryState, enemies: PackedStringArray) -> void:
	var armies: Dictionary = c.military["armies"]
	if armies.is_empty():
		mil.create_army(c, "1. Armee", [])
	var a: Dictionary = armies.values()[0]
	# Alle freien Divisionen in die Armee
	for u in state.units.values():
		if u["country"] == c.id and u["army"] == "" and int(u["training"]) == 0:
			u["army"] = armies.keys()[0]
			a["divisions"].append(u["id"])
	if a["enemy"] == "" or not (a["enemy"] in enemies):
		a["enemy"] = enemies[0]
	var own := _side_power(state, c.id, true)
	var their := _side_power(state, a["enemy"], false)
	var plan := float(a.get("plan", 0.0))
	if a["order"] == "attack" and own > their * 1.1 and plan > 0.05:
		pass
	elif own > their * 1.5:
		a["order"] = "attack" if plan >= 0.7 else "prepare"
	else:
		a["order"] = "hold"
	a["air"] = "support" if mil.air_superiority(state, c.id, a["enemy"]) > 0.0 else "none"
	if a["objective"] == -1 or state.province_controller[int(a["objective"])] == c.id:
		a["objective"] = int(state.country(a["enemy"]).military["capital"])


func _side_power(state: GameState, cid: String, attack: bool) -> float:
	var s := 0.0
	for u in state.units.values():
		if u["country"] == cid and int(u["training"]) == 0:
			var st := mil.division_stats(u)
			s += (st["soft"] + st["breakthrough"] if attack else st["defense"]) * float(u["strength"])
	return s


func _run_army(state: GameState, c: CountryState, a: Dictionary) -> void:
	var divs := []
	for id in a["divisions"]:
		if state.units.has(id) and int(state.units[id]["training"]) == 0:
			var u: Dictionary = state.units[id]
			u["army"] = _army_id(c, a)
			divs.append(u)
	if divs.is_empty():
		return
	var enemy: String = a["enemy"]
	var front := front_provinces(state, c.id, enemy)
	if front.is_empty():
		return
	var objective := int(a["objective"])
	var obj_dist := {}
	if objective > 0:
		obj_dist = _distances_from(objective)
	# Frontabschnitte nach Bedrohung und Nähe zum Angriffsziel sortieren
	var scored := []
	for p in front:
		var threat := 1.0
		for e in defs.graph[p]:
			for u in state.units.values():
				if int(u["province"]) == int(e[0]) and u["country"] != c.id and state.at_war(c.id, u["country"]):
					threat += float(u["strength"])
		var near := -float(obj_dist.get(p, 0.0)) / 400.0 if a["order"] == "attack" else 0.0
		scored.append([threat + near, p])
	scored.sort_custom(func(x, y): return x[0] > y[0])
	# Divisionen verteilen: die nächstgelegene freie Division bekommt den wichtigsten Abschnitt
	var free := divs.duplicate()
	var slot := 0
	while not free.is_empty():
		var p: int = scored[slot % scored.size()][1]
		var best_i := 0
		var best_d := INF
		for i in free.size():
			var d: float = defs.province_center[int(free[i]["province"])].distance_to(defs.province_center[p])
			if d < best_d:
				best_d = d
				best_i = i
		var u: Dictionary = free[best_i]
		free.remove_at(best_i)
		if int(u["province"]) != p and int(u["target"]) == -1 and not u["combat"]:
			if (u["path"] as Array).is_empty() or u["path"].back() != p:
				u["path"] = find_path(state, u, p)
		slot += 1
	if a["order"] != "attack":
		return
	# Angriffe: je Frontprovinz das lohnendste Ziel nebenan
	var by_prov := {}
	for u in divs:
		if (u["path"] as Array).is_empty() and int(u["target"]) == -1 and float(u["org"]) >= ORG_ATTACK_MIN:
			var p := int(u["province"])
			if not by_prov.has(p):
				by_prov[p] = []
			by_prov[p].append(u)
	for p in by_prov:
		var best := -1
		var best_score := -INF
		for e in defs.graph[p]:
			var n: int = e[0]
			if e[2] == "sea":
				continue
			var ctrl := state.province_controller[n]
			if not (ctrl == enemy or (enemy == "" and state.at_war(c.id, ctrl))):
				continue
			var def := _defense_in(state, c.id, n)
			var score := -def - float(obj_dist.get(n, 0.0)) / 50.0
			if score > best_score:
				best_score = score
				best = n
		if best == -1:
			continue
		var power := 0.0
		for u in by_prov[p]:
			var s := mil.division_stats(u)
			power += (s["soft"] + s["breakthrough"]) * float(u["strength"]) * float(u["org"])
		# Eine Division (die beste Verteidigerin) bleibt zurück und hält die Provinz,
		# es sei denn, das Ziel ist unverteidigt oder sie steht allein.
		var attackers: Array = by_prov[p].duplicate()
		var target_def := _defense_in(state, c.id, best)
		# Eine einzelne Division verlässt ihren Abschnitt nur, wenn dahinter keine Gefahr droht
		if attackers.size() == 1:
			var threat := false
			for e in defs.graph[p]:
				if int(e[0]) != best and e[2] != "sea" and _enemy_units_in(state, c.id, int(e[0])) > 0:
					threat = true
			if threat or target_def > 0.0:
				continue
		if attackers.size() > 1 and target_def > 0.0:
			attackers.sort_custom(func(x, y): return float(mil.division_stats(x)["defense"]) > float(mil.division_stats(y)["defense"]))
			attackers.pop_front()
			power = 0.0
			for u in attackers:
				var s := mil.division_stats(u)
				power += (s["soft"] + s["breakthrough"]) * float(u["strength"]) * float(u["org"])
		if power >= 0.8 * target_def:
			for u in attackers:
				u["target"] = best


func _army_id(c: CountryState, a: Dictionary) -> String:
	for k in c.military["armies"]:
		if c.military["armies"][k] == a:
			return k
	return ""


func _defense_in(state: GameState, cid: String, p: int) -> float:
	var d := 0.0
	for u in state.units.values():
		if int(u["province"]) == p and u["country"] != cid and state.at_war(cid, u["country"]):
			d += float(mil.division_stats(u)["defense"]) * float(u["strength"]) * (1.0 + float(u["entrench"])) \
				* (0.4 + 0.6 * float(u["org"])) * float(TERRAIN_DEFENSE.get(defs.terrain.get(p, ""), 1.0))
	return d


## Landentfernung (km) von einer Provinz zu allen anderen (für Angriffsziele).
func _distances_from(src: int) -> Dictionary:
	var dist := {src: 0.0}
	var open := [src]
	while not open.is_empty():
		var bi := 0
		for i in open.size():
			if dist[open[i]] < dist[open[bi]]:
				bi = i
		var cur: int = open[bi]
		open.remove_at(bi)
		for e in defs.graph[cur]:
			var nd: float = dist[cur] + float(e[1])
			if not dist.has(e[0]) or nd < dist[e[0]]:
				dist[e[0]] = nd
				if not open.has(e[0]):
					open.append(e[0])
	return dist


func _army_of(state: GameState, u: Dictionary) -> Dictionary:
	var aid := String(u["army"])
	if aid == "":
		return {}
	return state.country(u["country"]).military["armies"].get(aid, {})


## Reserve: steht in zweiter Linie hinter der Front und greift verlorene eigene Provinzen sofort wieder an.
func _run_reserve(state: GameState, c: CountryState, a: Dictionary) -> void:
	var divs := []
	for id in a["divisions"]:
		if state.units.has(id) and int(state.units[id]["training"]) == 0:
			divs.append(state.units[id])
	if divs.is_empty():
		return
	var front := front_provinces(state, c.id, "")
	var second := []
	for p in front:
		for e in defs.graph[p]:
			var n: int = e[0]
			if e[2] != "sea" and state.province_controller[n] == c.id and not (n in front) and not (n in second):
				second.append(n)
	if second.is_empty():
		second = front
	for u in divs:
		if int(u["target"]) != -1 or u["combat"]:
			continue
		var here := int(u["province"])
		# Gegenangriff: eine benachbarte eigene Provinz ist in Feindeshand
		var counter := -1
		for e in defs.graph[here]:
			var n: int = e[0]
			if e[2] != "sea" and state.province_owner[n] == c.id and state.at_war(c.id, state.province_controller[n]):
				counter = n
				break
		if counter != -1 and float(u["org"]) >= ORG_ATTACK_MIN:
			u["target"] = counter
			u["path"] = []
			continue
		if not (here in second) and (u["path"] as Array).is_empty():
			var best := -1
			var bd := INF
			for p in second:
				var d: float = defs.province_center[here].distance_to(defs.province_center[p])
				if d < bd:
					bd = d
					best = p
			if best != -1:
				u["path"] = find_path(state, u, best)
