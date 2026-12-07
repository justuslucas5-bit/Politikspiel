class_name CabinetTalk
extends RefCounted
## Minister melden sich zu Wort: Eine Ministerin oder ein Minister spricht den Regierungschef direkt an
## („Herr Bundeskanzler, …“) und lobt oder kritisiert eine konkrete Entscheidung und ihre Folgen, mit
## echten Zahlen aus der Simulation. Kritik gibt es nur, wenn ein Bereich kritisch wird; Lob, wenn eine
## Entscheidung sichtbar wirkt (Wohnungsbau, Windparks, sinkende Arbeitslosigkeit …).
##
## Außerdem führt dieses System die Regierungskrise: Bleiben Schulden, Defizit, Lebensqualität oder
## Zustimmung lange im roten Bereich, wächst der Druck in der Koalition. Erst warnen Parteifreunde,
## dann droht ein Misstrauensvotum, am Ende wird der Regierungschef gestürzt (Spielende).
##
## Läuft einmal im Monat (nach der Politik), nur für das Spielerland. Zustand in state.world["cabinet_talk"],
## Meldungen in state.world["cabinet_queue"] (die Oberfläche CabinetDialog zeigt sie).

const MIN_GAP_DAYS := 45          ## so lange mindestens zwischen zwei normalen Meldungen
const URGENT_GAP_DAYS := 20       ## Warnungen vor dem Sturz dürfen öfter kommen
const TOPIC_COOLDOWN := 7         ## Monate, bevor dasselbe Thema wiederkommt
const LAW_GAP_MONTHS := 2         ## höchstens alle zwei Monate eine Reaktion auf ein Gesetz
const LAW_COOLDOWN := 18          ## dasselbe Gesetz frühestens nach anderthalb Jahren wieder
const START_DELAY := 3            ## in den ersten Monaten nach Amtsantritt keine Meldungen
const MAX_QUEUE := 2
const CRISIS_WARN_1 := 30.0
const CRISIS_WARN_2 := 55.0
const CRISIS_WARN_3 := 78.0       ## „Die Leute sind auf den Straßen“: kurz vor dem Sturz
const CRISIS_FALL := 100.0

## Porträts (assets/images/ministers). Zu jedem Porträt gehört eine feste Stimme mit demselben Namen
## (NewsVoice.VOICES): 8 Gesichter, 8 Stimmen.
const PORTRAITS_F := ["w1", "w2", "w3", "w4"]
const PORTRAITS_M := ["m1", "m2", "m3", "m4"]
## Reihenfolge, in der die Ressorts Gesichter bekommen: so haben die wichtigsten Minister je ein eigenes
## Gesicht und eine eigene Stimme (der Finanzminister die Stimme, die Lucas am besten gefiel).
const FACE_ORDER := ["finance", "economy", "interior", "labor", "health", "environment", "foreign", "transport", "education", "defense"]


# ---------------------------------------------------------------------------
# Personen
# ---------------------------------------------------------------------------

## Ist der Vorname weiblich? (In data/politics/names.json stehen Frauen- und Männernamen abwechselnd.)
static func is_female(defs: Definitions, c: CountryState, full_name: String) -> bool:
	var lang := String(defs.politics.get(c.id, {}).get("names", "de"))
	var first: Array = defs.names.get(lang, defs.names["de"])["first"]
	var i := first.find(full_name.get_slice(" ", 0))
	if i < 0:
		for l in defs.names:
			i = (defs.names[l]["first"] as Array).find(full_name.get_slice(" ", 0))
			if i >= 0:
				break
	return i >= 0 and i % 2 == 0


## Wer spricht: Name, Amt, Partei, Porträt, Stimme
static func speaker(state: GameState, defs: Definitions, c: CountryState, ministry: String) -> Dictionary:
	var p := c.politics
	var mi: Dictionary = p.get("cabinet", {}).get(ministry, {})
	var name := String(mi.get("name", ""))
	var party := String(mi.get("party", ""))
	if name == "":
		name = "Anna Becker"
	var female := is_female(defs, c, name)
	var office := _office(c, ministry, female)
	var face := _face(defs, c, ministry, name, female)
	return {
		"name": name, "female": female, "office": office, "ministry": ministry,
		"party": PoliticsSystem.party_name(c, party) if party != "" else "",
		"portrait": face, "voice": face,
	}


## Gesicht (und damit Stimme) eines Kabinettsmitglieds: Frauen und Männer werden in der Reihenfolge
## FACE_ORDER durchgezählt, damit sich bis zu vier Frauen und vier Männer nicht gleichen.
static func _face(defs: Definitions, c: CountryState, ministry: String, name: String, female: bool) -> String:
	var faces: Array = PORTRAITS_F if female else PORTRAITS_M
	var cab: Dictionary = c.politics.get("cabinet", {})
	var rank := 0
	for m in FACE_ORDER:
		if m == ministry:
			return faces[rank % faces.size()]
		if cab.has(m) and is_female(defs, c, String(cab[m].get("name", ""))) == female:
			rank += 1
	return faces[absi(hash(name)) % faces.size()]


## Sprecher für die Koalitionskrise: ein Minister des Koalitionspartners, sonst der/die Fraktionsvorsitzende
static func crisis_speaker(state: GameState, defs: Definitions, c: CountryState) -> Dictionary:
	var p := c.politics
	var gov: Array = p.get("government", [])
	if gov.size() > 1:
		var best := ""
		var best_w := -1.0
		for m in p["cabinet"]:
			if String(p["cabinet"][m]["party"]) != String(gov[0]) and float(PoliticsSystem.MINISTRY_WEIGHT.get(m, 1.0)) > best_w:
				best = m
				best_w = float(PoliticsSystem.MINISTRY_WEIGHT.get(m, 1.0))
		if best != "":
			var s := speaker(state, defs, c, best)
			s["office"] += " (Koalitionspartner)"
			return s
	# eigene Partei: Fraktionsvorsitz, Name fest aus der Spielsaat
	var lang := String(defs.politics.get(c.id, {}).get("names", "de"))
	var nm: Dictionary = defs.names.get(lang, defs.names["de"])
	var h := absi(hash([state.world.get("rng_seed", 0), c.id, "fraktion"]))
	var first: Array = nm["first"]
	var last: Array = nm["last"]
	var fi := h % first.size()
	var name := "%s %s" % [first[fi], last[(h / 7) % last.size()]]
	var female := fi % 2 == 0
	return {
		"name": name, "female": female, "office": "Fraktionsvorsitzende" if female else "Fraktionsvorsitzender",
		"ministry": "", "party": PoliticsSystem.party_name(c, String(gov[0])) if not gov.is_empty() else "",
		"portrait": (PORTRAITS_F if female else PORTRAITS_M)[(h / 3) % 4],
		"voice": (PORTRAITS_F if female else PORTRAITS_M)[(h / 3) % 4],
	}


