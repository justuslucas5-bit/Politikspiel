class_name News
extends RefCounted
## Fernsehnachrichten für das eigene Land: wichtige Ereignisse werden als Meldung mit Schlagzeile und
## Sprechertext in die Warteschlange state.news gelegt. Die Oberfläche (NewsDialog) zeigt sie als
## TV-Sendung. Damit es nicht zu oft kommt, gibt es Vorrangstufen:
##   2 = immer (Amtsantritt, Wahl, Krieg, Staatspleite, beschlossene Reform)
##   1 = nur, wenn die letzte Sendung mindestens MIN_GAP_DAYS her ist (Steueränderung, fertiges Großprojekt)

const MIN_GAP_DAYS := 45
const MAX_QUEUE := 3

## Amtsbezeichnung des Regierungschefs je Land (männlich, weiblich)
const TITLES := {
	"DEU": ["Bundeskanzler", "Bundeskanzlerin"], "AUT": ["Bundeskanzler", "Bundeskanzlerin"],
	"CHE": ["Bundespräsident", "Bundespräsidentin"], "GBR": ["Premierminister", "Premierministerin"],
	"FRA": ["Premierminister", "Premierministerin"], "BEL": ["Premierminister", "Premierministerin"],
	"ITA": ["Ministerpräsident", "Ministerpräsidentin"], "ESP": ["Ministerpräsident", "Ministerpräsidentin"],
	"POL": ["Ministerpräsident", "Ministerpräsidentin"], "NLD": ["Ministerpräsident", "Ministerpräsidentin"],
	"CZE": ["Ministerpräsident", "Ministerpräsidentin"], "DNK": ["Ministerpräsident", "Ministerpräsidentin"],
}


static func player_name(state: GameState) -> String:
	var n := String(state.world.get("player_name", "")).strip_edges()
	return n


static func title(state: GameState, country_id: String) -> String:
	var t: Array = TITLES.get(country_id, ["Regierungschef", "Regierungschefin"])
	return String(t[1] if String(state.world.get("player_gender", "m")) == "f" else t[0])


## Name mit Amt, z. B. "Bundeskanzlerin Anna Berg" (ohne Namen nur das Amt)
static func leader(state: GameState, country_id: String) -> String:
	var n := player_name(state)
	return title(state, country_id) + ("" if n == "" else " " + n)


const ARCHIVE_SIZE := 5


## Zeichen, die eine Sprecherin ausspricht: "19 %" -> "19 Prozent", "€" -> "Euro"
static func _speakable(t: String) -> String:
	for pair in [[" %", " Prozent"], ["%", " Prozent"], [" €", " Euro"], ["€", " Euro"], [" Pp.", " Prozentpunkte"],
			[" Mrd.", " Milliarden"], [" Mio.", " Millionen"], [" Bio.", " Billionen"], ["/Monat", " im Monat"], ["/Jahr", " im Jahr"], ["/Std.", " pro Stunde"]]:
		t = t.replace(pair[0], pair[1])
	return t

static func add(state: GameState, country_id: String, headline: String, text: String, prio: int = 1) -> void:
	if country_id != state.player_country or country_id == "":
		return
	var day := state.date.month_index() * 30 + state.date.day
	var last := int(state.world.get("news_last_day", -9999))
	if prio < 2 and day - last < MIN_GAP_DAYS:
		return
	if state.news.size() >= MAX_QUEUE:
		if prio < 2:
			return
		state.news.pop_front()
	state.world["news_last_day"] = day
	var item := {"headline": headline, "text": _speakable(text), "date": state.date.format_long(), "prio": prio}
	state.news.append(item)
	# Archiv der letzten Sendungen (zum erneuten Ansehen im Spielmenü)
	var arch: Array = state.world.get_or_add("news_archive", [])
	arch.append(item.duplicate())
	while arch.size() > ARCHIVE_SIZE:
		arch.pop_front()


