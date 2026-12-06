class_name CountryFilter
extends RefCounted
## Länderauswahl für Listen: Mit fast 200 Ländern zeigen Fenster zuerst nur die wichtigen
## (Nachbarn, Handelspartner, Bündnispartner, Kriegsparteien, große Volkswirtschaften).
## Mit einem Suchbegriff werden alle passenden Länder gezeigt.

const PARTNERS := 12
const LARGEST := 15

static var _neighbors := {}   ## Land -> {Nachbarland: true}, einmal aus dem Provinznetz


static func neighbors(defs: Definitions, cid: String) -> Dictionary:
	if _neighbors.is_empty():
		var owner := {}
		for p in defs.map["provinces"]:
			owner[int(p["id"])] = String(p["country"])
		for a in defs.graph:
			var ca: String = owner.get(int(a), "")
			for e in defs.graph[a]:
				var cb: String = owner.get(int(e[0]), "")
				if ca != "" and cb != "" and ca != cb:
					if not _neighbors.has(ca):
						_neighbors[ca] = {}
					_neighbors[ca][cb] = true
	return _neighbors.get(cid, {})


## Länder-IDs ohne das eigene Land. Leerer Suchbegriff: nur die wichtigen Länder.
static func ids(st: GameState, defs: Definitions, me: String, query: String = "") -> Array:
	var out: Array = []
	var q := query.strip_edges().to_lower()
	if q != "":
		for id in st.country_ids:
			if id != me and (st.country(id).name.to_lower().contains(q) or id.to_lower() == q):
				out.append(id)
		return out
	var keep := {}
	for n in neighbors(defs, me):
		keep[n] = true
	var shares: Dictionary = defs.diplomacy.get("trade_shares", {}).get(me, {})
	var partners: Array = shares.keys()
	partners.sort_custom(func(a, b): return float(shares[a]) > float(shares[b]))
	for pid in partners.slice(0, PARTNERS):
		keep[pid] = true
	var big: Array = Array(st.country_ids)
	big.sort_custom(func(a, b): return st.country(a).gdp > st.country(b).gdp)
	for id in big.slice(0, LARGEST):
		keep[id] = true
	for w in st.wars:
		for id in w["attackers"] + w["defenders"]:
			keep[id] = true
	if st.world.has("diplomacy"):
		var orgs: Dictionary = DiplomacySystem.data(st)["orgs"]
		for oid in orgs:
			if me in orgs[oid]["members"]:
				for m in orgs[oid]["members"]:
					keep[m] = true
	for id in st.country_ids:
		if id != me and keep.has(id) and st.country(id) != null:
			out.append(id)
	return out


## Suchfeld; ruft on_change mit dem neuen Text auf (nach kurzer Pause beim Tippen).
static func search_box(text: String, on_change: Callable) -> LineEdit:
	var e := LineEdit.new()
	e.placeholder_text = "Land suchen (alle %s Länder) …" % str(Game.state.country_ids.size() if Game.state else 0)
	e.text = text
	e.clear_button_enabled = true
	e.custom_minimum_size = Vector2(0, 34)
	var timer := Timer.new()
	timer.one_shot = true
	timer.wait_time = 0.35
	e.add_child(timer)
	timer.timeout.connect(func(): on_change.call(e.text))
	e.text_changed.connect(func(_t): timer.start())
	e.text_submitted.connect(func(t): timer.stop(); on_change.call(t))
	return e