static func _office(c: CountryState, ministry: String, female: bool) -> String:
	var area := String(PoliticsSystem.MINISTRIES.get(ministry, ministry))
	var fed := c.id in ["DEU", "AUT"]
	var who := ("Bundesministerin" if female else "Bundesminister") if fed else ("Ministerin" if female else "Minister")
	match ministry:
		"finance":
			return who + " der Finanzen"
		"foreign":
			return ("Außenministerin" if female else "Außenminister")
		"interior":
			return who + " des Innern"
	return "%s für %s" % [who, area]


## „Herr Bundeskanzler“ / „Frau Bundeskanzlerin“
static func address(state: GameState, c: CountryState) -> String:
	var female := String(state.world.get("player_gender", "m")) == "f"
	return ("Frau " if female else "Herr ") + News.title(state, c.id)


# ---------------------------------------------------------------------------
# Lebensqualität (0 bis 100): Preise, Arbeit, Renten, Soziales, Gesundheit, Bildung, Sicherheit,
# Umwelt und Wohnen, dazu das reale Einkommen pro Kopf seit Spielbeginn
# ---------------------------------------------------------------------------

static func life_quality(defs: Definitions, c: CountryState) -> float:
	if c.groups.is_empty() or c.calib.is_empty():
		return 50.0
	var issues := PopulationSystem.new(defs)._issue_scores(c)
	var keys := ["prices", "jobs", "pensions", "social", "health", "education", "security", "environment"]
	var s := 0.0
	for k in keys:
		s += float(issues.get(k, 0.0))
	s /= keys.size()
	var rent := float(c.prices.get("rent", c.price_level)) / maxf(0.01, c.price_level)
	var inc := _real_income(c)
	var inc0 := float(c.calib.get("cabinet_inc0", inc))
	var inc_change := (inc / maxf(0.0001, inc0) - 1.0) * 100.0
	return clampf(55.0 + 45.0 * s + 1.2 * clampf(inc_change, -25.0, 25.0) - 25.0 * clampf(rent - 1.0, -0.4, 0.6), 0.0, 100.0)


static func _real_income(c: CountryState) -> float:
	return c.disposable_income / maxf(0.01, c.price_level) / maxf(0.1, c.population)


# ---------------------------------------------------------------------------
# Monatlicher Ablauf
# ---------------------------------------------------------------------------

static func monthly(state: GameState, defs: Definitions) -> void:
	if state.player_country == "" or state.world.has("toppled"):
		return
	var c := state.player()
	if c == null or c.politics.is_empty():
		return
	var st: Dictionary = state.world.get_or_add("cabinet_talk", {})
	var mi := state.date.month_index()
	if not c.calib.has("cabinet_inc0"):
		c.calib["cabinet_inc0"] = _real_income(c)
	var snap := _snapshot(defs, c)
	if not st.has("start"):
		st["start"] = snap.duplicate()
		st["start_month"] = mi
		st["hist"] = []
		st["topics"] = {}
		st["crisis"] = 0.0
		st["warned"] = 0
		st["seen_projects"] = []
	var hist: Array = st["hist"]
	hist.append(snap)
	while hist.size() > 13:
		hist.pop_front()
	# Regierungsbildung läuft noch: nichts sagen
	if int(c.flags.get("formation_until", -1)) >= mi:
		_mark_projects(c, st)
		st["laws_prev"] = c.politics.get("laws", {}).duplicate()
		return
	_crisis_step(state, defs, c, st, snap)
	if state.world.has("toppled"):
		return
	if mi - int(st["start_month"]) < START_DELAY:
		_mark_projects(c, st)
		st["laws_prev"] = c.politics.get("laws", {}).duplicate()
		return
	var cand := _candidates(state, defs, c, st, snap)
	cand.append_array(_law_candidates(state, defs, c, st))
	_mark_projects(c, st)
	# Lob für einen Baubeschluss, der wegen einer wichtigeren Meldung warten musste, bleibt drei Monate gültig
	var pending: Array = st.get_or_add("pending", [])
	for it in pending:
		if int(it["until"]) >= mi and _topic_free(state, st, String(it["topic"]), 6):
			cand.append(it)
	st["pending"] = []
	if cand.is_empty():
		return
	cand.sort_custom(func(a, b): return float(a["prio"]) > float(b["prio"]))
	var best: Dictionary = cand[0]
	var day := mi * 30 + state.date.day
	var gap := day - int(st.get("last_day", -9999))
	var urgent := float(best["prio"]) >= 9.0
	if gap < (URGENT_GAP_DAYS if urgent else MIN_GAP_DAYS):
		_keep_pending(st, cand, mi)
		return
	push(state, c, best)
	st["last_day"] = day
	st["topics"][best["topic"]] = mi
	if String(best["topic"]).begins_with("law_"):
		st["topics"]["law_any"] = mi
	cand.remove_at(0)
	# Zweite Stimme mit anderer Sicht: nach einer Warnung ein Lob (oder umgekehrt) von jemand anderem,
	# z. B. Finanzminister warnt vor dem Defizit, die Bauministerin lobt den Wohnungsbau
	for it in cand:
		if String(it["tone"]) != String(best["tone"]) and String(it["ministry"]) != String(best["ministry"]) and float(it["prio"]) >= 4.0 \
				and not (String(it["topic"]).begins_with("law_") and String(best["topic"]).begins_with("law_")):
			push(state, c, it)
			st["topics"][it["topic"]] = mi
			if String(it["topic"]).begins_with("law_"):
				st["topics"]["law_any"] = mi
			cand.erase(it)
			break
	_keep_pending(st, cand, mi)


static func _keep_pending(st: Dictionary, cand: Array, mi: int) -> void:
	var pending: Array = st.get_or_add("pending", [])
	for it in cand:
		if bool(it.get("keep", false)):
			if not it.has("until"):
				it["until"] = mi + 3
			pending.append(it)


## Meldung in die Warteschlange legen
static func push(state: GameState, c: CountryState, item: Dictionary) -> void:
	var st: Dictionary = state.world.get("cabinet_talk", {})
	var cv: Dictionary = st.get("cand_val", {})
	if cv.has(item.get("topic", "")):
		st.get_or_add("last_val", {})[item["topic"]] = cv[item["topic"]]
	var q: Array = state.world.get_or_add("cabinet_queue", [])
	if q.size() >= MAX_QUEUE:
		q.pop_front()
	item["date"] = state.date.format_long()
	q.append(item)


