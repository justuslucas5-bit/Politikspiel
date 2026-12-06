class_name MilitarySystem
extends RefCounted
## Militär: Divisionen, Vorlagen, Ausrüstungslager, Rüstungsproduktion, Personal, Mobilisierung,
## Kriege, Besetzung, Kapitulation und die Rückwirkung auf Wirtschaft und Bevölkerung.
## Bewegung, Nachschub und Kampf rechnet Operations (operations.gd), täglich.
##
## Zustand:
##   GameState.units                Divisionen (ID -> Dictionary)
##   GameState.province_controller  wer eine Provinz kontrolliert
##   GameState.wars                 laufende Kriege
##   CountryState.military          Lager, Produktion, Vorlagen, Armeen, Wirkungen ("mods")

const MOBILIZATION := [
	{"name": "Friedensstand", "manpower": 1.0, "industry": 1.0, "approval": 0.0},
	{"name": "Teilmobilmachung", "manpower": 2.5, "industry": 1.5, "approval": -3.0},
	{"name": "Generalmobilmachung", "manpower": 6.0, "industry": 2.5, "approval": -8.0},
]
## Anteil der Bevölkerung, der ohne Mobilmachung für das Militär verfügbar ist, je Stufe des Wehrpflicht-Gesetzes
const MANPOWER_SHARE := [0.004, 0.007, 0.02]
## Wie stark eine Branche unter Einberufungen leidet (1 = Durchschnitt), siehe _update_mods
const DRAFT_WEIGHT := {"construction": 1.6, "logistics": 1.3, "mining": 1.4, "agriculture": 1.0, "steel": 1.2,
	"automotive": 1.1, "machinery": 1.1, "energy": 0.9, "it": 0.7, "trade_services": 0.6, "tourism": 0.8}
const PROCUREMENT_SHARE := 0.28     ## Anteil des Verteidigungshaushalts für Beschaffung (Rest: Personal, Betrieb)
const TRAINING_DAYS := 90
const PEACE_SUPPLY_USE := 0.12      ## im Frieden verbrauchen Übungen nur einen Teil der Kriegsversorgung
const DEFAULT_LINES := {"small_arms": 2.0, "trucks": 1.0, "ifv": 1.5, "tanks": 1.5, "artillery": 1.0,
	"air_defense": 0.6, "fighters": 2.0, "transport_aircraft": 0.2, "warships": 1.2, "supplies": 3.0}

var defs: Definitions
var ops: Operations
var _unit_index := {}   ## nur während des Monatslaufs: Land -> Divisionen
var _terr_index := {}   ## nur während des Monatslaufs: Land -> Gebietswerte
var _stats_cache := {}   ## Zusammensetzung -> Kampfwerte (wird oft gebraucht, ändert sich selten)


func _init(p_defs: Definitions) -> void:
	defs = p_defs
	ops = Operations.new(p_defs, self)


# ---------------------------------------------------------------------------
# Start
# ---------------------------------------------------------------------------

func initialize(state: GameState) -> void:
	state.province_controller = state.province_owner.duplicate()
	state.units = {}
	state.wars = []
	state.next_unit_id = 1
	# Wirtschaftsgewicht je Provinz (Anteil am Startpotenzial nach Fläche), für Gebietsverluste
	var area := {}
	for p in defs.map["provinces"]:
		area[p["country"]] = float(area.get(p["country"], 0.0)) + float(p["area_km2"])
	var weights := {}
	for p in defs.map["provinces"]:
		var c := state.country(String(p["country"]))
		weights[str(p["id"])] = c.potential_real * float(p["area_km2"]) / float(area[p["country"]])
	state.world["province_weight"] = weights
	for id in state.country_ids:
		_init_country(state, state.country(id))
	state.world["military_ready"] = true


