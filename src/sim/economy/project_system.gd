class_name ProjectSystem
extends RefCounted
## Bauprojekte (data/economy/projects.json): Windparks, Kraftwerke, Wohnungen, Bahnstrecken, Fabriken ...
## Ein Projekt kostet über die Bauzeit Geld (Staatsausgaben, also Nachfrage für Bau und Industrie)
## und danach laufende Kosten. Fertige Projekte wirken über die vorhandenen Kanäle der Simulation:
## - Strom: eigener Strom ersetzt Strom zum Weltmarktpreis (IndicatorSystem.energy_rel). Wind und Sonne
##   brauchen Netze und Reservekraftwerke, sonst wird der Überschuss abgeregelt.
## - Wohnungen: mehr Wohnungen senken die Mieten (Wirkung "rent").
## - Infrastruktur und Forschung: Produktivität steigt nach Fertigstellung über drei Jahre.
## - Fabriken und Häfen: mehr Branchenleistung (Exporte der Branche).
## - Kliniken, Schulen, Umwelt: Themen und Gruppen der Bevölkerung.
## Alle Werte stehen in c.projects; die Wirkungen in c.projects["mods"] (wie bei Gesetzen und Programmen).

const TWH_PER_BN := 0.11          ## Stromverbrauch je Mrd. € reales BIP (Deutschland 2025 etwa 470 TWh)
const BASE_HEADROOM := 0.10       ## so viel zusätzlicher Wind- und Solarstrom passt ohne neue Netze (Anteil am Verbrauch)
const ELECTRICITY_SHARE := 0.5    ## Anteil von Strom an den Energiekosten (Rest: Heizen, Kraftstoffe)
const DWELLINGS_PER_PERSON := 0.49
const RENT_ELASTICITY := 3.0      ## 1 % mehr Wohnungen senken die Mieten um etwa 3 %
const TFP_MONTHS := 36            ## Produktivitätswirkung baut sich über drei Jahre auf
const REF_POP := 84.0             ## Themen- und Gruppenwirkung bezogen auf ein Land wie Deutschland
const CAPITAL_COST := 2.0         ## politisches Kapital je Baubeschluss
const MAX_ACTIVE := 40

var defs: Definitions


func _init(p_defs: Definitions) -> void:
	defs = p_defs


static func ensure(c: CountryState) -> void:
	if c.projects.is_empty():
		c.projects = {"active": [], "built": {}, "seq": 0, "tfp_pending": [], "mods": {},
			"demand_twh": maxf(1.0, c.gdp_real * TWH_PER_BN), "log": []}


func project(id: String) -> Dictionary:
	for p in defs.projects["projects"]:
		if p["id"] == id:
			return p
	return {}


func allowed(c: CountryState, p: Dictionary) -> bool:
	if String(p.get("requires", "")) == "coast":
		return c.id in (defs.projects["coastal"] as Array)
	return true


## Baukosten in Mrd. € zu heutigen Preisen
func cost_now(c: CountryState, p: Dictionary) -> float:
	return float(p["cost"]) * c.price_level


## Prüft einen Baubeschluss
func can_build(state: GameState, c: CountryState, id: String) -> String:
	var p := project(id)
	if p.is_empty():
		return "Unbekanntes Projekt"
	if not allowed(c, p):
		return "%s braucht eine Küste" % p["name"]
	ensure(c)
	if (c.projects["active"] as Array).size() >= MAX_ACTIVE:
		return "Höchstens %d Baustellen gleichzeitig" % MAX_ACTIVE
	if not FinanceSystem.access_open(c):
		return "Ohne Zugang zu den Finanzmärkten kann der Staat nichts Neues bauen"
	if float(c.politics.get("capital", 100.0)) < CAPITAL_COST:
		return "Zu wenig politisches Kapital (%d nötig)" % int(CAPITAL_COST)
	return ""


func start(state: GameState, c: CountryState, id: String) -> void:
	ensure(c)
	var p := project(id)
	var seq := int(c.projects["seq"]) + 1
	c.projects["seq"] = seq
	(c.projects["active"] as Array).append({"uid": seq, "type": id, "months": int(p["months"]), "left": int(p["months"]),
		"cost": cost_now(c, p), "started": state.date.format_month()})
	if not c.politics.is_empty():
		c.politics["capital"] = maxf(0.0, float(c.politics["capital"]) - CAPITAL_COST)


## Bricht ein Projekt ab. Bisher Ausgegebenes ist verloren.
func cancel(c: CountryState, uid: int) -> void:
	ensure(c)
	var act: Array = c.projects["active"]
	for i in act.size():
		if int(act[i]["uid"]) == uid:
			act.remove_at(i)
			return


## Ausgaben pro Jahr (Mrd. €): Baustellen plus Betrieb fertiger Anlagen
func annual_spending(c: CountryState) -> Dictionary:
	if c.projects.is_empty():
		return {"build": 0.0, "run": 0.0}
	var build := 0.0
	for a in c.projects["active"]:
		build += float(a["cost"]) / float(a["months"]) * 12.0
	var run := 0.0
	var built: Dictionary = c.projects["built"]
	for id in built:
		var p := project(id)
		if not p.is_empty():
			run += float(p.get("opex", 0.0)) * int(built[id]) * c.price_level
	return {"build": build, "run": run}