static func _snapshot(defs: Definitions, c: CountryState) -> Dictionary:
	var proj: Dictionary = c.projects
	var homes_active := 0
	var green_active := 0
	var social_active := 0
	for a in proj.get("active", []):
		var t := String(a["type"])
		if t in ["homes", "student_housing"]:
			homes_active += 1
		elif t in ["wind_onshore", "wind_offshore", "solar_park", "grid"]:
			green_active += 1
		elif t in ["hospital", "schools"]:
			social_active += 1
	var issues := PopulationSystem.new(defs)._issue_scores(c) if not c.calib.is_empty() else {}
	var spend := {}
	for k in c.spending:
		spend[k] = float(c.spending[k])
	var rev := {}
	for k in c.revenue:
		rev[k] = float(c.revenue[k])
	return {
		"debt": c.debt_ratio() * 100.0, "deficit": c.deficit_pct(), "deficit_bn": c.deficit,
		"unemp": c.unemployment, "infl": c.inflation, "growth": c.growth, "appr": c.approval,
		"life": life_quality(defs, c), "rent": float(c.prices.get("rent", 1.0)) / maxf(0.01, c.price_level),
		"env": float(issues.get("environment", 0.0)), "health": float(issues.get("health", 0.0)),
		"edu": float(issues.get("education", 0.0)), "e_share": float(proj.get("e_share", 0.0)) / ProjectSystem.ELECTRICITY_SHARE * 100.0,
		"homes_active": homes_active, "green_active": green_active, "social_active": social_active,
		"unrest": float(c.politics.get("unrest", 0.0)), "yield": c.bond_yield, "rating": FinanceSystem.rating(c),
		"spend": spend, "rev": rev, "gdp": c.gdp,
	}


## Neu begonnene Bauprojekte seit dem letzten Monat (für Lob zum Baubeschluss)
static func _new_projects(c: CountryState, st: Dictionary) -> Array:
	var seen: Array = st.get("seen_projects", [])
	var out := []
	for a in c.projects.get("active", []):
		if not seen.has(int(a["uid"])):
			out.append(a)
	return out


static func _mark_projects(c: CountryState, st: Dictionary) -> void:
	var ids := []
	for a in c.projects.get("active", []):
		ids.append(int(a["uid"]))
	st["seen_projects"] = ids


static func _ago(st: Dictionary, months: int) -> Dictionary:
	var hist: Array = st["hist"]
	if hist.is_empty():
		return {}
	return hist[maxi(0, hist.size() - 1 - months)]


static func _topic_free(state: GameState, st: Dictionary, topic: String, cooldown: int = TOPIC_COOLDOWN) -> bool:
	return state.date.month_index() - int(st["topics"].get(topic, -999)) >= cooldown


# ---------------------------------------------------------------------------
# Auslöser: was ist passiert, wer sagt was?
# ---------------------------------------------------------------------------