func _init_country(state: GameState, c: CountryState) -> void:
	var f: Dictionary = defs.forces[c.id]
	var m := {}
	var templates := {}
	for t in defs.templates:
		templates[t["id"]] = {"name": t["name"], "battalions": (t["battalions"] as Dictionary).duplicate()}
	m["templates"] = templates
	m["stock"] = {}
	for e in defs.equipment:
		m["stock"][e["id"]] = 0.0
	m["lines"] = DEFAULT_LINES.duplicate()
	m["progress"] = {}
	m["procurement_share"] = PROCUREMENT_SHARE
	m["mobilization"] = 0
	m["capital"] = int(f["capital"])
	m["armies"] = {}
	m["losses"] = 0
	m["mods"] = {}
	m["war_months"] = 0
	m["rally"] = 0.0
	c.military = m
	# Startdivisionen, verteilt auf die Provinzen des Landes (Hauptstadt zuerst)
	var provinces := _own_provinces(state, c.id)
	provinces.sort_custom(func(a, b): return a == m["capital"] and b != m["capital"])
	var idx := 0
	var army_divs := []
	for tid in f["divisions"]:
		for i in int(f["divisions"][tid]):
			var u := create_division(state, c, tid, provinces[idx % provinces.size()])
			u["training"] = 0
			army_divs.append(u["id"])
			idx += 1
	# Lager: Ausrüstung der Divisionen ist "in der Truppe"; zusätzlich Reserve im Lager
	var need := equipment_need_all(state, c.id)
	for e in need:
		m["stock"][e] = float(need[e]) * float(f["reserve_factor"])
	m["stock"]["fighters"] = float(f["fighters"])
	m["stock"]["warships"] = float(f["warships"])
	m["stock"]["transport_aircraft"] = float(f["transport_aircraft"])
	m["stock"]["supplies"] = daily_supply_use(state, c.id, true) * 120.0
	var cap := procurement_budget(c)
	m["industry"] = cap * 1.2
	create_army(c, "1. Armee", army_divs)


func _own_provinces(state: GameState, cid: String) -> Array:
	var out := []
	for i in range(1, state.province_owner.size()):
		if state.province_owner[i] == cid:
			out.append(i)
	return out


# ---------------------------------------------------------------------------
# Divisionen und Armeen
# ---------------------------------------------------------------------------

func create_division(state: GameState, c: CountryState, template_id: String, province: int) -> Dictionary:
	var t: Dictionary = c.military["templates"][template_id]
	var id := state.next_unit_id
	state.next_unit_id += 1
	var count := 1
	for u in units_of(state, c.id):
		if u["template"] == template_id:
			count += 1
	var u := {
		"id": id, "country": c.id, "template": template_id, "name": "%d. %s" % [count, t["name"]],
		"battalions": (t["battalions"] as Dictionary).duplicate(), "province": province,
		"strength": 1.0, "org": 1.0, "xp": 0.0, "entrench": 0.0, "path": [], "progress": 0.0,
		"target": -1, "army": "", "training": TRAINING_DAYS, "supply": 1.0, "combat": false,
	}
	state.units[id] = u
	if not _unit_index.is_empty():
		if not _unit_index.has(c.id):
			_unit_index[c.id] = []
		_unit_index[c.id].append(u)
	return u


func create_army(c: CountryState, name: String, divisions: Array) -> String:
	var armies: Dictionary = c.military["armies"]
	var n := armies.size() + 1
	var aid := "A%d" % n
	while armies.has(aid):
		n += 1
		aid = "A%d" % n
	var lang: String = defs.politics[c.id]["names"]
	var nm: Dictionary = defs.names.get(lang, defs.names["de"])
	var h := absi(hash([c.id, aid]))
	armies[aid] = {
		"name": name, "divisions": divisions.duplicate(), "order": "none", "enemy": "", "objective": -1, "plan": 0.0, "air": "none",
		"general": {"name": "%s %s" % [nm["first"][h % nm["first"].size()], nm["last"][(h / 7) % nm["last"].size()]],
			"attack": 1 + h % 5, "defense": 1 + (h / 5) % 5, "logistics": 1 + (h / 25) % 5},
	}
	return aid


## Kampfwerte einer Division (bei voller Stärke); Stärke, Organisation usw. kommen im Kampf dazu.
func division_stats(u: Dictionary) -> Dictionary:
	var key := str(u["battalions"])
	if _stats_cache.has(key):
		return _stats_cache[key]
	var s := {"men": 0, "soft": 0.0, "hard": 0.0, "defense": 0.0, "breakthrough": 0.0, "hardness": 0.0,
		"org": 0.0, "speed": 1000.0, "supply": 0.0, "air": 0.0, "count": 0}
	var bats: Dictionary = u["battalions"]
	for b in bats:
		var n := int(bats[b])
		var d: Dictionary = defs.battalions[b]
		s["men"] += int(d["men"]) * n
		for k in ["soft", "hard", "defense", "breakthrough", "supply", "air"]:
			s[k] += float(d[k]) * n
		s["hardness"] += float(d["hardness"]) * n
		s["org"] += float(d["org"]) * n
		s["speed"] = minf(s["speed"], float(d["speed"]))
		s["count"] += n
	if s["count"] > 0:
		s["hardness"] /= s["count"]
		s["org"] /= s["count"]
	_stats_cache[key] = s
	return s


