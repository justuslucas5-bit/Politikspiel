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
	var item := {"headline": headline, "text": text, "date": state.date.format_long(), "prio": prio}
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
	var coal: String = parties[0] if parties.size() == 1 else ", ".join(parties.slice(0, parties.size() - 1)) + " und " + parties[-1]
	var seats := 0
	for pid in p["government"]:
		seats += int(p["parties"][pid]["seats"])
	var total := int(p["seats_total"])
	var prof := Coalition.profile(c)
	var hopes := []
	if prof.x > 0.3:
		hopes.append("niedrigere Steuern und weniger Bürokratie")
	elif prof.x < -0.3:
		hopes.append("mehr soziale Gerechtigkeit und höhere Löhne")
	else:
		hopes.append("solide Finanzen und stabiles Wachstum")
	if prof.y > 0.3:
		hopes.append("mehr Sicherheit und eine strengere Migrationspolitik")
	elif prof.y < -0.3:
		hopes.append("mehr Klimaschutz und eine offene Gesellschaft")
	var base := "%s regiert" % coal if parties.size() == 1 else "Die Koalition aus %s regiert" % coal
	var majority := "mit %d von %d Sitzen" % [seats, total]
	if seats * 2 <= total:
		majority += ", also ohne eigene Mehrheit. Für jedes Gesetz braucht sie Stimmen der Opposition"
	var lines := [
		"Guten Abend, meine Damen und Herren. " + _with_name(state, c.id, first),
		"%s %s." % [base, majority],
		"Von der neuen Regierung erwarten viele %s." % " und ".join(hopes),
		"Die Ausgangslage: %s Arbeitslosigkeit, %s Inflation, Staatsschulden von %s der Wirtschaftsleistung." % [
			Fmt.pct(c.unemployment), Fmt.pct(c.inflation), Fmt.pct(c.debt_ratio() * 100.0, 0)],
		"Die Zustimmung zur Regierung liegt zum Start bei %s." % Fmt.pct(c.approval, 0),
	]
	add(state, c.id, "%s: neue Regierung im Amt" % c.name, " ".join(lines), 2)


static func _with_name(state: GameState, country_id: String, first: bool) -> String:
	var n := player_name(state)
	var t := title(state, country_id)
	if n == "":
		return "Die neue Regierung ist im Amt." if first else "Nach der Wahl steht die neue Regierung."
	var female := String(state.world.get("player_gender", "m")) == "f"
	if first:
		return "%s ist %s %s von %s." % [n, "neue" if female else "neuer", t, state.country(country_id).name]
	return "%s bleibt %s." % [n, t] if state.country(country_id).politics.get("head_kept", false) else "%s führt die neue Regierung als %s." % [n, t]


## Beschluss oder Scheitern einer Vorlage im Parlament
static func bill_decided(state: GameState, c: CountryState, bill: Dictionary, passed: bool, lines: Array, reactions: Array) -> void:
	var who := leader(state, c.id)
	var head := ("Parlament beschließt: %s" if passed else "Niederlage im Parlament: %s") % bill["title"]
	var parts := []
	if passed:
		parts.append("Das Parlament hat %s mit %d zu %d Stimmen angenommen." % [_quote(bill["title"]), int(bill.get("yes", 0)), int(bill.get("no", 0))])
		if not lines.is_empty():
			parts.append("Das ändert sich: " + "; ".join(lines.slice(0, 4)) + ".")
	else:
		parts.append("%s ist mit %s im Parlament gescheitert, %d zu %d Stimmen. Die Regierung muss nachverhandeln." % [
			who, _quote(bill["title"]), int(bill.get("yes", 0)), int(bill.get("no", 0))])
	var pro := []
	var con := []
	for r in reactions:
		if float(r["score"]) > 0.3:
			pro.append(String(r["name"]))
		elif float(r["score"]) < -0.3:
			con.append(String(r["name"]))
	if passed and not pro.is_empty():
		parts.append("Zustimmung kommt von %s." % _join(pro.slice(0, 2)))
	if passed and not con.is_empty():
		parts.append("Kritik kommt von %s." % _join(con.slice(0, 2)))
	add(state, c.id, head, " ".join(parts), 2)


## Steuer- oder Sozialänderung ohne eigene Vorlage (direkt beschlossen)
static func policy_changed(state: GameState, c: CountryState, what: String, before: String, after: String, up: bool) -> void:
	var verb := "erhöht" if up else "senkt"
	add(state, c.id, "%s: %s %s" % [c.name, what, "steigt" if up else "sinkt"],
		"Die Regierung %s %s von %s auf %s. %s" % [verb, what, before, after,
			"Die Opposition spricht von einer Belastung für die Bürger." if up else "Kritiker fragen, wie das bezahlt werden soll."], 1)


static func election(state: GameState, c: CountryState, winner: String, share: float) -> void:
	add(state, c.id, "Wahl in %s: %s vorn" % [c.name, winner],
		"Die Wahllokale sind geschlossen. %s wird mit %s stärkste Kraft. Die Wahlbeteiligung lag bei %s. Jetzt beginnen die Gespräche über die nächste Regierung." % [
			winner, Fmt.pct(share), Fmt.pct(float(c.politics.get("turnout", 70.0)))], 2)


static func war(state: GameState, c: CountryState, enemy: String, attacker: bool) -> void:
	add(state, c.id, "Krieg mit %s" % enemy,
		("Eilmeldung: %s hat den Angriff auf %s befohlen. Die Streitkräfte sind in Bewegung, die Börsen reagieren mit Kursverlusten." % [leader(state, c.id), enemy]) if attacker
		else ("Eilmeldung: %s hat unser Land angegriffen. %s hat die Streitkräfte in Alarmbereitschaft versetzt und ruft zur Besonnenheit auf." % [enemy, leader(state, c.id)]), 2)


static func peace(state: GameState, c: CountryState, enemy: String) -> void:
	add(state, c.id, "Frieden mit %s" % enemy,
		"Die Waffen schweigen. Nach langen Verhandlungen ist der Krieg mit %s beendet. Jetzt beginnt der Wiederaufbau." % enemy, 2)


static func project_done(state: GameState, c: CountryState, name: String, size: String) -> void:
	add(state, c.id, "Eröffnet: %s" % name,
		"Heute wurde ein neues Großprojekt eröffnet: %s, %s. %s sprach bei der Eröffnung von einem wichtigen Tag für das Land." % [name, size, leader(state, c.id)], 1)


static func finance(state: GameState, c: CountryState, headline: String, text: String) -> void:
	add(state, c.id, headline, text, 2)


static func _quote(t: String) -> String:
	return "„%s“" % t


static func _join(a: Array) -> String:
	if a.size() <= 1:
		return "" if a.is_empty() else String(a[0])
	return ", ".join(a.slice(0, a.size() - 1)) + " und " + String(a[-1])