static func _candidates(state: GameState, defs: Definitions, c: CountryState, st: Dictionary, s: Dictionary) -> Array:
	var out := []
	var y := _ago(st, 12)
	var q := _ago(st, 3)
	var start: Dictionary = st["start"]
	var adr := address(state, c)
	var new_proj := _new_projects(c, st)

	# --- Finanzen: nur wenn es kritisch wird ---
	var def := float(s["deficit"])
	var debt := float(s["debt"])
	var debt0 := float(start["debt"])
	var def_up := def - float(y.get("deficit", def))
	var def0 := float(start["deficit"])
	if def > 3.0 and (def_up > 0.5 or def > maxf(5.0, def0 + 1.5)) and _topic_free(state, st, "fin_deficit", 12) \
			and _worse(st, "fin_deficit", def, 1.0):
		var sp := speaker(state, defs, c, "finance")
		var why := _deficit_cause(defs, y, s)
		var t := "%s, ich muss Sie warnen. Unser Haushaltsdefizit liegt inzwischen bei %s der Wirtschaftsleistung, das sind %s im Jahr. " % [
			adr, Fmt.pct(def), _bn(float(s["deficit_bn"]))]
		t += "Die Staatsverschuldung steht bei %s. " % Fmt.pct(debt, 0)
		if why != "":
			t += why + " "
		var interest := float(c.spending.get("interest", 0.0))
		if interest > 0.0:
			t += "Allein für Zinsen zahlen wir schon %s im Jahr. " % _bn(interest)
		t += _pick(state, "fin1", ["So kann es nicht weitergehen. Wir brauchen einen Plan, wie wir das gegenfinanzieren.",
			"Ich bitte Sie: Lassen Sie uns gegensteuern, bevor die Märkte es für uns tun.",
			"Wenn das so bleibt, stuft uns die nächste Ratingagentur herunter."])
		out.append(_item(sp, "warn", "Das Defizit läuft aus dem Ruder", t, "fin_deficit", 7.0 + minf(3.0, def - 3.0)))
	if debt > maxf(70.0, debt0 + 8.0) and debt - float(y.get("debt", debt)) > 1.5 and _topic_free(state, st, "fin_debt") \
			and _worse(st, "fin_debt", debt, 5.0):
		var sp := speaker(state, defs, c, "finance")
		var t := "%s, die Staatsschulden sind seit Ihrem Amtsantritt von %s auf %s der Wirtschaftsleistung gestiegen. " % [adr, Fmt.pct(debt0, 0), Fmt.pct(debt, 0)]
		t += "Im letzten Jahr kamen %s Prozentpunkte dazu. " % Fmt.number(debt - float(y.get("debt", debt)), 1)
		t += "Unsere Anleihen kosten inzwischen %s Zinsen, die Ratingagenturen bewerten uns mit %s. " % [Fmt.pct(float(s["yield"])), String(s["rating"])]
		t += "Jeder Euro für Zinsen fehlt uns später für Schulen, Straßen und Renten."
		out.append(_item(sp, "warn", "Der Schuldenberg wächst", t, "fin_debt", 7.5))
	if float(y.get("deficit", 0.0)) > 3.0 and def < 2.0 and _topic_free(state, st, "fin_good", 18):
		var sp := speaker(state, defs, c, "finance")
		var t := "%s, ich habe gute Nachrichten. Vor einem Jahr lag unser Defizit noch bei %s, jetzt sind es nur noch %s. " % [adr, Fmt.pct(float(y["deficit"])), Fmt.pct(def)]
		t += "Das war nicht immer populär, aber es zahlt sich aus. Die Märkte vertrauen uns wieder."
		out.append(_item(sp, "praise", "Der Haushalt ist wieder im Griff", t, "fin_good", 5.0))

	# --- Wohnen: Lob für Wohnungsbau, Kritik bei stark steigenden Mieten ---
	var new_homes := 0
	var homes_cost := 0.0
	for a in new_proj:
		if String(a["type"]) in ["homes", "student_housing"]:
			new_homes += int(ProjectSystem_homes(defs, String(a["type"])))
			homes_cost += float(a["cost"])
	if new_homes > 0 and _topic_free(state, st, "homes_start", 6):
		var sp := speaker(state, defs, c, "transport")
		var t := "%s, %s! " % [adr, _pick(state, "h0", ["ich gratuliere Ihnen", "das ist ein starkes Signal", "endlich passiert etwas"])]
		t += "Mit Ihrem Beschluss bauen wir %s neue Wohnungen für %s. " % [Fmt.number(new_homes), _bn(homes_cost)]
		t += _pick(state, "h1", ["Damit tun Sie den Familien in diesem Land wirklich etwas Gutes.",
			"Für junge Familien und Menschen mit kleinem Einkommen ist das eine echte Entlastung.",
			"Das wird den Mietmarkt spürbar entspannen, sobald die Wohnungen fertig sind."])
		if int(s["homes_active"]) > 1:
			t += " Insgesamt laufen jetzt %d Wohnungsbauprojekte." % int(s["homes_active"])
		out.append(_item(sp, "praise", "Lob für den Wohnungsbau", t, "homes_start", 6.0).merged({"keep": true}))
	var rent_up := (float(s["rent"]) / maxf(0.01, float(y.get("rent", s["rent"]))) - 1.0) * 100.0
	if rent_up > 3.0 and int(s["homes_active"]) == 0 and _topic_free(state, st, "rents"):
		var sp := speaker(state, defs, c, "transport")
		var t := "%s, die Mieten sind im letzten Jahr real um %s gestiegen. Für viele Familien wird Wohnen unbezahlbar. " % [adr, Fmt.pct(rent_up)]
		t += "Wir bauen im Moment keine einzige Wohnung selbst. Ich bitte Sie dringend um ein Wohnungsbauprogramm."
		out.append(_item(sp, "warn", "Die Mieten explodieren", t, "rents", 6.5))

	# --- Klima und Umwelt ---
	var new_green := 0
	var green_names := []
	for a in new_proj:
		if String(a["type"]) in ["wind_onshore", "wind_offshore", "solar_park", "grid"]:
			new_green += 1
			var nm := String(_project_name(defs, String(a["type"])))
			if not green_names.has(nm):
				green_names.append(nm)
	if new_green > 0 and _topic_free(state, st, "green_start", 8):
		var sp := speaker(state, defs, c, "environment")
		var t := "%s, ich gratuliere Ihnen zum Klimaschutz! " % adr
		t += "Mit %s machen wir uns unabhängiger von teurem Gas und Öl. " % ((_join(green_names) if new_green == green_names.size() else "%d neuen Projekten (%s)" % [new_green, _join(green_names)]))
		var share := float(s["e_share"])
		if share > 1.0:
			t += "Schon heute kommen %s unseres Stroms aus eigener, sauberer Erzeugung. " % Fmt.pct(share, 0)
		t += _pick(state, "g1", ["Unsere Kinder werden es Ihnen danken.", "Das ist gut für das Klima und für die Stromrechnung.",
			"Die Umweltverbände sind begeistert."])
		out.append(_item(sp, "praise", "Lob für den Klimaschutz", t, "green_start", 5.5).merged({"keep": true}))
	var env := float(s["env"])
	if env - float(y.get("env", env)) > 0.12 and new_green == 0 and _topic_free(state, st, "env_good", 12):
		var sp := speaker(state, defs, c, "environment")
		var t := "%s, Ihre Umweltpolitik wirkt. Die Menschen bewerten den Umweltschutz deutlich besser als vor einem Jahr. Danke, dass Sie hier Kurs halten." % adr
		out.append(_item(sp, "praise", "Die Umweltpolitik wirkt", t, "env_good", 4.0))
	if env < -0.25 and env - float(y.get("env", env)) < -0.07 and _topic_free(state, st, "env_bad"):
		var sp := speaker(state, defs, c, "environment")
		var t := "%s, ich mache mir große Sorgen. Beim Umweltschutz gehen wir gerade rückwärts. Die Umweltverbände laufen Sturm, und ehrlich gesagt: Sie haben recht." % adr
		out.append(_item(sp, "warn", "Rückschritt beim Klimaschutz", t, "env_bad", 5.0))

	# --- Arbeit ---
	var u := float(s["unemp"])
	var du := u - float(y.get("unemp", u))
	if du > 0.8 and u > 5.0 and _topic_free(state, st, "jobs_bad"):
		var sp := speaker(state, defs, c, "labor")
		var t := "%s, die Arbeitslosigkeit ist innerhalb eines Jahres von %s auf %s gestiegen. " % [adr, Fmt.pct(u - du), Fmt.pct(u)]
		t += "Das sind etwa %s Menschen mehr ohne Arbeit. " % _people(du / 100.0 * c.population * 0.5)
		t += _pick(state, "j1", ["Hinter jeder Zahl steht eine Familie. Wir müssen jetzt handeln.", "Die Gewerkschaften machen bereits mobil."])
		out.append(_item(sp, "warn", "Mehr Menschen ohne Arbeit", t, "jobs_bad", 7.0))
	if du < -0.9 and _topic_free(state, st, "jobs_good", 14):
		var sp := speaker(state, defs, c, "labor")
		var t := "%s, ich gratuliere Ihnen! Die Arbeitslosigkeit ist im letzten Jahr von %s auf %s gefallen. " % [adr, Fmt.pct(u - du), Fmt.pct(u)]
		t += "Rund %s Menschen haben wieder einen Job. Das ist Ihr Erfolg." % _people(-du / 100.0 * c.population * 0.5)
		out.append(_item(sp, "praise", "Mehr Menschen in Arbeit", t, "jobs_good", 5.0))

	# --- Wirtschaft ---
	var g := float(s["growth"])
	if g < -0.5 and _topic_free(state, st, "recession"):
		var sp := speaker(state, defs, c, "economy")
		var t := "%s, wir stecken in einer Rezession. Die Wirtschaft schrumpft um %s im Jahr. " % [adr, Fmt.pct(-g)]
		t += "Die Unternehmen halten Investitionen zurück. Wir brauchen jetzt Impulse, keine neuen Belastungen."
		out.append(_item(sp, "warn", "Die Wirtschaft schrumpft", t, "recession", 7.0))
	var inf := float(s["infl"])
	if inf > 4.0 and _topic_free(state, st, "inflation"):
		var sp := speaker(state, defs, c, "economy")
		var t := "%s, die Preise steigen um %s im Jahr. Beim Einkaufen spüren das alle. Wir müssen aufpassen, dass das nicht außer Kontrolle gerät." % [adr, Fmt.pct(inf)]
		out.append(_item(sp, "warn", "Die Inflation ist zu hoch", t, "inflation", 6.5))
	if g > 2.2 and float(y.get("growth", g)) < g - 1.0 and _topic_free(state, st, "growth_good", 14):
		var sp := speaker(state, defs, c, "economy")
		var t := "%s, die Wirtschaft brummt. Wir wachsen um %s, vor einem Jahr waren es noch %s. Die Unternehmen investieren wieder. Glückwunsch!" % [
			adr, Fmt.pct(g), Fmt.pct(float(y.get("growth", 0.0)))]
		out.append(_item(sp, "praise", "Die Wirtschaft wächst", t, "growth_good", 4.5))

	# --- Gesundheit, Bildung: Lob bei neuen Kliniken und Schulen, Kritik bei Notstand ---
	for a in new_proj:
		var typ := String(a["type"])
		if typ == "hospital" and _topic_free(state, st, "hospital", 12):
			var sp := speaker(state, defs, c, "health")
			out.append(_item(sp, "praise", "Eine neue Großklinik", "%s, vielen Dank für die neue Großklinik. Tausend Betten mehr, das spüren die Patienten und das Pflegepersonal sofort, sobald sie steht." % adr, "hospital", 4.0).merged({"keep": true}))
		elif typ == "schools" and _topic_free(state, st, "schools", 12):
			var sp := speaker(state, defs, c, "education")
			out.append(_item(sp, "praise", "Ein Schulbauprogramm", "%s, das Schulbauprogramm ist ein großer Schritt. Unsere Kinder lernen bald in modernen Gebäuden statt in maroden Klassenzimmern. Danke!" % adr, "schools", 4.0).merged({"keep": true}))
	if float(s["health"]) < -0.3 and _topic_free(state, st, "health_bad"):
		var sp := speaker(state, defs, c, "health")
		out.append(_item(sp, "warn", "Kliniken schlagen Alarm", "%s, in den Krankenhäusern brennt es. Es fehlt an Geld und Personal, Notaufnahmen müssen schließen. So können wir die Versorgung nicht mehr garantieren." % adr, "health_bad", 6.0))
	if float(s["edu"]) < -0.3 and _topic_free(state, st, "edu_bad"):
		var sp := speaker(state, defs, c, "education")
		out.append(_item(sp, "warn", "Schulen am Limit", "%s, an den Schulen fehlt es an allem. Lehrer, Gebäude, Ausstattung. Wenn wir hier sparen, zahlen wir in zwanzig Jahren doppelt." % adr, "edu_bad", 5.5))

	# --- Inneres: Unruhen ---
	if float(s["unrest"]) > maxf(15.0, float(start["unrest"]) + 5.0) and _topic_free(state, st, "unrest") \
			and _worse(st, "unrest", float(s["unrest"]), 8.0):
		var sp := speaker(state, defs, c, "interior")
		out.append(_item(sp, "warn", "Unruhe im Land", "%s, die Stimmung im Land kippt. Es gibt Proteste und Streiks in mehreren Städten. Die Polizei ist im Dauereinsatz. Wir müssen den Menschen zeigen, dass wir sie hören." % adr, "unrest", 6.5))

	# --- Lebensqualität sinkt deutlich (Sozialministerium) ---
	var life := float(s["life"])
	var life0 := float(start["life"])
	if life0 - life > 4.0 and float(q.get("life", life)) - life > 1.0 and _topic_free(state, st, "life_bad"):
		var sp := speaker(state, defs, c, "labor")
		var t := "%s, die Lebensqualität im Land sinkt. Unser Index ist seit Ihrem Amtsantritt von %s auf %s Punkte gefallen. " % [adr, Fmt.number(life0, 0), Fmt.number(life, 0)]
		t += _life_cause(defs, c) + " Die Menschen merken das jeden Tag."
		out.append(_item(sp, "warn", "Die Lebensqualität sinkt", t, "life_bad", 7.5))
	return out