func equipment_need(u_or_template: Dictionary) -> Dictionary:
	var need := {}
	var bats: Dictionary = u_or_template["battalions"]
	for b in bats:
		var eq: Dictionary = defs.battalions[b]["equipment"]
		for e in eq:
			need[e] = float(need.get(e, 0.0)) + float(eq[e]) * int(bats[b])
	return need


func equipment_need_all(state: GameState, cid: String) -> Dictionary:
	var need := {}
	for u in units_of(state, cid):
		var n := equipment_need(u)
		for e in n:
			need[e] = float(need.get(e, 0.0)) + n[e]
	return need


func daily_supply_use(state: GameState, cid: String, war: bool) -> float:
	var s := 0.0
	for u in units_of(state, cid):
		if int(u["training"]) == 0:
			s += float(division_stats(u)["supply"]) * float(u["strength"])
	return s * (1.0 if war else PEACE_SUPPLY_USE)


func men_in_service(state: GameState, cid: String) -> int:
	var men := 0
	for u in units_of(state, cid):
		men += int(division_stats(u)["men"] * float(u["strength"]))
	return men


func manpower_pool(state: GameState, c: CountryState) -> int:
	var law := int(c.politics.get("laws", {}).get("conscription", 1)) if not c.politics.is_empty() else 1
	var mob: Dictionary = MOBILIZATION[int(c.military["mobilization"])]
	# Mehr Geld für Personal und Sold (Unterposten der Verteidigung) vergrößert das Personal
	return int(c.population * 1e6 * MANPOWER_SHARE[clampi(law, 0, 2)] * float(mob["manpower"]) * maxf(0.3, 1.0 + c.mod("mil_manpower") / 100.0))


func manpower_free(state: GameState, c: CountryState) -> int:
	return maxi(0, manpower_pool(state, c) - men_in_service(state, c.id))


## Monatliches Beschaffungsbudget in Millionen Euro.
func procurement_budget(c: CountryState) -> float:
	var share := float(c.programs.get("defense", {}).get("procurement", c.military.get("procurement_share", PROCUREMENT_SHARE)))
	return float(c.spending.get("defense", 0.0)) * 1000.0 / 12.0 * share


## Fehlende Ausrüstung, um eine neue Division einer Vorlage aufzustellen ("" = alles da).
func recruit_problem(state: GameState, c: CountryState, template_id: String) -> String:
	if not c.military["templates"].has(template_id):
		return "Unbekannte Vorlage"
	var t: Dictionary = c.military["templates"][template_id]
	var men := int(division_stats(t)["men"])
	if manpower_free(state, c) < men:
		return "Zu wenig Personal (%s nötig, %s frei). Wehrpflicht oder Mobilmachung erhöhen das Personal." % [
			_k(men), _k(manpower_free(state, c))]
	var need := equipment_need(t)
	var stock: Dictionary = c.military["stock"]
	for e in need:
		if float(stock.get(e, 0.0)) < float(need[e]) * 0.999:
			return "Zu wenig %s im Lager (%d von %d)" % [defs.equipment_index[e]["name"], int(stock.get(e, 0.0)), int(need[e])]
	return ""


func recruit(state: GameState, c: CountryState, template_id: String) -> Dictionary:
	var t: Dictionary = c.military["templates"][template_id]
	var need := equipment_need(t)
	for e in need:
		c.military["stock"][e] = float(c.military["stock"][e]) - float(need[e])
	return create_division(state, c, template_id, int(c.military["capital"]))


func _k(n: int) -> String:
	return "%d.%03d" % [n / 1000, n % 1000] if n >= 1000 else str(n)


# ---------------------------------------------------------------------------
# Täglich und monatlich
# ---------------------------------------------------------------------------

func daily(state: GameState) -> void:
	ops.daily(state)