# ---------------------------------------------------------------------------
# Meldungen
# ---------------------------------------------------------------------------

## Amtsantritt: Regierungschef, Koalition, was man von ihr erwartet, Ausgangslage
static func government_formed(state: GameState, c: CountryState, first: bool) -> void:
	var p := c.politics
	var parties := []
	for pid in p["government"]:
		parties.append(PoliticsSystem.party_name(c, pid))
	var seats := 0
	for pid in p["government"]:
		seats += int(p["parties"][pid]["seats"])
	var total := int(p["seats_total"])
	var prof := Coalition.profile(c)
	var hopes := []
	if prof.x > 0.3:
		hopes.append("weniger Steuern und weniger Bürokratie")
	elif prof.x < -0.3:
		hopes.append("mehr soziale Gerechtigkeit und bessere Löhne")
	else:
		hopes.append("solide Finanzen und ein stabiles Wachstum")
	if prof.y > 0.3:
		hopes.append("mehr Sicherheit und eine strengere Migrationspolitik")
	elif prof.y < -0.3:
		hopes.append("mehr Klimaschutz und eine offene Gesellschaft")
	var k := "gov"
	var lines := [_pick(state, k + "hi", [
		"Guten Abend und herzlich willkommen bei Mandat 24.",
		"Guten Abend. Schön, dass Sie eingeschaltet haben.",
		"Einen schönen guten Abend, meine Damen und Herren.",
	])]
	lines.append(_with_name(state, c.id, first))
	if parties.size() == 1:
		lines.append(_pick(state, k + "c1", ["%s regiert allein.", "Die %s regiert ohne Koalitionspartner."]) % parties[0])
	else:
		lines.append(_pick(state, k + "c2", ["Regieren werden %s gemeinsam.", "%s haben sich auf eine Koalition geeinigt.",
			"Das neue Bündnis: %s."]) % _join(parties))
	var margin := seats - total / 2
	if seats * 2 <= total:
		lines.append("Eine eigene Mehrheit hat sie aber nicht. Für jedes Gesetz braucht sie also Stimmen aus der Opposition.")
	elif margin <= maxi(3, total / 40):
		lines.append("Die Mehrheit ist hauchdünn: Nur %d Stimmen mehr als nötig." % margin)
	else:
		lines.append(_pick(state, k + "m", ["Im Parlament hat sie eine stabile Mehrheit.", "Eine sichere Mehrheit im Parlament ist ihr gewiss."]))
	lines.append(_pick(state, k + "h", ["Die Erwartungen sind hoch. Viele hoffen auf %s.", "Was erwarten die Menschen? Vor allem %s.",
		"Auf der Wunschliste der Wähler stehen %s."]) % " und ".join(hopes))
	lines.append(_situation(c))
	var appr := c.approval
	if appr < 40.0:
		lines.append("Zum Start stehen %s der Menschen hinter der Regierung. Da ist also noch Luft nach oben." % _pct_words(appr))
	else:
		lines.append("Zum Start stehen %s der Menschen hinter der Regierung. Ein ordentlicher Vertrauensvorschuss." % _pct_words(appr))
	lines.append(_pick(state, k + "bye", ["Wir bleiben für Sie dran.", "Mehr dazu gleich.", "Wir halten Sie auf dem Laufenden."]))
	add(state, c.id, "%s: neue Regierung im Amt" % c.name, " ".join(lines), 2)


## Wirtschaftslage in zwei kurzen, gerundeten Sätzen
static func _situation(c: CountryState) -> String:
	var a := "Die Ausgangslage: %s der Menschen suchen Arbeit, und die Preise steigen um %s im Jahr." % [_pct_words(c.unemployment), _pct_words(c.inflation)]
	var debt := c.debt_ratio() * 100.0
	var b := "Die Staatsschulden liegen bei %s der Wirtschaftsleistung." % _pct_words(debt)
	if debt > 100.0:
		b = "Dazu kommt ein hoher Schuldenberg: %s der Wirtschaftsleistung." % _pct_words(debt)
	return a + " " + b