# ---------------------------------------------------------------------------
# Reaktionen auf größere Gesetzesänderungen (Texte: CabinetLines)
# ---------------------------------------------------------------------------

## Vergleicht die Gesetze mit dem Vormonat. Bei einer größeren Änderung meldet sich der zuständige
## Minister: Lob, wenn das Gesetz jetzt näher an der Linie seiner Partei liegt, sonst Kritik.
## Kleine Änderungen (eine Stufe, wenig Wirkung) lösen nichts aus.
static func _law_candidates(state: GameState, defs: Definitions, c: CountryState, st: Dictionary) -> Array:
	var out := []
	var p := c.politics
	var laws: Dictionary = p.get("laws", {})
	var prev: Dictionary = st.get("laws_prev", laws)
	st["laws_prev"] = laws.duplicate()
	if not _topic_free(state, st, "law_any", LAW_GAP_MONTHS):
		return out
	var adr := address(state, c)
	var gov: Array = p.get("government", [])
	for id in laws:
		var old := int(prev.get(id, laws[id]))
		var new := int(laws[id])
		if old == new or not defs.law_index.has(id):
			continue
		var law: Dictionary = defs.law_index[id]
		var lv: Array = law["levels"]
		var old_pos := float(lv[old]["pos"])
		var new_pos := float(lv[new]["pos"])
		var dpos := new_pos - old_pos
		var big_group := 0.0
		var best_g := ""
		var best_d := 0.0
		var g_old: Dictionary = lv[old]["effects"].get("groups", {})
		var g_new: Dictionary = lv[new]["effects"].get("groups", {})
		for g in CabinetLines.GROUPS:
			var d := float(g_new.get(g, 0.0)) - float(g_old.get(g, 0.0))
			if absf(d) > absf(best_d):
				best_d = d
				best_g = g
			big_group = maxf(big_group, absf(d))
		var important := int(law.get("cost", 10)) >= 15 or CabinetLines.LAW.has(id)
		var big := absf(dpos) >= 0.45 or absi(new - old) >= 2 or big_group >= 6.0 or (important and absf(dpos) >= 0.25)
		if not big or not _topic_free(state, st, "law_" + id, LAW_COOLDOWN):
			continue
		var ministry := String(law.get("ministry", ""))
		var mi_data: Dictionary = p.get("cabinet", {}).get(ministry, {})
		var party := String(mi_data.get("party", ""))
		var pa: Dictionary = p.get("parties", {}).get(party, {})
		if mi_data.is_empty() or pa.is_empty():
			continue
		var pp := float(pa.get(String(law["axis"]), 0.0))
		var closer := absf(pp - old_pos) - absf(pp - new_pos)
		if absf(closer) < 0.12:
			continue   # dem Minister ziemlich egal
		var tone := "praise" if closer > 0.0 else "warn"
		var dir := "down" if dpos < 0.0 else "up"
		var sp := speaker(state, defs, c, ministry)
		var partner := not gov.is_empty() and party != String(gov[0]) and gov.has(party)
		out.append(_item(sp, tone, _law_headline(law, tone), law_text(state, adr, id, law, old, new, tone, dir, best_g, best_d, partner),
			"law_" + id, (5.5 if tone == "praise" else 6.0) + minf(2.0, absf(closer) * 2.0)).merged({"keep": true}))
	return out