func monthly(state: GameState) -> void:
	# Einheiten nach Land einmal vorsortieren (bei ~190 Ländern sonst Länder × Einheiten Schleifen)
	_build_unit_index(state)
	ops.monthly_peace_supply(state)
	for id in state.country_ids:
		var c := state.country(id)
		_production(state, c)
		_supplies_and_reinforcement_budget(state, c)
	_capitulations(state)
	_build_unit_index(state)   # Kapitulationen lösen Divisionen auf
	_terr_index = _territory_stats(state)
	for id in state.country_ids:
		_ai_war_effort(state, state.country(id))
		_update_mods(state, state.country(id))
	_unit_index = {}
	_terr_index = {}


func _build_unit_index(state: GameState) -> void:
	_unit_index = {"": []}   # nie leer, solange der Monatslauf aktiv ist
	for u in state.units.values():
		var cid: String = u["country"]
		if not _unit_index.has(cid):
			_unit_index[cid] = []
		_unit_index[cid].append(u)


## Divisionen eines Landes (im Monatslauf aus dem Index, sonst durch Suchen).
func units_of(state: GameState, cid: String) -> Array:
	if not _unit_index.is_empty():
		return _unit_index.get(cid, [])
	var out: Array = []
	for u in state.units.values():
		if u["country"] == cid:
			out.append(u)
	return out


## Ein Durchgang über alle Provinzen: [Gebiet gesamt, besetzt, Startgebiet, heutiges Gebiet] je Land.
func _territory_stats(state: GameState) -> Dictionary:
	var weights: Dictionary = state.world.get("province_weight", {})
	var out := {}
	for p in defs.map["provinces"]:
		var i := int(p["id"])
		var w := float(weights.get(str(i), 1.0))
		var w0 := float(weights.get(str(p["id"]), 0.0))   # wie territory_factor (Schlüssel aus JSON-Zahl)
		var owner := state.province_owner[i]
		var orig: String = p["country"]
		if not out.has(owner):
			out[owner] = [0.0, 0.0, 0.0, 0.0]
		if not out.has(orig):
			out[orig] = [0.0, 0.0, 0.0, 0.0]
		var o: Array = out[owner]
		o[0] += w
		if state.province_controller[i] != owner:
			o[1] += w
		o[3] += w0
		out[orig][2] += w0
	return out


func _production(_state: GameState, c: CountryState) -> void:
	var m := c.military
	var budget := procurement_budget(c)
	var mob: Dictionary = MOBILIZATION[int(m["mobilization"])]
	var capacity := float(m["industry"]) * float(mob["industry"])
	# Was über die eigene Rüstungsindustrie hinausgeht, wird teuer im Ausland gekauft
	var effective := minf(budget, capacity) + maxf(0.0, budget - capacity) * 0.5
	if budget > capacity:
		m["industry"] = float(m["industry"]) * 1.012   # neue Fabriken entstehen langsam
	m["last_budget"] = budget
	m["last_capacity"] = capacity
	var lines: Dictionary = m["lines"]
	var wsum := 0.0
	for e in lines:
		wsum += maxf(0.0, float(lines[e]))
	if wsum <= 0.0:
		return
	var out := {}
	for e in lines:
		var money := effective * maxf(0.0, float(lines[e])) / wsum
		var n := money / float(defs.equipment_index[e]["cost_m"])
		m["stock"][e] = float(m["stock"].get(e, 0.0)) + n
		out[e] = n
	m["last_output"] = out


func _supplies_and_reinforcement_budget(_state: GameState, _c: CountryState) -> void:
	pass  # Nachschub wird täglich in Operations verbraucht


## Länder, die ihre Hauptstadt und mehr als die Hälfte ihres Wirtschaftsgewichts verloren haben, kapitulieren.
func _capitulations(state: GameState) -> void:
	for w in state.wars.duplicate():
		for side in ["attackers", "defenders"]:
			for cid in w[side]:
				var c := state.country(cid)
				if c == null:
					continue
				var cap := int(c.military["capital"])
				if state.province_controller[cap] == cid:
					continue
				if occupied_share(state, cid) < 0.5:
					continue
				var winner := state.province_controller[cap]
				capitulate(state, cid, winner)
				return


