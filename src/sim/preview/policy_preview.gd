class_name PolicyPreview
extends RefCounted
## Vorschau für Maßnahmen: rechnet die Welt zweimal fünf Jahre weiter, einmal ohne und einmal mit den
## geplanten Befehlen, und vergleicht das eigene Land nach 6 Monaten, 2 und 5 Jahren.
## Die Spannweite ist eine Schätzung der Modellunsicherheit: Sie wächst mit dem Zeithorizont und mit der
## Art der Maßnahme (Verhaltensreaktionen wie Kapitalflucht sind unsicherer als Ausgaben).
## Läuft ohne Zugriff auf Autoloads und kann daher in einem eigenen Thread gerechnet werden.

const HORIZONS := [[6, "Kurzfristig", "nach 6 Monaten"], [24, "Mittelfristig", "nach 2 Jahren"], [60, "Langfristig", "nach 5 Jahren"]]
## Kennzahl -> [Name, Einheit, gut wenn höher]
const METRICS := {
	"gdp": ["Reales BIP", "%", true],
	"unemployment": ["Arbeitslosigkeit", "Pp.", false],
	"inflation": ["Inflation", "Pp.", false],
	"investment": ["Investitionen", "%", true],
	"deficit": ["Defizit (% des BIP)", "Pp.", false],
	"debt": ["Schulden (% des BIP)", "Pp.", false],
	"income_low": ["Einkommen Geringverdiener (real)", "%", true],
	"income_high": ["Einkommen Vermögende (real)", "%", true],
	"approval": ["Zustimmung zur Regierung", "Pkt.", true],
}
## Grundunsicherheit je Horizont (Anteil des Effekts) und Zuschläge je Maßnahmenart
const BASE_UNCERTAINTY := [0.15, 0.3, 0.5]
const KIND_UNCERTAINTY := {"tax": 1.0, "wealth": 1.8, "allowance": 1.0, "budget": 1.2, "social": 1.1, "law": 1.5, "sanction": 1.6}

var defs: Definitions
var snapshot: Dictionary
var country_id: String
var commands: Array
var kind: String


func _init(p_defs: Definitions, state: GameState, p_country: String, p_commands: Array, p_kind: String = "tax") -> void:
	defs = p_defs
	snapshot = state.to_dict()
	country_id = p_country
	commands = p_commands
	kind = p_kind


func _sample(c: CountryState) -> Dictionary:
	var hh: Array = c.indicators.get("households", [])
	var cpi := float(c.prices.get("cpi", c.price_level))
	return {
		"gdp": c.gdp_real, "unemployment": c.unemployment, "inflation": c.inflation, "investment": c.investment / c.price_level,
		"deficit": c.deficit_pct(), "debt": c.debt_ratio() * 100.0, "approval": c.approval,
		"income_low": float(hh[0]["income_month"]) / cpi if hh.size() == 5 else 0.0,
		"income_high": float(hh[4]["income_month"]) / cpi if hh.size() == 5 else 0.0,
	}


func _run(with_commands: bool) -> Array:
	var st := GameState.from_dict(snapshot.duplicate(true))
	st.world["skip_votes"] = true   # die Vorschau zeigt die Wirkung, falls die Reform durchkommt
	st.country_ids = _preview_countries(st)
	var sim := Simulation.new(defs, st)   # das eigene Land bleibt Spielerland: im Vorschaulauf entscheidet niemand dafür
	if with_commands:
		for cmd in commands:
			if cmd is Command:
				(cmd as Command).execute(st, defs)
			elif cmd is Dictionary:
				# Vorlage ohne Abstimmung annehmen: Die Vorschau zeigt die Wirkung, falls sie durchkommt
				match String(cmd.get("type", "law")):
					"tax":
						SetTaxCommand.apply_rate(st, defs, st.country(country_id), String(cmd["tax"]), float(cmd["value"]))
					"social":
						SetSocialCommand.apply_value(st, defs, st.country(country_id), String(cmd["key"]), float(cmd["value"]))
					_:
						PoliticsSystem.new(defs).apply_law(st, st.country(country_id), String(cmd["law"]), int(cmd["level"]))
	var out := []
	var months := 0
	for h in HORIZONS:
		while months < int(h[0]):
			var m := st.date.month
			while st.date.month == m:
				sim.advance_day()
			months += 1
		out.append(_sample(st.country(country_id)))
	return out


## Für die Vorschau reicht ein Ausschnitt der Welt: das eigene Land, seine wichtigsten Handelspartner,
## die größten Volkswirtschaften und alle Kriegsparteien. Die übrigen Länder bleiben eingefroren.
## So bleibt die Vorschau auch mit fast 200 Ländern schnell.
const PREVIEW_PARTNERS := 12
const PREVIEW_LARGEST := 12

func _preview_countries(st: GameState) -> PackedStringArray:
	var keep := {country_id: true}
	var shares: Dictionary = defs.diplomacy.get("trade_shares", {}).get(country_id, {})
	var partners: Array = shares.keys()
	partners.sort_custom(func(a, b): return float(shares[a]) > float(shares[b]))
	for pid in partners.slice(0, PREVIEW_PARTNERS):
		keep[pid] = true
	var big: Array = Array(st.country_ids)
	big.sort_custom(func(a, b): return st.country(a).gdp > st.country(b).gdp)
	for cid in big.slice(0, PREVIEW_LARGEST):
		keep[cid] = true
	for w in st.wars:
		for cid in w["attackers"] + w["defenders"]:
			keep[cid] = true
	var out := PackedStringArray()
	for cid in st.country_ids:   # Reihenfolge wie im Spiel
		if keep.has(cid):
			out.append(cid)
	return out


## Ergebnis: Array je Horizont von {metric: [Wirkung, Spannweite]}
func compute() -> Array:
	var base := _run(false)
	var pol := _run(true)
	var unc_kind := float(KIND_UNCERTAINTY.get(kind, 1.2))
	var out := []
	for i in HORIZONS.size():
		var row := {}
		for k in METRICS:
			var a := float(base[i][k])
			var b := float(pol[i][k])
			var d: float = (b / a - 1.0) * 100.0 if METRICS[k][1] == "%" and absf(a) > 0.0001 else b - a
			row[k] = [d, absf(d) * float(BASE_UNCERTAINTY[i]) * unc_kind]
		out.append(row)
	return out