static func _law_headline(law: Dictionary, tone: String) -> String:
	var n := String(law["name"])
	return ("Lob für den Beschluss: %s" if tone == "praise" else "Kritik am Beschluss: %s") % n


## Stufenname ohne Klammerzusatz, zum Vorlesen
static func _level_name(law: Dictionary, level: int) -> String:
	return String(law["levels"][level]["name"]).get_slice(" (", 0)


## Baut die Meldung aus Einstieg, Sachsatz, Reaktion der Menschen und Schluss
static func law_text(state: GameState, adr: String, id: String, law: Dictionary, old: int, new: int, tone: String,
		dir: String, group: String, group_d: float, partner: bool) -> String:
	var salt := id + str(new)
	var parts := []
	parts.append(_pick(state, salt + "o", CabinetLines.OPEN[tone]).format({"a": adr, "law": String(law["name"]), "lvl": _level_name(law, new)}))
	var lines: Array = []
	if CabinetLines.LAW.has(id):
		lines.append_array(CabinetLines.LAW[id][dir][tone])
	var area: Dictionary = CabinetLines.AREA.get(String(law.get("category", "")), {})
	if not area.is_empty():
		lines.append_array(area[dir][tone])
	if not lines.is_empty():
		# eigene Sätze zum Gesetz haben Vorrang
		parts.append(String(lines[0]) if CabinetLines.LAW.has(id) else _pick(state, salt + "s", lines))
	# Menschen: passt die Wirkung auf die stärkste Gruppe zum Ton?
	if group != "" and absf(group_d) >= 3.0 and ((group_d > 0.0) == (tone == "praise")):
		var g: Array = CabinetLines.GROUPS[group]
		var t := _pick(state, salt + "p", CabinetLines.PEOPLE[tone]).format({"d": g[0], "n": g[1]})
		parts.append(t.left(1).to_upper() + t.substr(1))
	var closes: Array = CabinetLines.CLOSE[tone]
	if tone == "warn" and partner:
		closes = CabinetLines.CLOSE["warn_partner"]
	parts.append(_pick(state, salt + "c", closes))
	return " ".join(parts)


## Wiederholung nur, wenn es seit der letzten Meldung zum Thema um mindestens step schlimmer wurde.
## Merkt sich den Wert für die nächste Prüfung (nur wenn die Meldung danach auch gezeigt wird, zählt
## der Wert; sonst prüft der nächste Monat erneut gegen den alten Stand).
static func _worse(st: Dictionary, topic: String, value: float, step: float) -> bool:
	var last: Dictionary = st.get_or_add("last_val", {})
	if last.has(topic) and value < float(last[topic]) + step:
		return false
	st["cand_val"] = st.get("cand_val", {})
	st["cand_val"][topic] = value
	return true


static func _item(sp: Dictionary, tone: String, headline: String, text: String, topic: String, prio: float) -> Dictionary:
	var it := sp.duplicate()
	it["tone"] = tone
	it["headline"] = headline
	it["text"] = text
	it["topic"] = topic
	it["prio"] = prio
	return it


## Warum ist das Defizit gestiegen? Größte Mehrausgabe und größter Einnahmeausfall gegenüber dem Vorjahr
static func _deficit_cause(defs: Definitions, y: Dictionary, s: Dictionary) -> String:
	if y.is_empty():
		return ""
	var best := ""
	var best_v := 0.0
	var ys: Dictionary = y.get("spend", {})
	var ss: Dictionary = s.get("spend", {})
	for k in ss:
		if k == "interest":
			continue
		var d := float(ss[k]) - float(ys.get(k, 0.0))
		if d > best_v:
			best_v = d
			best = k
	var rbest := ""
	var rbest_v := 0.0
	var yr: Dictionary = y.get("rev", {})
	var sr: Dictionary = s.get("rev", {})
	for k in sr:
		var d := float(yr.get(k, 0.0)) - float(sr[k])
		if d > rbest_v:
			rbest_v = d
			rbest = k
	var gdp := maxf(1.0, float(s.get("gdp", 1.0)))
	var parts := []
	if best != "" and best_v > gdp * 0.002:
		parts.append("Die Ausgaben für %s sind in einem Jahr um %s gestiegen" % [_spend_name(defs, best), _bn(best_v)])
	if rbest != "" and rbest_v > gdp * 0.002:
		parts.append("bei %s nehmen wir %s weniger ein" % [_rev_name(rbest), _bn(rbest_v)])
	if parts.is_empty():
		return ""
	var t := " und ".join(parts) + "."
	return t.substr(0, 1).to_upper() + t.substr(1)


static func _spend_name(defs: Definitions, k: String) -> String:
	match k:
		"projects":
			return "Ihre Bauprojekte"
		"laws":
			return "neue Gesetze"
		"war":
			return "den Krieg"
		"rebuild":
			return "den Wiederaufbau"
		"refugees":
			return "Geflüchtete"
	return defs.budget_name(k)


static func _rev_name(k: String) -> String:
	var names := {"income": "der Einkommensteuer", "social": "den Sozialabgaben", "corporate": "der Körperschaftsteuer",
		"vat": "der Mehrwertsteuer", "trade": "der Gewerbesteuer", "wealth": "der Vermögensteuer", "inheritance": "der Erbschaftsteuer",
		"property": "der Grundsteuer", "energy": "der Energiesteuer", "excise": "den Verbrauchsteuern", "capital_gains": "der Kapitalertragsteuer",
		"tariffs": "den Zöllen"}
	return String(names.get(k, "den Steuern"))


## Welches Lebensthema ist am schlechtesten?
static func _life_cause(defs: Definitions, c: CountryState) -> String:
	var issues := PopulationSystem.new(defs)._issue_scores(c)
	var texts := {"prices": "Die Preise steigen schneller als die Löhne.", "jobs": "Viele finden keine Arbeit.",
		"pensions": "Die Rentner kommen kaum noch über die Runden.", "social": "Die soziale Absicherung bröckelt.",
		"health": "In Kliniken und Pflege fehlt es an allem.", "education": "Die Schulen verfallen.",
		"security": "Die Menschen fühlen sich nicht mehr sicher.", "environment": "Umwelt und Klima bleiben auf der Strecke."}
	var worst := ""
	var wv := 9.0
	for k in texts:
		if float(issues.get(k, 0.0)) < wv:
			wv = float(issues.get(k, 0.0))
			worst = k
	return String(texts.get(worst, ""))


