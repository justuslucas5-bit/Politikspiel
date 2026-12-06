class_name SectorSystem
extends RefCounted
## 16 Branchen mit Lieferverflechtung (Input-Output-Modell).
##
## Jede Branche braucht Vorleistungen anderer Branchen (data/economy/sectors.json, "inputs"):
## Ein Auto braucht Stahl, Elektronik, Chemie, Maschinen und Logistik. Jeden Monat gilt:
##   Produktion = Vorleistungen für andere Branchen + Endnachfrage (Konsum, Investitionen, Staat, Exporte)
## Gelöst wird das mit der Leontief-Inverse (einmal beim Start berechnet): Sie sagt, wie viel jede Branche
## insgesamt produzieren muss, damit eine Einheit Endnachfrage bei einer Branche bedient werden kann.
## Bricht der Autoexport ein, sinkt dadurch auch die Produktion bei den Zulieferern.
##
## Exporte werden je Branche berechnet (Nachfrage der Handelspartner, Kosten im Vergleich zum Ausland,
## Energiekosten) und ergeben zusammen die Exporte des Landes in der Gesamtrechnung. Die Wertschöpfung aller
## Branchen ergibt zusammen genau das BIP der Gesamtrechnung (eine gemeinsame Logik, keine Doppelrechnung).

const PASS_THROUGH := 0.5    ## Anteil höherer Energiekosten, den Unternehmen an Kunden weitergeben können

var defs: Definitions
var ids: PackedStringArray = []
var _a: Array = []           ## _a[j] = {i: Koeffizient}: Vorleistungen von i je Einheit Produktion von j
var _idx: Dictionary = {}
var _leontief: Array = []    ## (I - A)^-1: wie viel jede Branche insgesamt produzieren muss je Einheit Endnachfrage


func _init(p_defs: Definitions) -> void:
	defs = p_defs
	var m_int := float(defs.sector_data.get("intermediate_import_share", 0.3))
	for s in defs.sectors:
		_idx[String(s["id"])] = ids.size()
		ids.append(String(s["id"]))
	for s in defs.sectors:
		var col := {}
		var inp: Dictionary = s["inputs"]
		for i in inp:
			col[i] = (1.0 - float(s["value_added_ratio"])) * (1.0 - m_int) * float(inp[i])
		_a.append(col)
	_leontief = _inverse_i_minus_a()


## Gauß-Jordan-Verfahren für (I - A)^-1, einmal beim Start
func _inverse_i_minus_a() -> Array:
	var n := ids.size()
	var m := []
	for i in n:
		var row := []
		for j in 2 * n:
			row.append(0.0)
		for j in n:
			var a := float(_a[j].get(ids[i], 0.0))
			row[j] = (1.0 if i == j else 0.0) - a
		row[n + i] = 1.0
		m.append(row)
	for col in n:
		var piv := col
		for r in range(col + 1, n):
			if absf(float(m[r][col])) > absf(float(m[piv][col])):
				piv = r
		var tmp: Array = m[col]
		m[col] = m[piv]
		m[piv] = tmp
		var p := float(m[col][col])
		for j in 2 * n:
			m[col][j] = float(m[col][j]) / p
		for r in n:
			if r == col:
				continue
			var f := float(m[r][col])
			if f == 0.0:
				continue
			for j in 2 * n:
				m[r][j] = float(m[r][j]) - f * float(m[col][j])
	var inv := []
	for i in n:
		inv.append((m[i] as Array).slice(n, 2 * n))
	return inv


# ---------------------------------------------------------------------------
# Start: Branchenstruktur aus data/economy/structure.json, geeicht auf BIP und Exporte
# ---------------------------------------------------------------------------

