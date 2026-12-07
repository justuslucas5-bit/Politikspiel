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

const MIN_GAP_DAYS := 70          ## so lange mindestens zwischen zwei normalen Meldungen
const URGENT_GAP_DAYS := 30       ## Warnungen vor dem Sturz dürfen öfter kommen
const TOPIC_COOLDOWN := 10        ## Monate, bevor dasselbe Thema wiederkommt
const START_DELAY := 3            ## in den ersten Monaten nach Amtsantritt keine Meldungen
const MAX_QUEUE := 2
const CRISIS_WARN_1 := 40.0
const CRISIS_WARN_2 := 70.0
const CRISIS_FALL := 100.0

## Porträts (assets/images/ministers) und Stimmen (assets/voice/ministers)
const PORTRAITS_F := ["w1", "w2", "w3", "w4"]
const PORTRAITS_M := ["m1", "m2", "m3", "m4"]
const VOICES_F := ["css10", "ramona"]
const VOICES_M := ["thorsten", "karlsson"]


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
	var h := absi(hash(name))
	var office := _office(c, ministry, female)
	return {
		"name": name, "female": female, "office": office, "ministry": ministry,
		"party": PoliticsSystem.party_name(c, party) if party != "" else "",
		"portrait": (PORTRAITS_F if female else PORTRAITS_M)[h % 4],
		"voice": (VOICES_F if female else VOICES_M)[(h / 4) % 2],
	}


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
		"voice": (VOICES_F if female else VOICES_M)[(h / 5) % 2],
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
		return
	_crisis_step(state, defs, c, st, snap)
	if state.world.has("toppled"):
		return
	if mi - int(st["start_month"]) < START_DELAY:
		_mark_projects(c, st)
		return
	var cand := _candidates(state, defs, c, st, snap)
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
	cand.remove_at(0)
	# Zweite Stimme mit anderer Sicht: nach einer Warnung ein Lob (oder umgekehrt) von jemand anderem,
	# z. B. Finanzminister warnt vor dem Defizit, die Bauministerin lobt den Wohnungsbau
	for it in cand:
		if String(it["tone"]) != String(best["tone"]) and String(it["ministry"]) != String(best["ministry"]) and float(it["prio"]) >= 4.0:
			push(state, c, it)
			st["topics"][it["topic"]] = mi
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
	if def > 3.5 and (def_up > 0.8 or def > maxf(6.0, def0 + 2.0)) and _topic_free(state, st, "fin_deficit", 12) \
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
		out.append(_item(sp, "warn", "Das Defizit läuft aus dem Ruder", t, "fin_deficit", 7.0 + minf(3.0, def - 3.5)))
	if debt > maxf(80.0, debt0 + 12.0) and debt - float(y.get("debt", debt)) > 2.5 and _topic_free(state, st, "fin_debt") \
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
	if rent_up > 4.0 and int(s["homes_active"]) == 0 and _topic_free(state, st, "rents"):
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
	if env < -0.35 and env - float(y.get("env", env)) < -0.1 and _topic_free(state, st, "env_bad"):
		var sp := speaker(state, defs, c, "environment")
		var t := "%s, ich mache mir große Sorgen. Beim Umweltschutz gehen wir gerade rückwärts. Die Umweltverbände laufen Sturm, und ehrlich gesagt: Sie haben recht." % adr
		out.append(_item(sp, "warn", "Rückschritt beim Klimaschutz", t, "env_bad", 5.0))

	# --- Arbeit ---
	var u := float(s["unemp"])
	var du := u - float(y.get("unemp", u))
	if du > 1.2 and u > 6.0 and _topic_free(state, st, "jobs_bad"):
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
	if g < -1.0 and _topic_free(state, st, "recession"):
		var sp := speaker(state, defs, c, "economy")
		var t := "%s, wir stecken in einer Rezession. Die Wirtschaft schrumpft um %s im Jahr. " % [adr, Fmt.pct(-g)]
		t += "Die Unternehmen halten Investitionen zurück. Wir brauchen jetzt Impulse, keine neuen Belastungen."
		out.append(_item(sp, "warn", "Die Wirtschaft schrumpft", t, "recession", 7.0))
	var inf := float(s["infl"])
	if inf > 5.0 and _topic_free(state, st, "inflation"):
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
	if float(s["health"]) < -0.4 and _topic_free(state, st, "health_bad"):
		var sp := speaker(state, defs, c, "health")
		out.append(_item(sp, "warn", "Kliniken schlagen Alarm", "%s, in den Krankenhäusern brennt es. Es fehlt an Geld und Personal, Notaufnahmen müssen schließen. So können wir die Versorgung nicht mehr garantieren." % adr, "health_bad", 6.0))
	if float(s["edu"]) < -0.4 and _topic_free(state, st, "edu_bad"):
		var sp := speaker(state, defs, c, "education")
		out.append(_item(sp, "warn", "Schulen am Limit", "%s, an den Schulen fehlt es an allem. Lehrer, Gebäude, Ausstattung. Wenn wir hier sparen, zahlen wir in zwanzig Jahren doppelt." % adr, "edu_bad", 5.5))

	# --- Inneres: Unruhen ---
	if float(s["unrest"]) > maxf(20.0, float(start["unrest"]) + 8.0) and _topic_free(state, st, "unrest") \
			and _worse(st, "unrest", float(s["unrest"]), 8.0):
		var sp := speaker(state, defs, c, "interior")
		out.append(_item(sp, "warn", "Unruhe im Land", "%s, die Stimmung im Land kippt. Es gibt Proteste und Streiks in mehreren Städten. Die Polizei ist im Dauereinsatz. Wir müssen den Menschen zeigen, dass wir sie hören." % adr, "unrest", 6.5))

	# --- Lebensqualität sinkt deutlich (Sozialministerium) ---
	var life := float(s["life"])
	var life0 := float(start["life"])
	if life0 - life > 6.0 and float(q.get("life", life)) - life > 1.0 and _topic_free(state, st, "life_bad"):
		var sp := speaker(state, defs, c, "labor")
		var t := "%s, die Lebensqualität im Land sinkt. Unser Index ist seit Ihrem Amtsantritt von %s auf %s Punkte gefallen. " % [adr, Fmt.number(life0, 0), Fmt.number(life, 0)]
		t += _life_cause(defs, c) + " Die Menschen merken das jeden Tag."
		out.append(_item(sp, "warn", "Die Lebensqualität sinkt", t, "life_bad", 7.5))
	return out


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