# ---------------------------------------------------------------------------
# Regierungskrise und Sturz
# ---------------------------------------------------------------------------

## Druck je Monat aus den „Widersprüchen“ der Regierungspolitik. Ab 8 Punkten Dauerdruck wächst die Krise
## (Lucas' Wunsch 07.12.: härter und schneller). Bei 25 Punkten etwa 8,5 Punkte im Monat: erste Warnung nach
## rund 4 Monaten, Sturz nach etwa einem Jahr; bei großen Fehlern (Staatspleite, Steuern auf null) in wenigen Monaten.
static func pressure(st: Dictionary, s: Dictionary, c: CountryState) -> Dictionary:
	var start: Dictionary = st["start"]
	var parts := []
	var debt := float(s["debt"])
	var limit := maxf(75.0, float(start["debt"]) + 18.0)
	if debt > limit:
		parts.append(["Schulden", minf(35.0, (debt - limit) * 1.3)])
	var def_limit := maxf(4.0, float(start["deficit"]) + 1.5)
	if float(s["deficit"]) > def_limit:
		parts.append(["Defizit", minf(35.0, (float(s["deficit"]) - def_limit) * 6.0)])
	var acc := String(c.finance.get("access", "open"))
	if acc != "open" or bool(c.finance.get("default", false)):
		parts.append(["Staatspleite", 40.0])
	var drop := float(start["life"]) - float(s["life"])
	if drop > 5.0:
		parts.append(["Lebensqualität", minf(40.0, (drop - 5.0) * 2.8)])
	var appr_limit := minf(35.0, float(start["appr"]) - 3.0)
	if float(s["appr"]) < appr_limit:
		parts.append(["Zustimmung", minf(30.0, (appr_limit - float(s["appr"])) * 2.0)])
	var unrest_limit := maxf(20.0, float(start["unrest"]) + 7.0)
	if float(s["unrest"]) > unrest_limit:
		parts.append(["Unruhen", minf(25.0, (float(s["unrest"]) - unrest_limit) * 0.9)])
	var total := 0.0
	for p in parts:
		total += float(p[1])
	return {"total": total, "parts": parts}


static func _crisis_step(state: GameState, defs: Definitions, c: CountryState, st: Dictionary, s: Dictionary) -> void:
	var pr := pressure(st, s, c)
	var total := float(pr["total"])
	var cr := float(st["crisis"])
	# Druck über 8 Punkten lässt die Krise wachsen, darunter beruhigt sie sich langsam
	cr = clampf(cr + (total - 8.0) * 0.5 if total > 8.0 else cr - 2.0, 0.0, CRISIS_FALL)
	# Nach der Warnung „Die Leute sind auf den Straßen“ geht es schnell, wenn nichts passiert
	if int(st["warned"]) >= 3 and total > 8.0:
		cr = minf(CRISIS_FALL, cr + 6.0)
	# Eine Mehrheit im Parlament puffert etwas, eine Minderheitsregierung fällt schneller
	var majority := PoliticsSystem.government_seats(c) * 2 > int(c.politics.get("seats_total", 1))
	if not majority and total > 8.0:
		cr = minf(CRISIS_FALL, cr + 2.5)
	st["crisis"] = cr
	st["crisis_parts"] = pr["parts"]
	var warned := int(st["warned"])
	if cr < CRISIS_WARN_1 * 0.6:
		st["warned"] = 0
		warned = 0
	var adr := address(state, c)
	var why := _crisis_reasons(st, s)
	var day := state.date.month_index() * 30 + state.date.day
	if cr >= CRISIS_FALL:
		_topple(state, defs, c, st, s, why)
	elif cr >= CRISIS_WARN_3 and warned < 3:
		var sp := crisis_speaker(state, defs, c)
		var it := _item(sp, "alarm", "Die Leute sind auf den Straßen", street_warning(state, c, st, s, adr), "crisis3", 11.0)
		push(state, c, it)
		st["warned"] = 3
		st["last_day"] = day
		state.add_event(c.id, "Massenproteste im ganzen Land. Die Regierung steht kurz vor dem Sturz. %s" % why, 2)
		News.add(state, c.id, "Massenproteste gegen die Regierung",
			"Im ganzen Land gehen die Menschen auf die Straße. Allein in der Hauptstadt demonstrieren Zehntausende gegen die Regierung. %s In der Koalition wächst der Druck, ein Misstrauensvotum gilt als wahrscheinlich." % why, 2)
	elif cr >= CRISIS_WARN_2 and warned < 2:
		var sp := crisis_speaker(state, defs, c)
		var t := "%s, ich sage es Ihnen ganz offen: Es reicht. %s " % [adr, why]
		t += "Die Opposition bereitet ein Misstrauensvotum vor, und in unseren eigenen Reihen gibt es Abgeordnete, die mitstimmen wollen. "
		t += _pick(state, "cr2", ["Wenn sich nicht schnell etwas ändert, sind Sie Ihr Amt los.",
			"Sie haben vielleicht noch ein paar Monate. Nutzen Sie sie.",
			"Ich kann die Fraktion nicht mehr lange zusammenhalten."])
		var it := _item(sp, "alarm", "Letzte Warnung: Misstrauensvotum droht", t, "crisis2", 10.0)
		push(state, c, it)
		st["warned"] = 2
		st["last_day"] = day
		state.add_event(c.id, "Regierungskrise: Ein Misstrauensvotum droht. %s" % why, 2)
	elif cr >= CRISIS_WARN_1 and warned < 1:
		var sp := crisis_speaker(state, defs, c)
		var t := "%s, in der Fraktion rumort es. %s " % [adr, why]
		t += _pick(state, "cr1", ["Viele Abgeordnete fragen sich, wie lange wir das noch mittragen können. Bitte steuern Sie um, sonst verlieren Sie die Mehrheit.",
			"Ich höre in jeder Sitzung mehr Kritik. Wenn das so weitergeht, kann ich für nichts mehr garantieren.",
			"Die Umfragen sind verheerend, und die Leute in den Wahlkreisen machen Druck. Wir müssen gegensteuern, und zwar bald."])
		var it := _item(sp, "warn", "Unruhe in der Koalition", t, "crisis1", 9.0)
		push(state, c, it)
		st["warned"] = 1
		st["last_day"] = day