## comps0 = Endnachfrage zu Beginn: {consumption, investment, government, defense}; x_total = Exporte
func init_country(c: CountryState, y0: float, comps0: Dictionary, x_total: float) -> void:
	var st: Dictionary = defs.structure["countries"].get(c.id, defs.structure["countries"]["DEU"])
	var va_pct: Dictionary = st["value_added_pct"]
	var n := ids.size()
	var x0 := []
	for j in n:
		var s: Dictionary = defs.sectors[j]
		x0.append(float(va_pct.get(ids[j], 0.0)) / 100.0 * y0 / float(s["value_added_ratio"]))
	var ax := _mul(x0)
	var f0 := []
	for j in n:
		f0.append(maxf(0.0, float(x0[j]) - float(ax[j])))
	# Exporte auf die Branchen verteilen (nach Größe und typischem Exportanteil), höchstens 90 % der Endnachfrage
	var exp0 := []
	var w := []
	for j in n:
		exp0.append(0.0)
		w.append(float(x0[j]) * float(defs.sectors[j]["export_share"]))
	var rest := x_total
	for _round in 6:
		var wsum := 0.0
		for j in n:
			if float(exp0[j]) < 0.9 * float(f0[j]) - 0.0001:
				wsum += float(w[j])
		if wsum <= 0.0 or rest <= 0.001:
			break
		var given := 0.0
		for j in n:
			if float(exp0[j]) < 0.9 * float(f0[j]) - 0.0001:
				var add := rest * float(w[j]) / wsum
				var cap := 0.9 * float(f0[j]) - float(exp0[j])
				add = minf(add, cap)
				exp0[j] = float(exp0[j]) + add
				given += add
		rest -= given
	# Inländische Endnachfrage je Branche und Eichfaktor zur Nachfrage-Mischung
	var raw := _raw_domestic(comps0)
	var k := []
	var d0 := []
	for j in n:
		var d := maxf(0.0, float(f0[j]) - float(exp0[j]))
		d0.append(d)
		k.append(d / float(raw[j]) if float(raw[j]) > 0.001 else 0.0)
	var comp_sum := 0.0
	for key in comps0:
		comp_sum += float(comps0[key])
	var firms := c.population * float(st["firms_per_1000"]) * 1000.0
	var sectors := {}
	for j in n:
		var s: Dictionary = defs.sectors[j]
		var va := float(x0[j]) * float(s["value_added_ratio"])
		var margin := (1.0 - float(s["labor_share"])) * float(s["value_added_ratio"]) * 0.5
		sectors[ids[j]] = {
			"x0": x0[j], "exp0": exp0[j], "d0": d0[j], "k": k[j], "va0": va, "margin0": margin,
			"output": x0[j], "va": va, "share": va / y0 * 100.0, "exports": exp0[j], "imports": 0.0,
			"employment": 0.0, "wages": 0.0, "profits": 0.0, "margin": margin, "investment": 0.0,
			"insolvency_rate": float(st["insolvency_rate"]), "growth": 0.0, "hist": [],
		}
	c.sectors = sectors
	c.calib["sector_comp0"] = comp_sum
	c.calib["firms0"] = firms
	c.calib["insolvency_base"] = float(st["insolvency_rate"])


# ---------------------------------------------------------------------------
# Monatlich
# ---------------------------------------------------------------------------

## Exporte je Branche; gibt die Summe zurück (ersetzt die Exportgleichung der Gesamtrechnung).
func exports(c: CountryState, export_market: float, p_world: float, energy_rel: float) -> float:
	var total := 0.0
	var trade := 1.0 + c.mod("trade") / 100.0
	for j in ids.size():
		var s: Dictionary = defs.sectors[j]
		var row: Dictionary = c.sectors[ids[j]]
		var cost := c.price_level * (1.0 + float(s["energy_intensity"]) * (energy_rel - 1.0))
		var comp := pow(p_world / cost, 0.5 * float(s["price_elasticity"]))
		var x := float(row["exp0"]) * export_market * comp * trade * (1.0 + sector_mod(c, ids[j]))
		row["exports"] = maxf(0.0, x)
		total += float(row["exports"])
	return total