func monthly(state: GameState, c: CountryState) -> void:
	if c.projects.is_empty():
		return
	var act: Array = c.projects["active"]
	for i in range(act.size() - 1, -1, -1):
		var a: Dictionary = act[i]
		a["left"] = int(a["left"]) - 1
		if int(a["left"]) <= 0:
			act.remove_at(i)
			_complete(state, c, a)
	# Produktivität aus fertiger Infrastruktur kommt schrittweise an
	var pend: Array = c.projects["tfp_pending"]
	for i in range(pend.size() - 1, -1, -1):
		var t: Dictionary = pend[i]
		c.tfp *= pow(1.0 + float(t["level"]) / 100.0, 1.0 / TFP_MONTHS)
		t["months"] = int(t["months"]) - 1
		if int(t["months"]) <= 0:
			pend.remove_at(i)
	c.projects["mods"] = compute_mods(c)
	var e := energy(c)
	c.projects["e_share"] = float(e["share"]) * ELECTRICITY_SHARE
	c.projects["e_lcoe"] = float(e["lcoe"])


func _complete(state: GameState, c: CountryState, a: Dictionary) -> void:
	var id := String(a["type"])
	var p := project(id)
	var built: Dictionary = c.projects["built"]
	built[id] = int(built.get(id, 0)) + 1
	var ret := float(p.get("tfp_return", 0.0))
	if ret > 0.0:
		var gdp0 := maxf(1.0, c.gdp_real)
		(c.projects["tfp_pending"] as Array).append({"level": ret * float(p["cost"]) / gdp0 * 100.0, "months": TFP_MONTHS})
	var log: Array = c.projects["log"]
	log.append({"date": state.date.format_month(), "type": id})
	if log.size() > 20:
		log.pop_front()
	state.add_event(c.id, "Fertig gebaut: %s (%s)." % [p["name"], p["size"]], 0)
	if float(p["cost"]) >= 4.0:
		News.project_done(state, c, String(p["name"]), String(p["size"]))


## Strombilanz der gebauten Anlagen (TWh pro Jahr) und Wirkung auf die Energiekosten
func energy(c: CountryState) -> Dictionary:
	var out := {"variable": 0.0, "firm": 0.0, "integrate": 0.0, "used_variable": 0.0, "share": 0.0, "lcoe": 1.0,
		"demand": 0.0, "factor": 1.0, "curtailed": 0.0}
	if c.projects.is_empty():
		return out
	var demand := maxf(1.0, float(c.projects["demand_twh"]))
	var cost_v := 0.0
	var cost_f := 0.0
	var built: Dictionary = c.projects["built"]
	for id in built:
		var p := project(id)
		var n := int(built[id])
		out["integrate"] = float(out["integrate"]) + float(p.get("integrate", 0.0)) * n
		var twh := float(p.get("twh", 0.0)) * n
		if twh <= 0.0:
			continue
		if p.get("kind", "") == "variable":
			out["variable"] = float(out["variable"]) + twh
			cost_v += twh * float(p["lcoe"])
		else:
			out["firm"] = float(out["firm"]) + twh
			cost_f += twh * float(p["lcoe"])
	var cap := BASE_HEADROOM * demand + float(out["integrate"])
	var var_twh := float(out["variable"])
	var used := minf(var_twh, cap)
	out["used_variable"] = used
	out["curtailed"] = var_twh - used
	var clean := minf(0.9 * demand, used + float(out["firm"]))
	var share := clean / demand
	var lc := 1.0
	if var_twh + float(out["firm"]) > 0.0:
		lc = (cost_v + cost_f) / (var_twh + float(out["firm"]))
		# abgeregelter Strom muss trotzdem bezahlt werden
		if used + float(out["firm"]) > 0.0:
			lc = (cost_v + cost_f) / (used + float(out["firm"]))
	out["demand"] = demand
	out["share"] = share
	out["lcoe"] = lc
	return out


## Energiekosten aus Weltmarkt und eigenem Strom: der Anteil eigener Strom kostet nur die eigenen Erzeugungskosten
static func energy_price(world_price: float, c: CountryState) -> float:
	var s := float(c.projects.get("e_share", 0.0))
	if s <= 0.0:
		return world_price
	return (1.0 - s) * world_price + s * float(c.projects.get("e_lcoe", 1.0))


func compute_mods(c: CountryState) -> Dictionary:
	var m := {"issues": {}, "groups": {}, "sector": {}}
	if c.projects.is_empty():
		return m
	var pop_scale := REF_POP / maxf(1.0, c.population)
	var homes := 0.0
	var built: Dictionary = c.projects["built"]
	for id in built:
		var p := project(id)
		var n := int(built[id])
		homes += float(p.get("homes", 0.0)) * n
		for sub in ["issues", "groups"]:
			var src: Dictionary = p.get(sub, {})
			for k in src:
				var cap := 0.3 if sub == "issues" else 8.0
				m[sub][k] = clampf(float(m[sub].get(k, 0.0)) + float(src[k]) * n * pop_scale, -cap, cap)
		var sec: Dictionary = p.get("sector", {})
		for sid in sec:
			var row: Dictionary = c.sectors.get(sid, {})
			var base := maxf(1.0, float(row.get("exp0", 0.0)))
			m["sector"][sid] = minf(0.5, float(m["sector"].get(sid, 0.0)) + float(sec[sid]) * n / base)
	if homes > 0.0:
		var dwellings := c.population * 1e6 * DWELLINGS_PER_PERSON
		m["rent"] = -RENT_ELASTICITY * homes / dwellings * 100.0
	# eigener Strom senkt Kosten der Industrie etwas über die Energiekosten (siehe energy_rel); hier nur Umwelt
	return m