## Ausführliche Warnung kurz vor dem Sturz: Lage auf der Straße, alle Gründe mit Zahlen, was jetzt helfen würde
static func street_warning(state: GameState, c: CountryState, st: Dictionary, s: Dictionary, adr: String) -> String:
	var t := "%s, die Leute sind auf den Straßen. Wir müssen jetzt handeln. " % adr
	t += _pick(state, "st1", [
		"Allein heute demonstrieren in der Hauptstadt Zehntausende, und in fast jeder größeren Stadt gibt es Kundgebungen. ",
		"Vor dem Parlament stehen seit Tagen Tausende Menschen, die Gewerkschaften rufen zum Generalstreik auf. ",
		"Die Bilder von den Protesten laufen in allen Sendern, und die Polizei meldet die größten Demonstrationen seit Jahren. "])
	t += _crisis_reasons(st, s, 4) + " "
	if not t.contains("stehen hinter uns"):
		t += "Nur noch %s der Menschen stehen hinter dieser Regierung. " % Fmt.pct(float(s["appr"]), 0)
	t += "In der Fraktion sammeln die ersten schon Unterschriften für ein Misstrauensvotum, und ich kann sie nicht mehr aufhalten. "
	var todo := _crisis_todo(st)
	if todo != "":
		t += "Was jetzt helfen würde: %s " % todo
	t += _pick(state, "st2", ["Sie haben nur noch wenige Wochen. Danach ist es vorbei.",
		"Wenn Sie jetzt nicht umsteuern, sind Sie in einem Monat nicht mehr im Amt.",
		"Das ist keine Drohung, das ist die Lage. Handeln Sie, bitte."])
	return t


## Konkrete Vorschläge zu den größten Gründen der Krise
static func _crisis_todo(st: Dictionary) -> String:
	var parts: Array = (st.get("crisis_parts", []) as Array).duplicate()
	parts.sort_custom(func(a, b): return float(a[1]) > float(b[1]))
	var out := []
	for p in parts.slice(0, 2):
		match String(p[0]):
			"Schulden", "Defizit":
				out.append("ein glaubwürdiger Sparplan oder höhere Einnahmen, damit das Defizit sinkt")
			"Staatspleite":
				out.append("ein Notprogramm für den Haushalt, damit uns die Märkte wieder Geld leihen")
			"Lebensqualität":
				out.append("spürbare Entlastung bei Preisen, Mieten und Renten")
			"Zustimmung":
				out.append("ein Signal an die eigenen Wähler, dass wir ihre Sorgen ernst nehmen")
			"Unruhen":
				out.append("ein Gesprächsangebot an Gewerkschaften und Demonstranten")
	return _join(out) + "." if not out.is_empty() else ""


static func _crisis_reasons(st: Dictionary, s: Dictionary, count: int = 2) -> String:
	var start: Dictionary = st["start"]
	var parts: Array = st.get("crisis_parts", [])
	parts = parts.duplicate()
	parts.sort_custom(func(a, b): return float(a[1]) > float(b[1]))
	var out := []
	for p in parts.slice(0, count):
		match String(p[0]):
			"Schulden":
				out.append("Die Schulden liegen bei %s der Wirtschaftsleistung, zum Start waren es %s." % [Fmt.pct(float(s["debt"]), 0), Fmt.pct(float(start["debt"]), 0)])
			"Defizit":
				out.append("Das Defizit beträgt %s." % Fmt.pct(float(s["deficit"])))
			"Staatspleite":
				out.append("Wir bekommen an den Finanzmärkten kein Geld mehr.")
			"Lebensqualität":
				out.append("Die Lebensqualität ist von %s auf %s Punkte gefallen." % [Fmt.number(float(start["life"]), 0), Fmt.number(float(s["life"]), 0)])
			"Zustimmung":
				out.append("Nur noch %s der Menschen stehen hinter uns." % Fmt.pct(float(s["appr"]), 0))
			"Unruhen":
				out.append("Im ganzen Land wird protestiert.")
	return " ".join(out)


static func _topple(state: GameState, defs: Definitions, c: CountryState, st: Dictionary, s: Dictionary, why: String) -> void:
	var total := int(c.politics.get("seats_total", 600))
	var gov_seats := PoliticsSystem.government_seats(c)
	# Abtrünnige aus der eigenen Koalition: genug, damit die Mehrheit kippt
	var against := total / 2 + 1 + int(absi(hash([c.id, state.date.month_index()])) % maxi(1, total / 12))
	against = clampi(against, total / 2 + 1, total - 1)
	var defectors := maxi(0, against - (total - gov_seats))
	var start: Dictionary = st["start"]
	var months := state.date.month_index() - int(st.get("start_month", 0))
	state.world["toppled"] = {
		"date": state.date.format_long(), "months": months, "why": why, "against": against, "total": total, "defectors": defectors,
		"debt0": float(start["debt"]), "debt": float(s["debt"]), "life0": float(start["life"]), "life": float(s["life"]),
		"appr": float(s["appr"]), "deficit": float(s["deficit"]), "title": News.title(state, c.id),
		"name": News.player_name(state),
	}
	state.add_event(c.id, "Misstrauensvotum: %d von %d Abgeordneten stimmen gegen die Regierung. %s ist gestürzt." % [
		against, total, News.leader(state, c.id)], 2)
	News.add(state, c.id, "Regierung gestürzt",
		"Wir unterbrechen unser Programm für eine Eilmeldung. %s ist gestürzt. Im Misstrauensvotum stimmten %d von %d Abgeordneten gegen die Regierung, darunter %d aus der eigenen Koalition. %s" % [
			News.leader(state, c.id), against, total, defectors, why], 2)


# ---------------------------------------------------------------------------
# Hilfen
# ---------------------------------------------------------------------------

static func ProjectSystem_homes(defs: Definitions, id: String) -> int:
	for p in defs.projects["projects"]:
		if p["id"] == id:
			return int(p.get("homes", 0))
	return 0


static func _project_name(defs: Definitions, id: String) -> String:
	for p in defs.projects["projects"]:
		if p["id"] == id:
			return String(p["name"])
	return id


## Milliardenbetrag ohne Zeilenumbruch vor dem Euro-Zeichen
static func _bn(v: float) -> String:
	return Fmt.bn(v).replace(" €", "\u00A0€")


static func _people(millions: float) -> String:
	if millions >= 1.0:
		return Fmt.number(millions, 1) + " Millionen"
	return Fmt.number(roundf(millions * 1000.0 / 10.0) * 10.0, 0) + ".000"


static func _join(a: Array) -> String:
	if a.size() <= 1:
		return "" if a.is_empty() else String(a[0])
	return ", ".join(a.slice(0, a.size() - 1)) + " und " + String(a[-1])


static func _pick(state: GameState, salt: String, options: Array) -> String:
	var h := absi(hash("%d|%s" % [state.date.month_index(), salt]))
	return String(options[h % options.size()])