## Druck je Monat aus den „Widersprüchen“ der Regierungspolitik. Ab 12 Punkten Dauerdruck wächst die Krise
## (bei 25 Punkten etwa 4 Punkte im Monat: erste Warnung nach rund 10 Monaten, Sturz nach gut 2 Jahren).
static func pressure(st: Dictionary, s: Dictionary, c: CountryState) -> Dictionary:
	var start: Dictionary = st["start"]
	var parts := []
	var debt := float(s["debt"])
	var limit := maxf(90.0, float(start["debt"]) + 30.0)
	if debt > limit:
		parts.append(["Schulden", minf(30.0, (debt - limit) * 1.0)])
	var def_limit := maxf(5.0, float(start["deficit"]) + 2.5)
	if float(s["deficit"]) > def_limit:
		parts.append(["Defizit", minf(30.0, (float(s["deficit"]) - def_limit) * 5.0)])
	var acc := String(c.finance.get("access", "open"))
	if acc != "open" or bool(c.finance.get("default", false)):
		parts.append(["Staatspleite", 30.0])
	var drop := float(start["life"]) - float(s["life"])
	if drop > 8.0:
		parts.append(["Lebensqualität", minf(35.0, (drop - 8.0) * 2.2)])
	var appr_limit := minf(30.0, float(start["appr"]) - 5.0)
	if float(s["appr"]) < appr_limit:
		parts.append(["Zustimmung", minf(25.0, (appr_limit - float(s["appr"])) * 1.5)])
	var unrest_limit := maxf(25.0, float(start["unrest"]) + 10.0)
	if float(s["unrest"]) > unrest_limit:
		parts.append(["Unruhen", minf(15.0, (float(s["unrest"]) - unrest_limit) * 0.6)])
	var total := 0.0
	for p in parts:
		total += float(p[1])
	return {"total": total, "parts": parts}


static func _crisis_step(state: GameState, defs: Definitions, c: CountryState, st: Dictionary, s: Dictionary) -> void:
	var pr := pressure(st, s, c)
	var total := float(pr["total"])
	var cr := float(st["crisis"])
	# Druck über 15 Punkten lässt die Krise wachsen, darunter beruhigt sie sich langsam
	cr = clampf(cr + (total - 12.0) * 0.3 if total > 12.0 else cr - 3.0, 0.0, CRISIS_FALL)
	# Eine Mehrheit im Parlament puffert etwas, eine Minderheitsregierung fällt schneller
	var majority := PoliticsSystem.government_seats(c) * 2 > int(c.politics.get("seats_total", 1))
	if not majority and total > 12.0:
		cr = minf(CRISIS_FALL, cr + 1.5)
	st["crisis"] = cr
	st["crisis_parts"] = pr["parts"]
	var warned := int(st["warned"])
	if cr < CRISIS_WARN_1 * 0.6:
		st["warned"] = 0
		warned = 0
	var adr := address(state, c)
	var why := _crisis_reasons(st, s)
	if cr >= CRISIS_FALL:
		_topple(state, defs, c, st, s, why)
	elif cr >= CRISIS_WARN_2 and warned < 2:
		var sp := crisis_speaker(state, defs, c)
		var t := "%s, ich sage es Ihnen ganz offen: Es reicht. %s " % [adr, why]
		t += "Die Opposition bereitet ein Misstrauensvotum vor, und in unseren eigenen Reihen gibt es Abgeordnete, die mitstimmen wollen. "
		t += "Wenn sich in den nächsten Monaten nichts ändert, sind Sie Ihr Amt los."
		var it := _item(sp, "alarm", "Letzte Warnung: Misstrauensvotum droht", t, "crisis2", 10.0)
		push(state, c, it)
		st["warned"] = 2
		st["last_day"] = state.date.month_index() * 30 + state.date.day
		state.add_event(c.id, "Regierungskrise: Ein Misstrauensvotum droht. %s" % why, 2)
	elif cr >= CRISIS_WARN_1 and warned < 1:
		var sp := crisis_speaker(state, defs, c)
		var t := "%s, in der Fraktion rumort es. %s " % [adr, why]
		t += "Viele Abgeordnete fragen sich, wie lange wir das noch mittragen können. Bitte steuern Sie um, sonst verlieren Sie die Mehrheit."
		var it := _item(sp, "warn", "Unruhe in der Koalition", t, "crisis1", 9.0)
		push(state, c, it)
		st["warned"] = 1
		st["last_day"] = state.date.month_index() * 30 + state.date.day


static func _crisis_reasons(st: Dictionary, s: Dictionary) -> String:
	var start: Dictionary = st["start"]
	var parts: Array = st.get("crisis_parts", [])
	parts = parts.duplicate()
	parts.sort_custom(func(a, b): return float(a[1]) > float(b[1]))
	var out := []
	for p in parts.slice(0, 2):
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