func capitulate(state: GameState, loser: String, winner: String) -> void:
	# Besetzte Gebiete gehen an den Besetzer über
	for i in range(1, state.province_owner.size()):
		if state.province_owner[i] == loser and state.province_controller[i] != loser:
			state.province_owner[i] = state.province_controller[i]
	# Divisionen des Verlierers werden aufgelöst
	for id in state.units.keys():
		if state.units[id]["country"] == loser:
			remove_division(state, id)
	end_wars_between(state, loser, winner)
	state.add_event(loser, "%s kapituliert vor %s. Die besetzten Gebiete fallen an den Sieger." % [
		state.country(loser).name, state.country(winner).name], 2)
	if state.is_player(winner):
		state.add_event(winner, "Sieg: %s hat kapituliert." % state.country(loser).name, 1)


func end_wars_between(state: GameState, a: String, b: String) -> void:
	if state.at_war(a, b):
		News.peace(state, state.country(a), state.country(b).name)
		News.peace(state, state.country(b), state.country(a).name)
	var keep := []
	for w in state.wars:
		var ab: bool = (a in w["attackers"] and b in w["defenders"]) or (b in w["attackers"] and a in w["defenders"])
		if not ab:
			keep.append(w)
	state.wars = keep
	# Wer nicht mehr im Krieg ist, gibt besetzte Gebiete zurück (Besitzer bleibt)
	for i in range(1, state.province_controller.size()):
		var ctrl := state.province_controller[i]
		var own := state.province_owner[i]
		if ctrl != own and not state.at_war(ctrl, own):
			state.province_controller[i] = own
	# Truppen auf fremdem Boden ziehen sich in die Heimat zurück
	for u in state.units.values():
		var p := int(u["province"])
		if state.province_controller[p] != u["country"]:
			u["province"] = int(state.country(u["country"]).military["capital"])
			u["path"] = []
			u["target"] = -1


func remove_division(state: GameState, id: int) -> void:
	var u: Dictionary = state.units[id]
	var c := state.country(u["country"])
	for a in c.military["armies"].values():
		(a["divisions"] as Array).erase(id)
	state.units.erase(id)


func declare_war(state: GameState, attacker: String, defender: String) -> void:
	state.wars.append({"attackers": [attacker], "defenders": [defender], "start": state.date.format_long(),
		"start_month": state.date.month_index()})
	var a := state.country(attacker)
	var d := state.country(defender)
	a.military["rally"] = -8.0       # Angriffskriege sind in Demokratien unbeliebt
	d.military["rally"] = 6.0        # Verteidiger rücken zusammen
	state.add_event(attacker, "%s erklärt %s den Krieg." % [a.name, d.name], 2)
	News.war(state, a, d.name, true)
	News.war(state, d, a.name, false)
	if not state.is_player(attacker):
		state.add_event(defender, "%s erklärt %s den Krieg!" % [a.name, d.name], 2)


## Anteil des Wirtschaftsgewichts eines Landes, der vom Feind besetzt ist (0 bis 1).
func occupied_share(state: GameState, cid: String) -> float:
	var weights: Dictionary = state.world.get("province_weight", {})
	var total := 0.0
	var occ := 0.0
	for i in range(1, state.province_owner.size()):
		if state.province_owner[i] != cid:
			continue
		var w := float(weights.get(str(i), 1.0))
		total += w
		if state.province_controller[i] != cid:
			occ += w
	return occ / total if total > 0.0 else 0.0


## Gebietsfaktor: heutiges Gebiet (inkl. Eroberungen) im Verhältnis zum Startgebiet, nach Wirtschaftsgewicht.
func territory_factor(state: GameState, cid: String) -> float:
	var weights: Dictionary = state.world.get("province_weight", {})
	var start := 0.0
	var now := 0.0
	for p in defs.map["provinces"]:
		var w := float(weights.get(str(p["id"]), 0.0))
		if p["country"] == cid:
			start += w
		if state.province_owner[int(p["id"])] == cid:
			now += w
	return now / start if start > 0.0 else 1.0


## Computerländer im Krieg: mobilisieren, mehr Munition produzieren, neue Divisionen aufstellen.
func _ai_war_effort(state: GameState, c: CountryState) -> void:
	if state.is_player(c.id):
		return
	var m := c.military
	if state.enemies_of(c.id).is_empty():
		if int(m["mobilization"]) > 0 and int(m["war_months"]) == 0:
			m["mobilization"] = 0
		return
	if int(m["mobilization"]) < 1:
		m["mobilization"] = 1
		state.add_event(c.id, "%s ordnet die Teilmobilmachung an." % c.name, 1)
	m["lines"]["supplies"] = maxf(float(m["lines"]["supplies"]), 5.0)
	for tid in ["mech_div", "infantry_div"]:
		if recruit_problem(state, c, tid) == "":
			recruit(state, c, tid)
			return


