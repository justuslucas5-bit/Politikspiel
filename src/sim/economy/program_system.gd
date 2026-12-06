class_name ProgramSystem
extends RefCounted
## Unterposten (Programme) der Ressorts. Jedes Ressort verteilt sein Geld auf Programme,
## z. B. Bildung auf Schulen, Hochschulen, Berufsausbildung und Kitas. Jedes Programm hat eigene
## Wirkungen (data/economy/programs.json), die mit Verzögerung eintreten.
##
## Rechnung: Ausgaben für ein Programm im Verhältnis zum Start ergeben einen "Bestand" (1 = wie zu
## Spielbeginn), der sich langsam anpasst. Wirkung = Koeffizient × f(Bestand − 1), wobei f bei
## Kürzungen linear und bei Erhöhungen abnehmend ist (Verdopplung = voller Koeffizient).
## Die Wirkungen landen in CountryState.prog_mods und werden über CountryState.mod() gelesen.

const SCALAR_KEYS: PackedStringArray = [
	"tfp", "labor", "nat_unemp", "invest", "inflation", "confidence", "revenue", "pop_growth", "consume", "trade",
	"mil_manpower", "mil_readiness", "mil_xp", "mil_quality", "mil_supply",
]

var defs: Definitions


func _init(p_defs: Definitions) -> void:
	defs = p_defs


func init_country(c: CountryState) -> void:
	var progs := {}
	for p in defs.programs:
		var m: String = p["ministry"]
		if not progs.has(m):
			progs[m] = {}
		progs[m][p["id"]] = float(p["share"])
		c.stocks["p:" + p["id"]] = 1.0
	c.programs = progs
	c.calib["base_programs"] = progs.duplicate(true)
	c.prog_mods = {}


## Wie viel % des BIP fließt in ein Programm (beschlossen bzw. tatsächlich)?
func program_pct(c: CountryState, prog_id: String, effective: bool = true) -> float:
	var p: Dictionary = defs.program_index[prog_id]
	var m: String = p["ministry"]
	var b := float(c.budget_eff.get(m, c.budget.get(m, 0.0))) if effective else float(c.budget.get(m, 0.0))
	return b * float(c.programs.get(m, {}).get(prog_id, p["share"]))


func base_pct(c: CountryState, prog_id: String) -> float:
	var p: Dictionary = defs.program_index[prog_id]
	var m: String = p["ministry"]
	return float(c.calib["base_budget"].get(m, 0.0)) * float(c.calib["base_programs"].get(m, {}).get(prog_id, p["share"]))


static func response(x: float) -> float:
	x = clampf(x, -0.9, 3.0)
	return x if x <= 0.0 else log(1.0 + x) / log(2.0)


func monthly(c: CountryState, dt: float) -> void:
	if c.programs.is_empty():
		init_country(c)
	var fx := {"groups": {}, "issues": {}}
	for k in SCALAR_KEYS:
		fx[k] = 0.0
	for p in defs.programs:
		var pid: String = p["id"]
		var base := base_pct(c, pid)
		var ratio := program_pct(c, pid) / base if base > 0.0 else 1.0
		var key := "p:" + pid
		var stock := float(c.stocks.get(key, 1.0))
		stock += (ratio - stock) * dt / maxf(0.1, float(p["lag_years"]))
		c.stocks[key] = stock
		var r := response(stock - 1.0)
		if absf(r) < 0.0005:
			continue
		var e: Dictionary = p["effects"]
		for k in e:
			if k == "groups" or k == "issues":
				var d: Dictionary = fx[k]
				for g in e[k]:
					d[g] = float(d.get(g, 0.0)) + float(e[k][g]) * r
			else:
				fx[k] = float(fx.get(k, 0.0)) + float(e[k]) * r
	c.prog_mods = fx


## Verständliche Beschreibung der Wirkungen eines Programms (für Tooltips)
func describe_effects(p: Dictionary) -> String:
	const NAMES := {
		"tfp": "Produktivitätswachstum %s Pp./Jahr", "labor": "Arbeitskräfte %s %%", "nat_unemp": "strukturelle Arbeitslosigkeit %s Pp.",
		"invest": "Investitionen %s %%", "inflation": "Inflation %s Pp.", "confidence": "Wirtschaftsvertrauen %s",
		"revenue": "Staatseinnahmen %s %% des BIP", "pop_growth": "Bevölkerungswachstum %s Pp.", "consume": "Konsum %s %%",
		"mil_manpower": "militärisches Personal %s %%", "mil_readiness": "Einsatzbereitschaft %s", "mil_xp": "Ausbildung %s",
		"mil_quality": "Kampfkraft %s", "mil_supply": "Nachschubreichweite %s",
	}
	var parts := []
	var e: Dictionary = p["effects"]
	for k in e:
		if k == "groups":
			for g in e[k]:
				parts.append("%s %s" % [defs.group_index[g]["name"], Fmt.signed(float(e[k][g]), 0)])
		elif k == "issues":
			for i in e[k]:
				parts.append("Thema %s %s" % [defs.issues.get(i, i), "besser" if float(e[k][i]) > 0 else "schlechter"])
		elif NAMES.has(k):
			var v := float(e[k])
			var txt: String = Fmt.signed(v * 100.0, 0) + " %" if k.begins_with("mil_") and k != "mil_manpower" else Fmt.signed(v, 2)
			parts.append(String(NAMES[k]) % txt)
	return "Bei doppelten Ausgaben: " + ", ".join(parts) if not parts.is_empty() else "Keine direkte Wirkung"