static func _with_name(state: GameState, country_id: String, first: bool) -> String:
	var n := player_name(state)
	var t := title(state, country_id)
	var land := state.country(country_id).name
	if n == "":
		return "%s hat eine neue Regierung." % land if first else "Nach der Wahl steht die neue Regierung."
	var female := String(state.world.get("player_gender", "m")) == "f"
	if first:
		return _pick(state, "name", [
			"Unser Topthema: %s ist ab heute %s %s." % [n, "die neue" if female else "der neue", t],
			"%s hat eine neue Regierung. An der Spitze: %s %s." % [land, t, n],
			"Es ist ein besonderer Tag in %s. %s wurde heute als %s vereidigt." % [land, n, t],
		])
	if state.country(country_id).politics.get("head_kept", false):
		return "%s bleibt %s." % [n, t]
	return "%s führt die neue Regierung als %s." % [n, t]


## Beschluss oder Scheitern einer Vorlage im Parlament
static func bill_decided(state: GameState, c: CountryState, bill: Dictionary, passed: bool, lines: Array, reactions: Array) -> void:
	var who := leader(state, c.id)
	var yes := int(bill.get("yes", 0))
	var no := int(bill.get("no", 0))
	var head := ("Beschlossen: %s" if passed else "Gescheitert: %s") % bill["title"]
	var parts := []
	if passed:
		var how := "mit klarer Mehrheit" if yes > no * 1.3 else "knapp, mit %d zu %d Stimmen" % [yes, no]
		parts.append(_pick(state, "bill", ["Das Parlament hat heute %s beschlossen, %s.", "Durchbruch im Parlament: %s ist beschlossen, %s.",
			"Grünes Licht für %s. Die Abgeordneten stimmten %s zu."]) % [_quote(bill["title"]), how])
		var changes := []
		for l in lines.slice(0, 3):
			changes.append(_change_words(String(l)))
		if not changes.is_empty():
			parts.append("Was sich ändert: " + "; ".join(changes) + ".")
	else:
		parts.append(_pick(state, "fail", ["Schlappe für %s: %s ist im Parlament durchgefallen, mit %d zu %d Stimmen.",
			"Niederlage für %s. %s findet keine Mehrheit, %d zu %d Stimmen."]) % [who, _quote(bill["title"]), yes, no])
		parts.append("Jetzt heißt es: zurück an den Verhandlungstisch.")
	var pro := []
	var con := []
	for r in reactions:
		if float(r["score"]) > 0.3:
			pro.append(String(r["name"]))
		elif float(r["score"]) < -0.3:
			con.append(String(r["name"]))
	if passed and not pro.is_empty():
		parts.append("Freude bei %s." % _join(pro.slice(0, 2)))
	if passed and not con.is_empty():
		parts.append("%s sind dagegen weniger begeistert." % _join(con.slice(0, 2)))
	add(state, c.id, head, " ".join(parts), 2)


## "Mindestlohn: 12,82 € → 15,00 €" wird zu "Mindestlohn: statt 12,82 Euro künftig 15,00 Euro"
static func _change_words(line: String) -> String:
	if not line.contains(" → ") or not line.contains(": "):
		return line
	var name := line.get_slice(": ", 0)
	var rest := line.substr(name.length() + 2)
	return "%s: statt %s künftig %s" % [name, rest.get_slice(" → ", 0), rest.get_slice(" → ", 1)]