## Rückwirkung auf Wirtschaft und Bevölkerung (CountryState.military["mods"])
func _update_mods(state: GameState, c: CountryState) -> void:
	var m := c.military
	var mods := {}
	var at_war := not state.enemies_of(c.id).is_empty()
	m["war_months"] = int(m["war_months"]) + 1 if at_war else maxi(0, int(m["war_months"]) - 2)
	# Soldaten fehlen am Arbeitsmarkt (über den Friedensumfang hinaus)
	var labor_force := c.population * 1e6 * 0.5
	var men := float(men_in_service(state, c.id))
	var base_men := float(m.get("base_men", men))
	if not m.has("base_men"):
		m["base_men"] = men
	# Mobilmachung ruft Reservisten ein, auch bevor neue Divisionen aufgestellt sind
	var mob_now: Dictionary = MOBILIZATION[int(m["mobilization"])]
	var law := int(c.politics.get("laws", {}).get("conscription", 1)) if not c.politics.is_empty() else 1
	var reservists: float = c.population * 1e6 * MANPOWER_SHARE[clampi(law, 0, 2)] * (float(mob_now["manpower"]) - 1.0) * 0.35
	var drafted := maxf(maxf(0.0, men - base_men), reservists) / labor_force
	m["drafted"] = drafted * labor_force
	mods["labor"] = -drafted * 100.0
	# Eingezogen werden vor allem junge Männer: Bau, Logistik, Industrie und Landwirtschaft verlieren
	# überdurchschnittlich viele Fachkräfte und können weniger liefern
	if drafted > 0.0005:
		var caps := {}
		for sid in DRAFT_WEIGHT:
			caps[sid + "_cap"] = -minf(0.35, float(DRAFT_WEIGHT[sid]) * drafted * 2.0)
		mods["sector"] = caps
	# Besetzte und verlorene Gebiete
	if _terr_index.has(c.id):
		var t: Array = _terr_index[c.id]
		mods["occupied"] = t[1] / t[0] if t[0] > 0.0 else 0.0
		mods["territory"] = (t[3] / t[2] if t[2] > 0.0 else 1.0) - 1.0
	else:
		mods["occupied"] = occupied_share(state, c.id)
		mods["territory"] = territory_factor(state, c.id) - 1.0
	if at_war:
		mods["confidence"] = -0.06 - 0.1 * float(mods["occupied"])
		mods["invest"] = -4.0
	# Stimmung: Mobilmachung, Kriegsmüdigkeit, Zusammenrücken zu Kriegsbeginn
	var mob: Dictionary = MOBILIZATION[int(m["mobilization"])]
	var approval := float(mob["approval"]) * (0.4 if at_war else 1.0)
	approval -= minf(10.0, 0.4 * float(m["war_months"]))
	approval += float(m["rally"])
	approval -= minf(8.0, float(m["losses"]) / 8000.0)
	m["rally"] = float(m["rally"]) * 0.85
	mods["approval"] = approval
	m["mods"] = mods
	c.push_history("divisions", float(_count_divisions(state, c.id)))


func _count_divisions(state: GameState, cid: String) -> int:
	return units_of(state, cid).size()


## Luftüberlegenheit von a gegenüber b: -1 (Gegner beherrscht den Luftraum) bis +1.
func air_superiority(state: GameState, a: String, b: String) -> float:
	# Flugzeuge in Bodenunterstützung fehlen im Kampf um die Lufthoheit
	var fa := float(state.country(a).military["stock"].get("fighters", 0.0)) * _air_available(state.country(a))
	var fb := float(state.country(b).military["stock"].get("fighters", 0.0)) * _air_available(state.country(b))
	# Flugabwehr in den Divisionen schwächt gegnerische Flugzeuge
	if fa + fb <= 0.0:
		return 0.0
	return clampf((fa - fb) / (fa + fb), -1.0, 1.0)


func _air_available(c: CountryState) -> float:
	var n := 0
	for a in c.military.get("armies", {}).values():
		if String(a.get("air", "none")) == "support":
			n += 1
	return maxf(0.4, 1.0 - 0.15 * n)