## Verteilt die Nachfrage auf die Branchen, rechnet die Lieferketten durch und gleicht mit dem BIP ab.
func distribute(c: CountryState, comps: Dictionary, y: float, imports_total: float, wages_total: float,
		energy_rel: float, real_rate_gap: float) -> void:
	var n := ids.size()
	var raw := _raw_domestic(comps)
	var comp_sum := 0.0
	for key in comps:
		comp_sum += float(comps[key])
	var act := comp_sum / maxf(1.0, float(c.calib.get("sector_comp0", comp_sum)))
	var f := []
	for j in n:
		var row: Dictionary = c.sectors[ids[j]]
		var d := float(row["k"]) * float(raw[j]) if float(row["k"]) > 0.0 else float(row["d0"]) * act
		f.append(d + float(row["exports"]))
	# Lieferketten: Produktion = Vorleistungen + Endnachfrage
	var x := []
	for i in n:
		var row_l: Array = _leontief[i]
		var v := 0.0
		for j in n:
			v += float(row_l[j]) * float(f[j])
		x.append(v)
	# Angebotsseitige Ausfälle (Krieg, Sanktionen) begrenzen die Produktion einzelner Branchen
	var va_sum := 0.0
	var va := []
	for j in n:
		var s: Dictionary = defs.sectors[j]
		var cap := clampf(1.0 + sector_mod(c, ids[j] + "_cap"), 0.0, 1.5)
		var v := float(x[j]) * float(s["value_added_ratio"]) * cap
		va.append(v)
		va_sum += v
	var scale := y / va_sum if va_sum > 0.0 else 1.0
	# Beschäftigung nach Produktivität, Importe nach Importneigung
	var emp_w := 0.0
	var imp_w := 0.0
	var lab_w := 0.0
	for j in n:
		var s: Dictionary = defs.sectors[j]
		emp_w += float(va[j]) / float(s["productivity"])
		imp_w += float(s["import_share"]) * (float(f[j]) - float(c.sectors[ids[j]]["exports"]) + 0.3 * float(x[j]))
		lab_w += float(va[j]) * float(s["labor_share"])
	var employed := employed_total(c)
	var firms := float(c.calib.get("firms0", 1.0)) * c.population / maxf(0.001, float(c.calib.get("pop0", c.population)))
	var base := float(c.calib.get("insolvency_base", 0.6))
	for j in n:
		var s: Dictionary = defs.sectors[j]
		var row: Dictionary = c.sectors[ids[j]]
		var v := float(va[j]) * scale
		row["output"] = float(x[j]) * scale
		row["va"] = v
		row["share"] = v / y * 100.0
		row["employment"] = employed * (float(va[j]) / float(s["productivity"])) / emp_w
		row["imports"] = imports_total * float(s["import_share"]) * (float(f[j]) - float(row["exports"]) + 0.3 * float(x[j])) / maxf(0.001, imp_w)
		row["wages"] = wages_total * float(va[j]) * float(s["labor_share"]) / lab_w
		# Energiekosten über dem Startniveau schmälern die Gewinne (die Hälfte wird weitergegeben)
		var energy_extra := float(s["energy_intensity"]) * float(row["output"]) * (energy_rel - 1.0) * (1.0 - PASS_THROUGH)
		# Fixkosten: Bricht der Umsatz plötzlich ein, sinken die Gewinne stärker als die Wertschöpfung
		var ref := float(row.get("va_ref", v))
		row["va_ref"] = ref + (v - ref) * 0.06
		row["profits"] = v - float(row["wages"]) - energy_extra - 0.35 * maxf(0.0, ref - v)
		row["margin"] = float(row["profits"]) / maxf(0.001, float(row["output"]))
		if not row.has("calibrated"):
			row["margin0"] = row["margin"]
			row["calibrated"] = true
		# Wachstum (real, zum Vorjahr)
		var hist: Array = row["hist"]
		hist.append(v / c.price_level)
		while hist.size() > 13:
			hist.pop_front()
		row["growth"] = (float(hist[-1]) / float(hist[0]) - 1.0) * 100.0 if hist.size() > 1 else 0.0
		# Insolvenzen: steigen bei schrumpfenden Margen, hohen Zinsen und schrumpfender Nachfrage
		var m0 := float(row["margin0"])
		var rel_margin := float(row["margin"]) / maxf(0.005, m0)
		var shortfall := maxf(0.0, 1.0 - v / maxf(0.001, ref))
		var rate := base * exp(-1.5 * (rel_margin - 1.0)) * exp(0.08 * real_rate_gap) * exp(4.0 * shortfall) \
			* (1.0 + 0.04 * maxf(0.0, -float(row["growth"])))
		row["insolvency_rate"] = clampf(rate, base * 0.3, base * 8.0)
		row["firms"] = firms * float(row["employment"]) / maxf(0.001, employed)
	# Investitionen: nach Größe und Ertragslage
	var inv_w := 0.0
	for j in n:
		var row: Dictionary = c.sectors[ids[j]]
		inv_w += float(row["va"]) * sqrt(maxf(0.05, float(row["margin"]) / maxf(0.005, float(row["margin0"]))))
	for j in n:
		var row: Dictionary = c.sectors[ids[j]]
		row["investment"] = c.investment * float(row["va"]) * sqrt(maxf(0.05, float(row["margin"]) / maxf(0.005, float(row["margin0"])))) / maxf(0.001, inv_w)


## Erwerbstätige in Millionen (Arbeitskräfte abzüglich Arbeitslose)
static func employed_total(c: CountryState) -> float:
	return c.population * EconomySystem.LABOR_FORCE_SHARE * (1.0 + c.mod("labor") / 100.0) \
		* float(c.calib.get("labor_tax_factor", 1.0)) * (1.0 - c.unemployment / 100.0)


## Sonderwirkung auf eine Branche (Krieg, Sanktionen, Subventionen); 0 = keine
static func sector_mod(c: CountryState, key: String) -> float:
	return float(c.shocks.get(key, 0.0)) + float(c.mods.get("sector", {}).get(key, 0.0)) \
		+ float(c.military.get("mods", {}).get("sector", {}).get(key, 0.0)) \
		+ float(c.diplomacy.get("mods", {}).get("sector", {}).get(key, 0.0)) \
		+ float(c.projects.get("mods", {}).get("sector", {}).get(key, 0.0))


func _raw_domestic(comps: Dictionary) -> Array:
	var raw := []
	raw.resize(ids.size())
	raw.fill(0.0)
	var mix: Dictionary = defs.sector_data["final_demand_mix"]
	for comp in comps:
		var m: Dictionary = mix.get(comp, {})
		for j in ids.size():
			raw[j] = float(raw[j]) + float(m.get(ids[j], 0.0)) * float(comps[comp])
	return raw


## Vorleistungsnachfrage A·x
func _mul(x: Array) -> Array:
	var out := []
	out.resize(ids.size())
	out.fill(0.0)
	for j in ids.size():
		var col: Dictionary = _a[j]
		var xj := float(x[j])
		for i in col:
			var ii: int = _idx[i]
			out[ii] = float(out[ii]) + float(col[i]) * xj
	return out


## Gesamtzahl Insolvenzen pro Jahr
static func insolvencies(c: CountryState) -> float:
	var total := 0.0
	for sid in c.sectors:
		var row: Dictionary = c.sectors[sid]
		total += float(row.get("firms", 0.0)) * float(row.get("insolvency_rate", 0.0)) / 100.0
	return total