## Steuer- oder Sozialänderung ohne eigene Vorlage (direkt beschlossen)
static func policy_changed(state: GameState, c: CountryState, what: String, before: String, after: String, up: bool) -> void:
	var text := ""
	if up:
		text = _pick(state, "up", ["Die Regierung dreht an der Schraube. %s: künftig %s statt bisher %s.", "Jetzt ist es offiziell, es wird teurer. %s: %s statt %s."]) % [what, after, before]
		text += " " + _pick(state, "up2", ["Die Opposition spricht von einer Belastung für die Bürger.", "Kritik kommt prompt: Das treffe vor allem die Mitte."])
	else:
		text = _pick(state, "dn", ["Gute Nachricht für viele. %s: künftig %s statt bisher %s.", "Die Regierung macht ernst und senkt. %s: %s statt %s."]) % [what, after, before]
		text += " " + _pick(state, "dn2", ["Kritiker fragen allerdings, wie das bezahlt werden soll.", "Ökonomen warnen vor Löchern im Haushalt."])
	add(state, c.id, "%s: %s" % [what, "höher" if up else "niedriger"], text, 1)


static func election(state: GameState, c: CountryState, winner: String, share: float) -> void:
	add(state, c.id, "Wahl in %s: %s vorn" % [c.name, winner],
		"Die Wahllokale sind geschlossen, und das Ergebnis ist da. %s wird mit %s stärkste Kraft. Die Wahlbeteiligung lag bei %s. Ab morgen wird über die nächste Regierung verhandelt." % [
			winner, _pct_words(share), _pct_words(float(c.politics.get("turnout", 70.0)))], 2)


static func war(state: GameState, c: CountryState, enemy: String, attacker: bool) -> void:
	add(state, c.id, "Krieg mit %s" % enemy,
		("Wir unterbrechen unser Programm für eine Eilmeldung. %s hat den Angriff auf %s befohlen. Die Truppen sind in Bewegung, an den Börsen fallen die Kurse." % [leader(state, c.id), enemy]) if attacker
		else ("Wir unterbrechen unser Programm für eine Eilmeldung. %s hat unser Land angegriffen. %s hat die Streitkräfte in Alarmbereitschaft versetzt und ruft zur Ruhe auf." % [enemy, leader(state, c.id)]), 2)


static func peace(state: GameState, c: CountryState, enemy: String) -> void:
	add(state, c.id, "Frieden mit %s" % enemy,
		"Endlich schweigen die Waffen. Nach zähen Verhandlungen ist der Krieg mit %s vorbei. Jetzt beginnt der Wiederaufbau, und der wird dauern." % enemy, 2)


static func project_done(state: GameState, c: CountryState, name: String, size: String) -> void:
	add(state, c.id, "Eröffnet: %s" % name,
		"Und jetzt zu etwas Erfreulichem: %s ist fertig, %s. %s durfte heute das Band durchschneiden und sprach von einem guten Tag für das Land." % [name, size, leader(state, c.id)], 1)


static func finance(state: GameState, c: CountryState, headline: String, text: String) -> void:
	add(state, c.id, headline, text, 2)


## Gerundete Prozentangabe in Worten, wie man sie im Fernsehen sagt: "knapp 4 Prozent", "rund 63 Prozent"
static func _pct_words(x: float) -> String:
	if absf(x) < 10.0:
		var r := roundf(x * 2.0) / 2.0
		var num := Fmt.number(r, 0 if is_equal_approx(r, roundf(r)) else 1)
		var pre := "knapp " if r > x + 0.1 else ("gut " if r < x - 0.1 else "")
		return "%s%s Prozent" % [pre, num]
	var r2 := roundf(x)
	return "%s%d Prozent" % ["rund " if absf(r2 - x) > 0.2 else "", int(r2)]


## Abwechslung: gleiche Lage, gleiche Formulierung (abhängig vom Datum, damit Tests stabil bleiben)
static func _pick(state: GameState, salt: String, options: Array) -> String:
	var h := absi(hash("%d|%d|%s" % [state.date.month_index(), state.date.day, salt]))
	return String(options[h % options.size()])


static func _quote(t: String) -> String:
	return "„%s“" % t


static func _join(a: Array) -> String:
	if a.size() <= 1:
		return "" if a.is_empty() else String(a[0])
	return ", ".join(a.slice(0, a.size() - 1)) + " und " + String(a[-1])
